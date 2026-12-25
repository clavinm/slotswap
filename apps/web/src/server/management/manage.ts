import { cancelBooking } from "@slotswap/domain";
import { publish, quote } from "@slotswap/domain/recovery";
import { money } from "@/features/marketplace/query";
import type { Command } from "@/features/business/contracts";
import { block, generate, reconcile } from "./calendar";
import { ManagementError, requireMatch, type Actor, type Tx } from "./http";
export async function authorizeOwner(tx: Tx, actor: Actor, businessId: string) {
  if (actor.role !== "OWNER")
    throw new ManagementError(403, "Owner access required.");
  // Serialize catalog, hours and inventory changes within this business.
  const [business] = await tx.$queryRaw<
    { status: string }[]
  >`SELECT b.status FROM "Business" b JOIN "BusinessMembership" m ON m."businessId"=b.id WHERE b.id=${businessId}::uuid AND m."userId"=${actor.id}::uuid AND m.role='OWNER' AND b."archivedAt" IS NULL FOR UPDATE OF b,m`;
  requireMatch(business);
  if (business.status !== "APPROVED")
    throw new ManagementError(
      409,
      "The business must be approved before editing.",
    );
}
export async function manage(
  tx: Tx,
  actor: Actor,
  businessId: string,
  input: Command,
) {
  if (input.action === "booking.cancel") {
    const booking = await cancelBooking(
      tx,
      input.bookingId,
      actor.id,
      businessId,
    );
    return { id: booking.id, message: "Booking cancellation processed." };
  }
  const result = await apply(tx, businessId, input);
  if (input.action === "price.preview") return result;
  if (input.action !== "deal.publish" && input.action !== "deal.withdraw")
    await tx.outboxEvent.create({
      data: { kind: "catalog.updated", payload: { businessId } },
    });
  await tx.auditLog.create({
    data: {
      actorId: actor.id,
      businessId,
      action: input.action,
      target: result.id ?? businessId,
    },
  });
  return result;
}
async function apply(
  tx: Tx,
  businessId: string,
  input: Exclude<Command, { action: "booking.cancel" }>,
): Promise<{ message: string; id?: string; count?: number }> {
  if (input.action === "policy.save") {
    const {
      rules,
      autoPublish,
      dynamicPricing,
      defaultDiscountBps,
      maxDiscountBps,
      minimumPaise,
      minLeadMinutes,
      maxWindowMinutes,
      cancelLeadMinutes,
      refundBps,
    } = input;
    const policy = {
      autoPublish,
      dynamicPricing,
      defaultDiscountBps,
      maxDiscountBps,
      minimumPaise,
      minLeadMinutes,
      maxWindowMinutes,
      cancelLeadMinutes,
      refundBps,
    };
    if (
      policy.maxWindowMinutes <= policy.minLeadMinutes ||
      new Set(rules.map((r) => r.minutesBefore)).size !== rules.length
    )
      throw new ManagementError(
        400,
        "Choose a booking window greater than the lead time and distinct thresholds.",
      );
    await tx.business.update({ where: { id: businessId }, data: policy });
    await tx.pricingRule.deleteMany({ where: { businessId } });
    await tx.pricingRule.createMany({
      data: rules.map((r) => ({ ...r, businessId })),
    });
    return { id: businessId, message: "Recovery settings saved." };
  }
  if (input.action === "price.preview") {
    const now = new Date(),
      price = await quote(
        tx,
        businessId,
        input.original,
        input.fixed,
        new Date(+now + 60000 * input.remaining),
        now,
      );
    if (input.fixed !== null && price !== input.fixed)
      return {
        message: "This fixed price is outside the business price limits.",
      };
    return {
      message:
        price === null
          ? "No offer is available below the minimum price."
          : "Estimated price " +
            money(price) +
            " · Savings " +
            money(input.original - price),
    };
  }
  if (input.action === "deal.publish") {
    const [{ now }] = await tx.$queryRaw<
      { now: Date }[]
    >`SELECT clock_timestamp() AS now`;
    const deal = await publish(tx, businessId, input, now);
    return { id: deal!.id, message: "Offer published." };
  }
  if (input.action === "deal.withdraw") {
    const deal = await tx.deal.findFirst({
      where: {
        id: input.dealId,
        slot: { resource: { branch: { businessId } } },
      },
      include: { slot: true },
    });
    requireMatch(deal);
    if (deal.slot.status !== "AVAILABLE")
      throw new ManagementError(
        409,
        "An active reservation protects this offer.",
      );
    const changed =
      await tx.$executeRaw`UPDATE "Deal" SET status='WITHDRAWN' WHERE id=${deal.id}::uuid AND status='ACTIVE' AND "cutoffAt">clock_timestamp()`;
    if (!changed)
      throw new ManagementError(
        409,
        "Only a currently published offer can be withdrawn.",
      );
    await tx.outboxEvent.create({
      data: {
        kind: "deal.withdrawn",
        payload: { dealId: deal.id, slotId: deal.slotId, businessId },
      },
    });
    return { id: deal.id, message: "Offer withdrawn." };
  }
  if (input.action === "branch.save") {
    const { id, name, locality, latitude, longitude } = input;
    const data = { name, locality, city:input.city,latitude, longitude };
    if (id) {
      requireMatch(
        (
          await tx.businessBranch.updateMany({
            where: { id, businessId },
            data,
          })
        ).count,
      );
      return { id, message: "Branch updated." };
    }
    const branch = await tx.businessBranch.create({
      data: { ...data, businessId },
    });
    return { id: branch.id, message: "Branch added." };
  }
  const { branchId } = input;
  requireMatch(
    await tx.businessBranch.findFirst({
      where: { id: branchId, businessId },
      select: { id: true },
    }),
  );
  switch (input.action) {
    case "resource.save":
    case "service.save": {
      if (input.categoryId)
        requireMatch(
          await tx.category.findUnique({
            where: { id: input.categoryId },
            select: { id: true },
          }),
        );
      const common = {
        name: input.name,
        archivedAt: input.active ? null : new Date(),
        branchId,
        pricePaise: input.pricePaise,
      };
      let id = input.id;
      if (input.action === "resource.save") {
        const data = {
          ...common,
          categoryId: input.categoryId,
          capacity: input.capacity,
          imageUrls: input.imageUrls,
        };
        if (id)
          requireMatch(
            (await tx.resource.updateMany({ where: { id, branchId }, data }))
              .count,
          );
        else id = (await tx.resource.create({ data })).id;
      } else {
        const data = {
          ...common,
          categoryId: input.categoryId,
          pricePaise: input.pricePaise,
          durationMinutes: input.durationMinutes,
        };
        if (id)
          requireMatch(
            (await tx.service.updateMany({ where: { id, branchId }, data }))
              .count,
          );
        else id = (await tx.service.create({ data })).id;
      }
      if (input.id) await reconcile(tx, branchId);
      return {
        id,
        message:
          input.action === "resource.save"
            ? "Resource saved."
            : "Service saved.",
      };
    }
    case "hours.add": {
      const { weekday, openMinute, closeMinute } = input;
      if (openMinute >= closeMinute)
        throw new ManagementError(
          400,
          "Closing time must be after opening time.",
        );
      const overlapping = await tx.operatingHour.findFirst({
        where: {
          branchId,
          weekday,
          openMinute: { lt: closeMinute },
          closeMinute: { gt: openMinute },
        },
      });
      if (overlapping)
        throw new ManagementError(
          409,
          "These operating hours overlap an existing window.",
        );
      const row = await tx.operatingHour.create({
        data: { branchId, weekday, openMinute, closeMinute },
      });
      return { id: row.id, message: "Operating hours added." };
    }
    case "hours.remove": {
      requireMatch(
        (
          await tx.operatingHour.deleteMany({
            where: { id: input.id, branchId },
          })
        ).count,
      );
      await reconcile(tx, branchId);
      return { id: input.id, message: "Operating hours removed." };
    }
    case "holiday.set": {
      const date = new Date(input.date + "T00:00:00Z");
      if (input.closed) {
        await tx.businessHoliday.createMany({
          data: { branchId, date },
          skipDuplicates: true,
        });
        await reconcile(tx, branchId);
      } else await tx.businessHoliday.deleteMany({ where: { branchId, date } });
      return {
        id: branchId,
        message: input.closed ? "Holiday added." : "Holiday removed.",
      };
    }
    case "slots.generate":
      return generate(
        tx,
        branchId,
        input.serviceId,
        input.resourceId,
        input.date,
      );
    case "slot.block": {
      const slot = await tx.slot.findFirst({
        where: { id: input.id, branchId },
      });
      requireMatch(slot);
      if (
        slot.retiredAt ||
        +slot.startsAt <= Date.now() ||
        !["BLOCKED", "AVAILABLE"].includes(slot.status)
      )
        throw new ManagementError(
          409,
          "Only future, unreserved slots can be changed.",
        );
      if (input.blocked && slot.status === "AVAILABLE")
        await block(tx, [slot.id]);
      if (!input.blocked && slot.status === "BLOCKED") {
        if (!(await reconcile(tx, branchId, slot.id)))
          return {
            id: slot.id,
            message: "Block released. Generate slots for the current schedule.",
          };
        requireMatch(
          (
            await tx.slot.updateMany({
              where: { id: slot.id, branchId, status: "BLOCKED" },
              data: { status: "AVAILABLE" },
            })
          ).count,
        );
      }
      return {
        id: slot.id,
        message: input.blocked ? "Slot blocked." : "Slot reopened.",
      };
    }
  }
}
