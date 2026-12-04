import { eligibleConfirmedCancellation, getBooking } from "@slotswap/domain";
import { database } from "@slotswap/database";
import type { BookingStatus } from "@prisma/client";
import { bookingsPerPage, type BookingHistory } from "@/lib/customer-sections";
import { ownerScope } from "./businesses";

export function ownerBusinesses(userId: string) {
  return database().business.findMany({
    where: ownerScope(userId),
    select: { id: true, name: true },
    orderBy: { name: "asc" },
  });
}

export type CustomerBooking = {
  id: string;
  status: BookingStatus;
  startsAt: Date;
  expiresAt: Date | null;
  venue: string;
  branch: string;
  timezone: string;
  service: string;
  category: string;
  photo: string | null;
  pricePaise: number;
  canCancel: boolean;
};

export async function customerBookings(
  userId: string,
  history: BookingHistory,
  page: number,
): Promise<CustomerBooking[]> {
  const db = database();
  const now = new Date();
  const bookings = await db.booking.findMany({
    where: {
      customerId: userId,
      ...(history === "completed" ? { status: "COMPLETED" as const } : {}),
      ...(history === "cancelled"
        ? { status: { in: ["CANCELLED", "REFUND_PENDING", "REFUNDED"] } }
        : {}),
      ...(history === "upcoming"
        ? {
            slot: { endsAt: { gt: now } },
            OR: [
              { status: "CONFIRMED" },
              {
                status: { in: ["RESERVED", "PAYMENT_PENDING"] },
                expiresAt: { gt: now },
              },
            ],
          }
        : {}),
      ...(history === "past" ? { slot: { endsAt: { lte: now } } } : {}),
    },
    skip: (page - 1) * bookingsPerPage,
    take: bookingsPerPage + 1,
    orderBy:
      history === "upcoming"
        ? [{ slot: { startsAt: "asc" } }, { id: "asc" }]
        : [{ createdAt: "desc" }, { id: "asc" }],
    select: {
      id: true,
      status: true,
      expiresAt: true,
      pricePaise: true,
      cancelLeadMinutes: true,
      slot: {
        select: {
          startsAt: true,
          resource: {
            select: {
              imageUrls: true,
              branch: {
                select: {
                  name: true,
                  timezone: true,
                  business: { select: { name: true } },
                },
              },
            },
          },
          service: {
            select: { name: true, category: { select: { name: true } } },
          },
        },
      },
    },
  });
  return Promise.all(
    bookings.map(
      async ({
        id,
        status,
        expiresAt,
        slot,
        pricePaise,
        cancelLeadMinutes,
      }) => {
        if (
          expiresAt &&
          +expiresAt <= Date.now() &&
          (status === "RESERVED" || status === "PAYMENT_PENDING")
        )
          status = (await getBooking(userId, id)).status;
        const held = status === "RESERVED" || status === "PAYMENT_PENDING";
        const { branch } = slot.resource;
        return {
          id,
          status,
          expiresAt: held ? expiresAt : null,
          venue: branch.business.name,
          branch: branch.name,
          timezone: branch.timezone,
          startsAt: slot.startsAt,
          service: slot.service.name,
          category: slot.service.category.name,
          photo: slot.resource.imageUrls[0] ?? null,
          pricePaise,
          canCancel:
            held ||
            (status === "CONFIRMED" &&
              eligibleConfirmedCancellation(
                slot.startsAt,
                now,
                cancelLeadMinutes,
              )),
        };
      },
    ),
  );
}
