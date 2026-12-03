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
  const result = await apply(tx, businessId, input);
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
  input: Command,
): Promise<{ message: string; id?: string; count?: number }> {
  if (input.action === "branch.save") {
    const { id, name, locality, latitude, longitude } = input;
    const data = { name, locality, latitude, longitude };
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
