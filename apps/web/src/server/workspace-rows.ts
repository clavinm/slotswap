import { eligibleConfirmedCancellation, getBooking } from "@slotswap/domain";
import { database } from "@slotswap/database";
import type { viewer } from "./auth";
import { ownerScope } from "./businesses";

export async function workspaceRows(
  user: NonNullable<Awaited<ReturnType<typeof viewer>>>,
  personal = false,
): Promise<{ id: string; text: string; canCancel?: boolean }[]> {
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
      expiresAt: true,
      pricePaise: true,
      slot: { select: { startsAt: true, service: { select: { name: true } } } },
    },
  });
  return Promise.all(
    bookings.map(async ({ id, status, expiresAt, slot, pricePaise }) => {
      if (
        expiresAt &&
        +expiresAt <= Date.now() &&
        (status === "RESERVED" || status === "PAYMENT_PENDING")
      )
        status = (await getBooking(user.id, id)).status;
      const held = status === "RESERVED" || status === "PAYMENT_PENDING";
      return {
        id,
        canCancel:
          held ||
          (status === "CONFIRMED" &&
            eligibleConfirmedCancellation(slot.startsAt, new Date())),
        text: [
          slot.service.name,
          slot.startsAt.toLocaleString("en-IN", {
            timeZone: "Asia/Kolkata",
            dateStyle: "medium",
            timeStyle: "short",
          }),
          status.toLowerCase().replaceAll("_", " "),
          new Intl.NumberFormat("en-IN", {
            style: "currency",
            currency: "INR",
          }).format(pricePaise / 100),
          ...(held && expiresAt
            ? [
                "Hold ends " +
                  expiresAt.toLocaleTimeString("en-IN", {
                    timeZone: "Asia/Kolkata",
                  }) +
                  " IST",
              ]
            : []),
        ].join(" · "),
      };
    }),
  );
}
