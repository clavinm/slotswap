import { eligibleConfirmedCancellation, getBooking } from "@slotswap/domain";
import { database } from "@slotswap/database";
import type { BookingStatus } from "@prisma/client";
import { bookingsPerPage, type BookingHistory } from "@/lib/customer-sections";
import { ownerScope } from "./businesses";

export function ownerBusinesses(userId: string) {
  return database().business.findMany({
    where: ownerScope(userId),
    select: { id: true, name: true, status: true, _count: { select: { branches: true } } },
    orderBy: { name: "asc" },
  });
}

export type CustomerBooking = {
  id: string;
  status: BookingStatus;
  startsAt: Date;
  endsAt: Date;
  expiresAt: Date | null;
  venue: string;
  businessId: string;
  branchId: string;
  branch: string;
  timezone: string;
  service: string;
  category: string;
  photo: string | null;
  pricePaise: number;
  canCancel: boolean;
  review: {
    rating: number;
    body: string;
    aspects: import("@prisma/client").Prisma.JsonValue;
  } | null;
};

export async function customerBookings(
  userId: string,
  history: BookingHistory,
  page: number,
  mobilePageSize?: number,
): Promise<CustomerBooking[]> {
  const db = database();
  const now = new Date();
  const size = mobilePageSize ?? bookingsPerPage;
  const held = {
    status: { in: ["RESERVED", "PAYMENT_PENDING"] as BookingStatus[] },
  };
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
      ...(mobilePageSize && history === "completed"
        ? {
            status: undefined,
            OR: [
              { status: "COMPLETED" },
              { status: "CONFIRMED", slot: { endsAt: { lte: now } } },
            ],
          }
        : {}),
      ...(mobilePageSize && history === "cancelled"
        ? {
            status: undefined,
            OR: [
              {
                status: {
                  in: ["CANCELLED", "EXPIRED", "REFUND_PENDING", "REFUNDED"],
                },
              },
              { ...held, expiresAt: { lte: now } },
            ],
          }
        : {}),
    },
    skip: (page - 1) * size,
    take: size + 1,
    orderBy:
      history === "upcoming"
        ? [{ slot: { startsAt: "asc" } }, { id: "asc" }]
        : [{ createdAt: "desc" }, { id: "asc" }],
    select: {
      id: true,
      status: true,
      expiresAt: true,
      pricePaise: true,
      review: { select: { rating: true, body: true, aspects: true } },
      cancelLeadMinutes: true,
      slot: {
        select: {
          startsAt: true,
          endsAt: true,
          resource: {
            select: {
              imageUrls: true,
              branch: {
                select: {
                  id: true,
                  name: true,
                  timezone: true,
                  business: { select: { id: true, name: true } },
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
        review,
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
          review,
          expiresAt: held ? expiresAt : null,
          venue: branch.business.name,
          businessId: branch.business.id,
          branch: branch.name,
          branchId: branch.id,
          timezone: branch.timezone,
          startsAt: slot.startsAt,
          endsAt: slot.endsAt,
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
