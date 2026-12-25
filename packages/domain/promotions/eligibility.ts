import type { CouponCode, Promotion, PromotionTarget } from "@prisma/client";
import { BookingError } from "../state";
import {
  adjustment,
  discount,
  priceBill,
  type Adjustment,
  type Selection,
  type Tx,
} from "./pricing";
const reasons = {
  COUPON_NOT_FOUND: "This coupon is not available for your account.",
  COUPON_EXPIRED: "This coupon has expired.",
  COUPON_NOT_STARTED: "This offer has not started.",
  CAMPAIGN_UNAVAILABLE: "This offer is no longer available.",
  MINIMUM_VALUE_NOT_MET: "Minimum booking value has not been reached.",
  BUSINESS_NOT_ELIGIBLE: "This offer does not apply to this venue or service.",
  CATEGORY_NOT_ELIGIBLE: "This offer does not apply to this category.",
  APPOINTMENT_NOT_ELIGIBLE: "Choose an eligible appointment date and time.",
  CUSTOMER_NOT_ELIGIBLE: "This coupon is not available for your account.",
  FIRST_BOOKING_REQUIRED:
    "This offer is available only for your first booking.",
  USER_LIMIT_REACHED: "You have already used this coupon.",
  CAMPAIGN_LIMIT_REACHED: "This offer has reached its usage limit.",
  BUDGET_EXHAUSTED: "This offer has reached its budget.",
  STACKING_NOT_ALLOWED:
    "This coupon cannot be combined with your existing offer.",
};
type Reason = keyof typeof reasons;
export function rejectCoupon(reason: Reason): never {
  throw new BookingError(409, reason, reasons[reason]);
}
export function normalize(code: string) {
  return code.trim().toUpperCase();
}
export async function ledgerLock(tx: Tx) {
  // Serialize allowance decisions across campaign groups. Reads can run concurrently.
  await tx.$queryRaw`SELECT 1 FROM pg_advisory_xact_lock(772043918)`;
}
const activeUsage = {
  in: ["RESERVED", "REDEEMED"] as ("RESERVED" | "REDEEMED")[],
};
function periods(now: Date) {
  const day = new Date(now);
  day.setUTCHours(0, 0, 0, 0);
  const week = new Date(day);
  week.setUTCDate(day.getUTCDate() - ((day.getUTCDay() + 6) % 7));
  const month = new Date(day);
  month.setUTCDate(1);
  return { daily: day, weekly: week, monthly: month };
}
function target(p: Campaign, s: Selection, now: Date): Reason | null {
  const { slot } = s;
  if (p.endsAt <= now || p.state === "EXPIRED") return "COUPON_EXPIRED";
  if (p.startsAt > now) return "COUPON_NOT_STARTED";
  if (
    !["ACTIVE", "SCHEDULED", "EXHAUSTED"].includes(p.state) ||
    p.funding === "PAYMENT_PARTNER"
  )
    return "CAMPAIGN_UNAVAILABLE";
  if (
    (p.businessId && p.businessId !== slot.branch.businessId) ||
    (p.locality &&
      p.locality.toLowerCase() !== slot.branch.locality.toLowerCase())
  )
    return "BUSINESS_NOT_ELIGIBLE";
  if (p.city && p.city.toLowerCase() !== slot.branch.city?.toLowerCase())
    return "BUSINESS_NOT_ELIGIBLE";
  const ids = {
    businessId: slot.branch.businessId,
    branchId: slot.branchId,
    serviceId: slot.serviceId,
    resourceId: slot.resourceId,
    categoryId: slot.resource.categoryId ?? slot.service.categoryId,
  };
  for (const key of Object.keys(ids) as (keyof typeof ids)[]) {
    const options = p.targets.filter((t) => t[key] !== null);
    if (
      (p[key] || options.length) &&
      p[key] !== ids[key] &&
      !options.some((t) => t[key] === ids[key])
    )
      return key === "categoryId"
        ? "CATEGORY_NOT_ELIGIBLE"
        : "BUSINESS_NOT_ELIGIBLE";
  }
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: slot.branch.timezone,
    weekday: "short",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(slot.startsAt);
  const part = (key: string) => parts.find((v) => v.type === key)?.value ?? "";
  const day = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(
    part("weekday"),
  );
  const minute = Number(part("hour")) * 60 + Number(part("minute"));
  if (
    (p.appointmentFrom && slot.startsAt < p.appointmentFrom) ||
    (p.appointmentUntil && slot.startsAt >= p.appointmentUntil) ||
    (p.weekdays.length && !p.weekdays.includes(day)) ||
    minute < (p.minuteFrom ?? 0) ||
    minute >= (p.minuteUntil ?? 1440)
  )
    return "APPOINTMENT_NOT_ELIGIBLE";
  if (s.sale < p.minimum) return "MINIMUM_VALUE_NOT_MET";
  if (s.dealId && !p.stackDeal) return "STACKING_NOT_ALLOWED";
  return null;
}
type Campaign = Promotion & {
  targets: PromotionTarget[];
  codes: CouponCode[];
  assignments: { customerId: string }[];
  group: { perCustomer: number } | null;
};
async function usage(tx: Tx, p: Campaign, user: string, now: Date) {
  const where = { promotionId: p.id, status: activeUsage };
  const totals = await tx.couponRedemption.aggregate({
    where,
    _count: true,
    _sum: { amount: true, merchant: true, platform: true },
  });
  if (p.totalLimit !== null && totals._count >= p.totalLimit)
    return { reason: "CAMPAIGN_LIMIT_REACHED" as const };
  if (
    p.perUser !== null &&
    (await tx.couponRedemption.count({
      where: { ...where, customerId: user },
    })) >= p.perUser
  )
    return { reason: "USER_LIMIT_REACHED" as const };
  for (const [key, from] of Object.entries(periods(now))) {
    const limit = p[key as "daily" | "weekly" | "monthly"];
    if (
      limit !== null &&
      (await tx.couponRedemption.count({
        where: { ...where, createdAt: { gte: from } },
      })) >= limit
    )
      return { reason: "CAMPAIGN_LIMIT_REACHED" as const };
  }
  const groupRemaining = p.group
    ? p.group.perCustomer -
      (await tx.couponRedemption.count({
        where: {
          customerId: user,
          groupSnapshot: p.groupId,
          status: activeUsage,
        },
      }))
    : Infinity;
  return {
    merchantLeft:
      p.merchantBudget === null
        ? Infinity
        : p.merchantBudget - (totals._sum.merchant ?? 0),
    platformLeft:
      p.platformBudget === null
        ? Infinity
        : p.platformBudget - (totals._sum.platform ?? 0),
    remaining:
      p.budget === null ? Infinity : p.budget - (totals._sum.amount ?? 0),
    groupRemaining,
  };
}
export async function evaluate(
  tx: Tx,
  selection: Selection,
  user: string,
  now: Date,
  selected: string | null,
  rate: number,
  final = false,
) {
  const campaigns = await tx.promotion.findMany({
    where: {
      ...(final
        ? {
            AND: [
              {
                OR: [
                  { automatic: true },
                  ...(selected ? [{ codes: { some: { id: selected } } }] : []),
                ],
              },
            ],
          }
        : {}),
      OR: [
        {
          state: {
            in: ["ACTIVE", "SCHEDULED", "PAUSED", "EXPIRED", "EXHAUSTED"],
          },
          OR: [
            { businessId: null },
            { businessId: selection.slot.branch.businessId },
          ],
        },
        ...(selected ? [{ codes: { some: { id: selected } } }] : []),
      ],
    },
    include: {
      targets: true,
      codes: { orderBy: { code: "asc" } },
      assignments: {
        where: { customerId: user },
        select: { customerId: true },
      },
      group: true,
    },
    orderBy: [{ priority: "desc" }, { id: "asc" }],
  });
  const blocked = await tx.promotionRestriction.findMany({
    where: {
      customerId: user,
      revokedAt: null,
      OR: [{ until: null }, { until: { gt: now } }],
    },
  });
  const prior = await tx.booking.findFirst({
    where: {
      customerId: user,
      OR: [
        {
          status: {
            in: ["CONFIRMED", "COMPLETED", "REFUND_PENDING", "REFUNDED"],
          },
        },
        { history: { some: { status: "CONFIRMED" } } },
      ],
      redemptions: { none: { firstOnly: true, status: "REVERSED" } },
    },
    select: { id: true },
  });
  const firstHeld = await tx.couponRedemption.findFirst({
    where: { customerId: user, firstOnly: true, status: "RESERVED" },
    select: { id: true },
  });
  type Candidate = {
    p: Campaign;
    code: CouponCode | null;
    reason: Reason | null;
    budget: number;
    groupRemaining: number;
    merchantLeft: number;
    platformLeft: number;
    visible: boolean;
  };
  const candidates: Candidate[] = [];
  for (const p of campaigns) {
    const assigned = p.assignments.length > 0;
    if (["PRIVATE", "SELECTED_CUSTOMERS"].includes(p.access) && !assigned)
      continue;
    let reason = target(p, selection, now);
    if (
      blocked.some(
        (b) =>
          b.promotionId === p.id ||
          (b.groupId !== null && b.groupId === p.groupId) ||
          (!b.promotionId && !b.groupId),
      )
    )
      reason = "CUSTOMER_NOT_ELIGIBLE";
    if (
      !reason &&
      (p.firstOnly || p.access === "FIRST_TIME_CUSTOMERS") &&
      (prior || firstHeld)
    )
      reason = "FIRST_BOOKING_REQUIRED";
    const allowance: {
      reason?: Reason;
      remaining?: number;
      groupRemaining?: number;
      merchantLeft?: number;
      platformLeft?: number;
    } = reason ? {} : await usage(tx, p, user, now);
    for (const code of p.automatic ? [null] : p.codes) {
      candidates.push({
        p,
        code,
        reason:
          code?.expiresAt && code.expiresAt <= now
            ? "COUPON_EXPIRED"
            : (reason ?? allowance.reason ?? null),
        budget: allowance.remaining ?? Infinity,
        groupRemaining: allowance.groupRemaining ?? Infinity,
        merchantLeft: allowance.merchantLeft ?? Infinity,
        platformLeft: allowance.platformLeft ?? Infinity,
        visible:
          p.listed &&
          p.access !== "HIDDEN" &&
          p.state !== "DRAFT" &&
          p.state !== "ARCHIVED",
      });
    }
  }
  function scenario(manual: Candidate | null) {
    const adjustments: Adjustment[] = [],
      applied: Campaign[] = [];
    let remaining = selection.sale,
      reason: Reason | null = null;
    function apply(c: Candidate): Reason | null {
      if (c.reason) return c.reason;
      if (
        applied.some(
          (p) =>
            (p.exclusiveGroup && p.exclusiveGroup === c.p.exclusiveGroup) ||
            !p.stackAuto ||
            !c.p.stackAuto,
        )
      )
        return "STACKING_NOT_ALLOWED";
      if (
        c.groupRemaining <=
        applied.filter((p) => p.groupId && p.groupId === c.p.groupId).length
      )
        return "USER_LIMIT_REACHED";
      const amount = discount(c.p, remaining, selection.original);
      if (!amount) return "STACKING_NOT_ALLOWED";
      if (amount > c.budget) return "BUDGET_EXHAUSTED";
      const line = adjustment(c.p, amount, c.code);
      if (line.merchant > c.merchantLeft || line.platform > c.platformLeft)
        return "BUDGET_EXHAUSTED";
      remaining -= amount;
      applied.push(c.p);
      adjustments.push(line);
      return null;
    }
    for (const c of candidates) if (c.p.automatic) apply(c);
    if (manual) reason = apply(manual);
    return { bill: priceBill(selection, adjustments, rate), reason };
  }
  const base = scenario(null);
  const offers = candidates
    .filter((c) => !c.p.automatic && c.visible)
    .map((c) => {
      const result = scenario(c);
      return {
        code: c.code!.code,
        title: c.p.title,
        description: c.p.description,
        terms: c.p.terms,
        minimum: c.p.minimum,
        cap: c.p.cap,
        percent: c.p.percent,
        value: c.p.value,
        expiresAt: new Date(
          Math.min(+c.p.endsAt, +(c.code!.expiresAt ?? c.p.endsAt)),
        ).toISOString(),
        saving: result.reason ? 0 : base.bill.total - result.bill.total,
        reason: result.reason,
        message: result.reason ? reasons[result.reason] : null,
      };
    })
    .sort((a, b) => b.saving - a.saving || a.code.localeCompare(b.code));
  const picked = selected
    ? candidates.find((c) => c.code?.id === selected)
    : null;
  const result = picked ? scenario(picked) : base;
  return {
    bill: result.bill,
    offers,
    best: offers.find((o) => !o.reason)?.code ?? null,
    reason: selected && !picked ? ("COUPON_NOT_FOUND" as const) : result.reason,
  };
}
