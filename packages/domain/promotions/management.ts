import { campaignAnalytics } from "./analytics";
import { randomBytes } from "node:crypto";
import { z } from "zod";
import { database } from "@slotswap/database";
import { BookingError } from "../state";
import { clock, rate } from "./cart";
import { evaluate, ledgerLock, normalize } from "./eligibility";
import { adjustment, discount, priceBill, slotPrice, type Tx } from "./pricing";
import type { CampaignState, Prisma } from "@prisma/client";
const money = z.int().min(0).max(2147483647),
  limit = z.int().positive().nullable().default(null),
  id = z.uuid().nullable().default(null);
const date = z.coerce.date();
const spec = z
  .strictObject({
    name: z.string().trim().min(1).max(100),
    title: z.string().trim().min(1).max(100),
    description: z.string().max(800).default(""),
    terms: z.string().max(2000).default(""),
    access: z
      .enum([
        "PUBLIC",
        "HIDDEN",
        "PRIVATE",
        "FIRST_TIME_CUSTOMERS",
        "SELECTED_CUSTOMERS",
      ])
      .default("PUBLIC"),
    listed: z.boolean().default(true),
    automatic: z.boolean().default(false),
    percent: z.boolean().default(false),
    value: money.positive(),
    cap: money.nullable().default(null),
    minimum: money.default(0),
    originalBase: z.boolean().default(false),
    startsAt: date,
    endsAt: date,
    appointmentFrom: date.nullable().default(null),
    appointmentUntil: date.nullable().default(null),
    weekdays: z.array(z.int().min(0).max(6)).max(7).default([]),
    minuteFrom: z.int().min(0).max(1439).nullable().default(null),
    minuteUntil: z.int().min(1).max(1440).nullable().default(null),
    merchantBudget: money.nullable().default(null),
    platformBudget: money.nullable().default(null),
    city: z.string().trim().max(120).nullable().default(null),
    locality: z.string().trim().max(120).nullable().default(null),
    businessId: id,
    branchId: id,
    serviceId: id,
    resourceId: id,
    categoryId: id,
    groupId: id,
    firstOnly: z.boolean().default(false),
    perUser: limit,
    totalLimit: limit,
    daily: limit,
    weekly: limit,
    monthly: limit,
    budget: money.nullable().default(null),
    funding: z.enum(["PLATFORM", "MERCHANT", "SHARED"]).default("PLATFORM"),
    merchantBps: z.int().min(0).max(10000).default(0),
    stackAuto: z.boolean().default(false),
    stackDeal: z.boolean().default(false),
    priority: z.int().min(0).max(9999).default(0),
    exclusiveGroup: z.string().trim().max(80).nullable().default(null),
    restoration: z
      .enum([
        "NEVER_RESTORE",
        "RESTORE_ON_MERCHANT_CANCELLATION",
        "RESTORE_ON_ELIGIBLE_CUSTOMER_CANCELLATION",
        "RESTORE_BEFORE_APPOINTMENT_CUTOFF",
      ])
      .default("NEVER_RESTORE"),
    cutoffMinutes: money.default(0),
  })
  .refine(
    (p) =>
      p.startsAt < p.endsAt &&
      (!p.percent || p.value <= 10000) &&
      (!p.appointmentFrom ||
        !p.appointmentUntil ||
        p.appointmentFrom < p.appointmentUntil) &&
      (p.minuteFrom ?? 0) < (p.minuteUntil ?? 1440) &&
      (p.funding === "PLATFORM" || p.businessId !== null),
    "Invalid schedule, percentage or funding scope.",
  );
const code = z
  .string()
  .trim()
  .transform(normalize)
  .pipe(z.string().regex(/^[A-Z0-9][A-Z0-9_-]{2,31}$/));
