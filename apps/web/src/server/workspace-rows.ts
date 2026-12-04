import { eligibleConfirmedCancellation, getBooking } from "@slotswap/domain";
import { database } from "@slotswap/database";
import type { viewer } from "./auth";
import { ownerScope } from "./businesses";

export async function workspaceRows(
  user: NonNullable<Awaited<ReturnType<typeof viewer>>>,
  personal = false,
  history:
    "recent" | "upcoming" | "completed" | "past" | "cancelled" = "recent",
  page = 1,
): Promise<
  {
    id: string;
    text: string;
    canCancel?: boolean;
    card?: {
      name: string;
      category: string;
      photo: string | null;
      status: string;
    };
  }[]
> {
  const db = database();
  if (!personal && user.role === "OWNER") {
    const businesses = await db.business.findMany({
      where: ownerScope(user.id),
      select: { id: true, name: true },
      orderBy: { name: "asc" },
    });
    return businesses.map(({ id, name }) => ({ id, text: name }));
  }
  const bookings = await db.booking.findMany({
    where: {
      customerId: user.id,
      ...(history === "completed" ? { status: "COMPLETED" as const } : {}),
      ...(history === "cancelled"
        ? { status: { in: ["CANCELLED", "REFUND_PENDING", "REFUNDED"] } }
        : {}),
      ...(history === "upcoming"
        ? {
            slot: { startsAt: { gt: new Date() } },
            OR: [
              { status: "CONFIRMED" },
              {
                status: { in: ["RESERVED", "PAYMENT_PENDING"] },
                expiresAt: { gt: new Date() },
              },
            ],
          }
        : {}),
      ...(history === "past"
        ? { slot: { startsAt: { lte: new Date() } } }
        : {}),
    },
    skip: (page - 1) * 20,
    take: 21,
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
              branch: { select: { business: { select: { name: true } } } },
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
          status = (await getBooking(user.id, id)).status;
        const held = status === "RESERVED" || status === "PAYMENT_PENDING";
        return {
          id,
          card: {
            name: slot.resource.branch.business.name,
            photo: slot.resource.imageUrls[0] ?? null,
            category: slot.service.category.name,
            status,
          },
          canCancel:
            held ||
            (status === "CONFIRMED" &&
              eligibleConfirmedCancellation(
                slot.startsAt,
                new Date(),
                cancelLeadMinutes,
              )),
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
      },
    ),
  );
}
