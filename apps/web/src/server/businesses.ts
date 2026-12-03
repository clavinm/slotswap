import { database } from "@slotswap/database";
export function ownerScope(userId: string) {
  return {
    archivedAt: null,
    memberships: { some: { userId, role: "OWNER" as const } },
  };
}
export function ownedBusiness(id: string, userId: string) {
  return database().business.findFirst({
    where: { id, ...ownerScope(userId) },
    select: {
      id: true,
      name: true,
      status: true,
      branches: { select: { id: true, name: true, locality: true } },
    },
  });
}