const command = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("create"),
    config: spec,
    code: code.optional(),
  }),
  z.strictObject({
    action: z.literal("edit"),
    id: z.uuid(),
    version: z.int(),
    config: spec,
    confirm: z.literal(true),
  }),
  z.strictObject({ action: z.literal("duplicate"), id: z.uuid() }),
  z.strictObject({
    action: z.literal("code"),
    id: z.uuid(),
    code: code.optional(),
    expiresAt: date.optional(),
  }),
  z.strictObject({
    action: z.literal("state"),
    id: z.uuid(),
    state: z.enum(["ACTIVE", "PAUSED", "ARCHIVED"]),
    confirm: z.literal(true),
  }),
  z.strictObject({
    action: z.literal("assign"),
    id: z.uuid(),
    customerId: z.uuid(),
    assigned: z.boolean(),
  }),
  z.strictObject({
    action: z.literal("block"),
    id: z.uuid().optional(),
    groupId: z.uuid().optional(),
    customerId: z.uuid(),
    reason: z.string().trim().min(1).max(300),
    until: date.optional(),
  }),
  z.strictObject({ action: z.literal("unblock"), restrictionId: z.uuid() }),
  z.strictObject({
    action: z.literal("group"),
    name: z.string().min(1).max(100),
    perCustomer: z.int().positive(),
  }),
  z.strictObject({
    action: z.literal("target"),
    id: z.uuid(),
    field: z.enum([
      "businessId",
      "branchId",
      "categoryId",
      "serviceId",
      "resourceId",
    ]),
    targetId: z.uuid(),
    remove: z.boolean().optional(),
  }),
  z.strictObject({
    action: z.literal("preview"),
    id: z.uuid(),
    slotId: z.uuid(),
    dealId: z.uuid().optional(),
    customerId: z.uuid().optional(),
  }),
]);
const forbidden = (): never => {
  throw new BookingError(403, "FORBIDDEN", "You cannot manage this campaign.");
};
const invalid = (message: string): never => {
  throw new BookingError(400, "INVALID_INPUT", message);
};
async function rights(tx: Tx, user: string) {
  const actor = await tx.user.findFirst({
    where: { id: user, suspended: false },
    include: {
      memberships: { where: { role: "OWNER" }, select: { businessId: true } },
    },
  });
  if (!actor || actor.role === "CUSTOMER") return forbidden();
  const admin = actor.role === "ADMIN",
    businesses = actor.memberships.map((x) => x.businessId);
  const scope: Prisma.PromotionWhereInput = admin
    ? {}
    : { businessId: { in: businesses }, funding: "MERCHANT" };
  return { admin, businesses, scope };
}
export async function manage(user: string, input: unknown) {
  const parsed = command.safeParse(input);
  if (!parsed.success)
    return invalid("Check the campaign settings, amounts and schedule.");
  const c = parsed.data;
  return database().$transaction(async (tx) => {
    await ledgerLock(tx);
    const { admin, businesses, scope } = await rights(tx, user);
    const now = await clock(tx);
    async function owned(id: string) {
      const p = await tx.promotion.findFirst({
        where: { AND: [scope, { id }] },
      });
      if (!p) return forbidden();
      return p;
    }
    async function log(
      action: string,
      promotionId: string | null,
      details: Prisma.InputJsonObject,
    ) {
      await tx.promotionEvent.create({
        data: { promotionId, actorId: user, action, details },
      });
    }
    const p = "id" in c && c.id ? await owned(c.id) : null;
    if (
      p?.state === "ARCHIVED" &&
      c.action !== "duplicate" &&
      c.action !== "preview"
    )
      return invalid("Archived campaigns are read-only.");
    if (c.action === "group") {
      if (!admin) return forbidden();
      const group = await tx.promotionGroup.create({
        data: { name: c.name, perCustomer: c.perCustomer },
      });
      await log("group.created", null, { groupId: group.id });
      return group;
    }
    if (c.action === "unblock") {
      const r = await tx.promotionRestriction.findUnique({
        where: { id: c.restrictionId },
      });
      if (!r) return forbidden();
      if (r.promotionId) await owned(r.promotionId);
      else if (!admin) return forbidden();
      await tx.promotionRestriction.update({
        where: { id: r.id },
        data: { revokedAt: now },
      });
      await log("access.unblocked", r.promotionId, { restrictionId: r.id });
      return { id: r.id };
    }
    if (c.action === "block" || c.action === "assign") {
      if (
        !(await tx.user.count({
          where: { id: c.customerId, role: { in: ["CUSTOMER", "OWNER"] } },
        }))
      )
        return invalid("Choose a customer account.");
      if (c.action === "assign") {
        const key = { promotionId: c.id, customerId: c.customerId };
        if (c.assigned)
          await tx.promotionAssignment.upsert({
            where: { promotionId_customerId: key },
            update: {},
            create: key,
          });
        else await tx.promotionAssignment.deleteMany({ where: key });
        await log(c.assigned ? "access.assigned" : "access.unassigned", c.id, {
          customerId: c.customerId,
        });
        return { id: c.id };
      }
      if (!c.id && !admin) return forbidden();
      if ((c.id && c.groupId) || (c.until && c.until <= now))
        return invalid("Check the restriction scope and expiry.");
      const restriction = await tx.promotionRestriction.create({
        data: {
          promotionId: c.id,
          groupId: c.groupId,
          customerId: c.customerId,
          reason: c.reason,
          until: c.until,
        },
      });
      await log("access.blocked", c.id ?? null, {
        restrictionId: restriction.id,
        reason: c.reason,
        customerId: c.customerId,
      });
      return { id: restriction.id };
    }
    if (c.action === "create" || c.action === "edit") {
      const data = c.config;
      if (
        !admin &&
        (data.funding !== "MERCHANT" ||
          !data.businessId ||
          !businesses.includes(data.businessId) ||
          data.groupId !== null)
      )
        return forbidden();
      if (
        c.action === "edit" &&
        (p!.version !== c.version ||
          p!.businessId !== data.businessId ||
          p!.groupId !== data.groupId)
      )
        return invalid(
          "Refresh the campaign. Its business and group are fixed.",
        );
      if (data.businessId) {
        const branch = {
          businessId: data.businessId,
          ...(data.branchId ? { id: data.branchId } : {}),
        };
        if (
          (data.branchId &&
            !(await tx.businessBranch.count({ where: branch }))) ||
          (data.serviceId &&
            !(await tx.service.count({
              where: { id: data.serviceId, branch },
            }))) ||
          (data.resourceId &&
            !(await tx.resource.count({
              where: { id: data.resourceId, branch },
            })))
        )
          return invalid("Select targets from the campaign business.");
      }
      if (c.action === "edit") {
        const taken = await tx.couponRedemption.aggregate({
          where: {
            promotionId: c.id,
            status: { in: ["RESERVED", "REDEEMED"] },
          },
          _sum: { amount: true, merchant: true, platform: true },
          _count: true,
        });
        if (
          (data.merchantBudget !== null &&
            data.merchantBudget < (taken._sum.merchant ?? 0)) ||
          (data.platformBudget !== null &&
            data.platformBudget < (taken._sum.platform ?? 0)) ||
          (data.budget !== null && data.budget < (taken._sum.amount ?? 0)) ||
          (data.totalLimit !== null && data.totalLimit < taken._count)
        )
          return invalid(
            "The limit must cover existing reservations and redemptions.",
          );
      }
      const item =
        c.action === "edit"
          ? await tx.promotion.update({
              where: { id: c.id },
              data: { ...data, version: { increment: 1 } },
            })
          : await tx.promotion.create({ data });
      if (c.action === "create" && !data.automatic)
        await tx.couponCode.create({
          data: {
            promotionId: item.id,
            code: c.code ?? randomBytes(6).toString("hex").toUpperCase(),
          },
        });
      await log("campaign." + c.action, item.id, {
        version: item.version,
        config: JSON.parse(JSON.stringify(data)),
      });
      return { id: item.id };
    }
    if (c.action === "target") {
      const businessId = p!.businessId,
        check = businessId ? { businessId } : {};
      const permitted =
        c.field === "businessId"
          ? (!businessId || businessId === c.targetId) &&
            (await tx.business.count({ where: { id: c.targetId } }))
          : c.field === "branchId"
            ? await tx.businessBranch.count({
                where: { id: c.targetId, ...check },
              })
            : c.field === "resourceId"
              ? await tx.resource.count({
                  where: { id: c.targetId, branch: check },
                })
              : c.field === "serviceId"
                ? await tx.service.count({
                    where: { id: c.targetId, branch: check },
                  })
                : await tx.category.count({ where: { id: c.targetId } });
      if (!permitted) return forbidden();
      const where = { promotionId: c.id, [c.field]: c.targetId };
      if (c.remove) await tx.promotionTarget.deleteMany({ where });
      else if (!(await tx.promotionTarget.count({ where })))
        await tx.promotionTarget.create({ data: where });
      await tx.promotion.update({
        where: { id: c.id },
        data: { version: { increment: 1 } },
      });
      await log("campaign.target", c.id, {
        field: c.field,
        targetId: c.targetId,
        removed: c.remove ?? false,
      });
      return { id: c.id };
    }
    if (c.action === "preview") {
      const selection = await slotPrice(tx, c.slotId, c.dealId ?? null, now);
      if (!admin && !businesses.includes(selection.slot.branch.businessId))
        return forbidden();
      const commission = await rate(tx);
      const projection = priceBill(
        selection,
        [
          adjustment(
            p!,
            discount(p!, selection.sale, selection.original),
            null,
          ),
        ],
        commission,
      );
      if (!c.customerId)
        return { ...projection, eligibility: "Illustrative projection" };
      if (!admin) return forbidden();
      if (
        !(await tx.user.count({
          where: {
            id: c.customerId,
            role: { in: ["OWNER", "CUSTOMER"] },
            suspended: false,
          },
        }))
      )
        return invalid("Choose an active customer account.");
      const selected = p!.automatic
        ? null
        : await tx.couponCode.findFirst({
            where: { promotionId: c.id },
            orderBy: { code: "asc" },
          });
      const simulation = await evaluate(
        tx,
        selection,
        c.customerId,
        now,
        selected?.id ?? null,
        commission,
        true,
      );
      return {
        ...simulation.bill,
        eligibility:
          simulation.reason ??
          (simulation.bill.adjustments.some((a) => a.promotionId === c.id)
            ? "Eligible"
            : "Unavailable"),
      };
    }
    if (c.action === "code") {
      if (p!.automatic)
        return invalid("Automatic promotions have no coupon code.");
      const item = await tx.couponCode.create({
        data: {
          promotionId: c.id,
          code: c.code ?? randomBytes(6).toString("hex").toUpperCase(),
          expiresAt: c.expiresAt,
        },
      });
      await log("code.created", c.id, { codeId: item.id });
      return { id: item.id, code: item.code };
    }
    if (c.action === "duplicate") {
      const { id: sourceId, version, state, ...config } = p!;
      void version;
      void state;
      const item = await tx.promotion.create({
        data: { ...config, name: config.name + " copy" },
      });
      const targets = await tx.promotionTarget.findMany({
        where: { promotionId: sourceId },
      });
      for (const t of targets) {
        await tx.promotionTarget.create({
          data: {
            promotionId: item.id,
            businessId: t.businessId,
            branchId: t.branchId,
            categoryId: t.categoryId,
            resourceId: t.resourceId,
            serviceId: t.serviceId,
          },
        });
      }
      if (!item.automatic)
        await tx.couponCode.create({
          data: {
            promotionId: item.id,
            code: randomBytes(6).toString("hex").toUpperCase(),
          },
        });
      await log("campaign.duplicated", item.id, { sourceId });
      return { id: item.id };
    }
    const next: CampaignState =
      c.state === "ACTIVE" && p!.startsAt > now ? "SCHEDULED" : c.state;
    const transitions: Record<string, string[]> = {
      DRAFT: ["ACTIVE", "SCHEDULED", "ARCHIVED"],
      SCHEDULED: ["PAUSED", "ARCHIVED"],
      ACTIVE: ["PAUSED", "ARCHIVED"],
      PAUSED: ["ACTIVE", "SCHEDULED", "ARCHIVED"],
      EXPIRED: ["ARCHIVED"],
      EXHAUSTED: ["PAUSED", "ARCHIVED"],
    };
    if (
      !transitions[p!.state]?.includes(next) ||
      (c.state === "ACTIVE" && p!.endsAt <= now)
    )
      return invalid("This campaign cannot make that transition.");
    await tx.promotion.update({
      where: { id: c.id },
      data: { state: next, version: { increment: 1 } },
    });
    await log("campaign.state", c.id, { from: p!.state, to: next });
    return { id: c.id };
  });
}
export async function campaignDesk(user: string) {
  return database().$transaction(async (tx) => {
    const { admin, businesses, scope } = await rights(tx, user);
    const campaigns = await tx.promotion.findMany({
      where: scope,
      include: { codes: true, assignments: true, targets: true },
      orderBy: { name: "asc" },
    });
    const ids = campaigns.map((c) => c.id);
    const redemptions = await tx.couponRedemption.findMany({
      where: { promotionId: { in: ids } },
      orderBy: { createdAt: "desc" },
      include: {
        booking: {
          select: {
            pricePaise: true,
            status: true,
            settlement: { select: { platformPaise: true } },
          },
        },
      },
    });
    const events = await tx.promotionEvent.findMany({
      where: admin ? {} : { promotionId: { in: ids } },
      orderBy: { at: "desc" },
    });
    const restrictions = await tx.promotionRestriction.findMany({
      where: admin ? {} : { promotionId: { in: ids } },
      orderBy: { id: "desc" },
    });
    return {
      admin,
      analytics: await campaignAnalytics(tx, ids),
      businesses: await tx.business.findMany({
        where: admin ? {} : { id: { in: businesses } },
        select: { id: true, name: true },
      }),
      groups: admin ? await tx.promotionGroup.findMany() : [],
      campaigns,
      redemptions,
      events,
      restrictions,
    };
  });
}
export async function reconcileCampaigns() {
  return database().$transaction(async (tx) => {
    await ledgerLock(tx);
    const now = await clock(tx);
    // Repair interrupted/imported ledger rows only when durable booking history establishes the outcome.
    const pending = await tx.couponRedemption.findMany({
      where: {
        status: "RESERVED",
        booking: {
          OR: [
            {
              status: { in: ["EXPIRED", "CANCELLED"] },
              history: { none: { status: "CONFIRMED" } },
            },
            {
              status: { in: ["CONFIRMED", "COMPLETED"] },
              settlement: { isNot: null },
            },
          ],
        },
      },
      select: {
        id: true,
        promotionId: true,
        bookingId: true,
        booking: { select: { status: true } },
      },
      orderBy: { id: "asc" },
      take: 100,
    });
    for (const row of pending) {
      const status =
        row.booking.status === "EXPIRED"
          ? "EXPIRED"
          : row.booking.status === "CANCELLED"
            ? "RELEASED"
            : "REDEEMED";
      await tx.couponRedemption.update({
        where: { id: row.id },
        data: { status },
      });
      await tx.promotionEvent.create({
        data: {
          promotionId: row.promotionId,
          action: "redemption.reconciled",
          details: { bookingId: row.bookingId, from: "RESERVED", to: status },
        },
      });
    }
    const campaigns = await tx.promotion.findMany({
      where: { state: { in: ["ACTIVE", "SCHEDULED", "EXHAUSTED", "PAUSED"] } },
    });
    for (const p of campaigns) {
      let state = p.state;
      if (p.endsAt <= now) state = "EXPIRED";
      else if (p.state !== "PAUSED" && p.startsAt <= now) {
        const used = await tx.couponRedemption.aggregate({
          where: {
            promotionId: p.id,
            status: { in: ["RESERVED", "REDEEMED"] },
          },
          _sum: { amount: true, merchant: true, platform: true },
          _count: true,
        });
        state =
          (p.totalLimit !== null && used._count >= p.totalLimit) ||
          (p.budget !== null && (used._sum.amount ?? 0) >= p.budget) ||
          (p.funding !== "PLATFORM" &&
            (p.funding !== "SHARED" || p.merchantBps > 0) &&
            p.merchantBudget !== null &&
            (used._sum.merchant ?? 0) >= p.merchantBudget) ||
          (p.funding !== "MERCHANT" &&
            (p.funding !== "SHARED" || p.merchantBps < 10000) &&
            p.platformBudget !== null &&
            (used._sum.platform ?? 0) >= p.platformBudget)
            ? "EXHAUSTED"
            : "ACTIVE";
      }
      if (state !== p.state) {
        await tx.promotion.update({ where: { id: p.id }, data: { state } });
        await tx.promotionEvent.create({
          data: {
            promotionId: p.id,
            action: "campaign.reconciled",
            details: { from: p.state, to: state },
          },
        });
      }
    }
  });
}
