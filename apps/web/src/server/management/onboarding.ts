import { ManagementError, requireMatch, type Actor, type Tx } from "./http";
export function authorizeApplicant(actor: Actor) {
  if (actor.role === "ADMIN")
    throw new ManagementError(
      403,
      "Use a customer or owner account to register a business.",
    );
}
export function authorizeReviewer(actor: Actor) {
  if (actor.role !== "ADMIN")
    throw new ManagementError(403, "Administrator access required.");
}
export async function registerBusiness(
  tx: Tx,
  actor: Actor,
  { name }: { name: string },
) {
  const business = await tx.business.create({
    data: { name, memberships: { create: { userId: actor.id } } },
  });
  await tx.user.updateMany({
    where: { id: actor.id, role: "CUSTOMER" },
    data: { role: "OWNER" },
  });
  await tx.auditLog.create({
    data: {
      actorId: actor.id,
      businessId: business.id,
      action: "business.register",
      target: business.id,
    },
  });
  return { id: business.id, message: "Business submitted for review." };
}
export async function reviewBusiness(
  tx: Tx,
  actor: Actor,
  id: string,
  status: "APPROVED" | "REJECTED",
) {
  const changed = await tx.business.updateMany({
    where: { id, archivedAt: null, status: "PENDING" },
    data: { status },
  });
  if (!changed.count) {
    requireMatch(
      await tx.business.findFirst({ where: { id, archivedAt: null } }),
    );
    throw new ManagementError(
      409,
      "This registration has already been reviewed.",
    );
  }
  if (status === "APPROVED")
    await tx.outboxEvent.create({
      data: { kind: "business.approved", payload: { businessId: id } },
    });
  await tx.auditLog.create({
    data: {
      actorId: actor.id,
      businessId: id,
      action: "business." + status.toLowerCase(),
      target: id,
    },
  });
  return {
    message:
      status === "APPROVED" ? "Business approved." : "Business rejected.",
  };
}
