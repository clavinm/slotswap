import { database } from "@slotswap/database";
import type { viewer } from "./auth";
import { ownerScope } from "./businesses";

export async function workspaceRows(
  user: NonNullable<Awaited<ReturnType<typeof viewer>>>,
  personal = false,
) {
  const db = database();
  if (!personal && user.role !== "CUSTOMER") {
    const where =
      user.role === "OWNER"
        ? ownerScope(user.id)
        : { status: "PENDING" as const, archivedAt: null };
    const businesses = await db.business.findMany({
      where,
      select: { id: true, name: true },
      orderBy: { name: "asc" },
    });
    return businesses.map(({ id, name }) => ({ id, text: name }));
  }
  const bookings = await db.booking.findMany({
    where: { customerId: user.id },
    take: 20,
    orderBy: { createdAt: "desc" },
    select: {
      id: true,
      status: true,
      slot: { select: { startsAt: true, service: { select: { name: true } } } },
    },
  });
  return bookings.map(({ id, status, slot }) => ({
    id,
    text: [
      slot.service.name,
      slot.startsAt.toLocaleDateString("en-IN", { timeZone: "Asia/Kolkata" }),
      status.toLowerCase(),
    ].join(" · "),
  }));
}
