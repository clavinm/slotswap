import { expireDeals, publish, quote } from "./recovery";
import { randomBytes, createHash, randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { type Booking, type BookingStatus, Prisma } from "@prisma/client";
import { redis } from "./redis";
import { assertTransition, BookingError, setting, unavailable } from "./state";
export { BookingError };
type Tx = Prisma.TransactionClient;
const holds: BookingStatus[] = ["RESERVED", "PAYMENT_PENDING"];
const options = { maxWait: 20000, timeout: 20000 };

export type Reservation = {
  slotId: string;
  dealId?: string;
  expectedPricePaise?: number;
};
function view(b: Booking) {
  return {
    id: b.id,
    slotId: b.slotId,
    dealId: b.dealId,
    status: b.status,
    pricePaise: b.pricePaise,
    commissionBps: b.commissionBps,
    commissionPaise: b.commissionPaise,
    expiresAt: b.expiresAt?.toISOString() ?? null,
  };
}
type Receipt = ReturnType<typeof view>;
function missing(): never {
  throw new BookingError(404, "NOT_FOUND", "Booking or slot not found.");
}
export async function lockSlot(tx: Tx, slotId: string) {
  // Same order as owner calendar writes. Shared business locks allow independent slot transactions.
  const [business] = await tx.$queryRaw<
    {
      id: string;
      status: string;
      archivedAt: Date | null;
      cancelLeadMinutes: number | null;
      refundBps: number;
    }[]
  >`
    SELECT b.id,b.status,b."archivedAt",b."cancelLeadMinutes",b."refundBps" FROM "Business" b
    JOIN "BusinessBranch" br ON br."businessId"=b.id JOIN "Slot" s ON s."branchId"=br.id
    WHERE s.id=${slotId}::uuid FOR SHARE OF b`;
  if (!business) missing();
  await tx.$queryRaw`SELECT id FROM "Slot" WHERE id=${slotId}::uuid FOR UPDATE`;
  const [{ now }] = await tx.$queryRaw<
    { now: Date }[]
  >`SELECT clock_timestamp() AS now`;
  return { business, now };
}
async function record(
  tx: Tx,
  booking: Booking,
  businessId: string,
  actorId: string | null,
  at: Date,
) {
  const kind = "booking." + booking.status.toLowerCase();
  await tx.bookingStatusHistory.create({
    data: { bookingId: booking.id, status: booking.status, at },
  });
  await tx.auditLog.create({
    data: { action: kind, target: booking.id, actorId, businessId, at },
  });
  await tx.outboxEvent.create({
    data: {
      kind,
      payload: {
        bookingId: booking.id,
        slotId: booking.slotId,
        businessId,
        customerId: booking.customerId,
        expiresAt: booking.expiresAt?.toISOString() ?? null,
      },
    },
  });
}
export async function transition(
  tx: Tx,
  b: Booking,
  to: BookingStatus,
  businessId: string,
  actorId: string | null,
  at: Date,
) {
  assertTransition(b.status, to);
  const updated = await tx.booking
    .update({
      where: { id: b.id, status: b.status },
      data: { status: to },
    })
    .catch((error: unknown) => {
      // The partial unique index is authoritative even for an inconsistent legacy slot flag.
      if (
        to === "RESERVED" &&
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === "P2002"
      )
        unavailable();
      throw error;
    });
  await record(tx, updated, businessId, actorId, at);
  return updated;
}
export async function release(
  tx: Tx,
  b: Booking,
  to: "EXPIRED" | "CANCELLED",
  businessId: string,
  actor: string | null,
  now: Date,
) {
  const updated = await transition(tx, b, to, businessId, actor, now);
  const previous = b.status === "CONFIRMED" ? "BOOKED" : "HELD";
  const changed = await tx.slot.updateMany({
    where: { id: b.slotId, status: previous, retiredAt: null },
    data: { status: "AVAILABLE" },
  });
  if (changed.count !== 1) throw new Error("Inconsistent booking inventory.");
  await expireDeals(tx, b.slotId);
  if (b.status === "PAYMENT_PENDING") {
    await tx.payment.updateMany({
      where: { bookingId: b.id, status: "PENDING" },
      data: { status: "FAILED" },
    });
  }
  return updated;
}
export async function expireLocked(
  tx: Tx,
  slotId: string,
  businessId: string,
  now: Date,
) {
  const due = await tx.booking.findFirst({
    where: { slotId, status: { in: holds }, expiresAt: { lte: now } },
  });
  return due ? release(tx, due, "EXPIRED", businessId, null, now) : null;
}
async function once(
  actorId: string,
  operation: string,
  key: string,
  input: object,
  change: (tx: Tx) => Promise<Booking>,
) {
  const requestHash = createHash("sha256")
    .update(JSON.stringify(input))
    .digest("hex");
  return database().$transaction(async (tx) => {
    const scope = [actorId, operation, key].join("/");
    await tx.$queryRaw`SELECT 1 FROM pg_advisory_xact_lock(hashtextextended(${scope},0))`;
    const previous = await tx.idempotencyRecord.findUnique({
      where: { actorId_operation_key: { actorId, operation, key } },
    });
    if (previous) {
      if (previous.requestHash !== requestHash)
        throw new BookingError(
          409,
          "KEY_REUSED",
          "This request identifier belongs to another change.",
        );
      return previous.result as Receipt;
    }
    const result = view(await change(tx));
    await tx.idempotencyRecord.create({
      data: { actorId, operation, key, requestHash, result },
    });
    return result;
  }, options);
}
export async function reserve(
  customerId: string,
  key: string,
  input: Reservation,
) {
  const { slotId, dealId, expectedPricePaise } = input;
  const lock = "slotswap:reserve:" + slotId;
  const token = randomUUID();
  let acquired = false;
  try {
    return await once(
      customerId,
      "booking.reserve",
      key,
      { slotId, dealId, expectedPricePaise },
      async (tx) => {
        try {
          acquired =
            (await redis().set(lock, token, "PX", 5000, "NX")) === "OK";
        } catch {
          throw new BookingError(
            503,
            "CACHE_UNAVAILABLE",
            "Reservations are temporarily unavailable. Retry shortly.",
          );
        }
        if (!acquired) unavailable();
        const { business, now } = await lockSlot(tx, slotId);
        if (business.status !== "APPROVED" || business.archivedAt)
          unavailable();
        await expireLocked(tx, slotId, business.id, now);
        const slot = await tx.slot.findUniqueOrThrow({
          where: { id: slotId },
          include: { resource: true, service: true },
        });
        if (
          slot.retiredAt ||
          slot.status !== "AVAILABLE" ||
          slot.startsAt <= now ||
          slot.service.archivedAt ||
          slot.resource.archivedAt
        )
          unavailable();
        let pricePaise = slot.resource.pricePaise ?? slot.service.pricePaise;
        let originalPaise = pricePaise;
        if (dealId) {
          const deal = await tx.deal.findFirst({
            where: {
              id: dealId,
              slotId,
              status: "ACTIVE",
              cutoffAt: { gt: now },
            },
          });
          if (!deal)
            throw new BookingError(
              409,
              "DEAL_UNAVAILABLE",
              "This offer is no longer available.",
            );
          originalPaise = deal.managed
            ? Math.min(originalPaise, deal.originalPaise)
            : deal.originalPaise;
          const offered = deal.managed
            ? await quote(
                tx,
                business.id,
                originalPaise,
                deal.fixedPricePaise,
                slot.startsAt,
                now,
              )
            : deal.pricePaise;
          if (offered === null) unavailable();
          pricePaise = offered;
        }
        if (
          expectedPricePaise !== undefined &&
          expectedPricePaise !== pricePaise
        )
          throw new BookingError(
            409,
            "PRICE_CHANGED",
            "The price has changed. Refresh before reserving.",
          );
        const commissionBps = await commissionRate(tx);
        const expiresAt = new Date(
          Math.min(
            +slot.startsAt,
            +now + 60000 * setting("BOOKING_HOLD_MINUTES", 5, 1, 60),
          ),
        );
        const booking = await tx.booking.create({
          data: {
            slotId,
            dealId,
            customerId,
            status: "PENDING",
            pricePaise,
            originalPaise,
            cancelLeadMinutes: business.cancelLeadMinutes,
            refundBps: business.refundBps,
            commissionBps,
            commissionPaise: Math.round((pricePaise * commissionBps) / 10000),
            createdAt: now,
            expiresAt,
          },
        });
        await record(tx, booking, business.id, customerId, now);
        const held = await transition(
          tx,
          booking,
          "RESERVED",
          business.id,
          customerId,
          now,
        );
        await tx.slot.update({
          where: { id: slotId },
          data: { status: "HELD" },
        });
        return held;
      },
    );
  } finally {
    // A failed release after commit does not invalidate the stored receipt. Its lease will expire.
    if (acquired)
      await redis()
        .eval(
          "if redis.call('GET',KEYS[1]) == ARGV[1] then return redis.call('DEL',KEYS[1]) else return 0 end",
          1,
          lock,
          token,
        )
        .catch(() => {});
  }
}
export function cancellationLeadMinutes() {
  return setting("BOOKING_CANCEL_LEAD_MINUTES", 0, 0, 525600);
}
export function eligibleConfirmedCancellation(
  startsAt: Date,
  now: Date,
  lead: number | null = null,
) {
  return +startsAt > +now + 60000 * (lead ?? cancellationLeadMinutes());
}
export async function commissionRate(tx: Tx) {
  const settings = await tx.platformSettings.findUnique({ where: { id: 1 } });
  return (
    settings?.commissionBps ?? setting("BOOKING_COMMISSION_BPS", 1000, 0, 10000)
  );
}
export function cancel(customerId: string, key: string, id: string) {
  return once(customerId, "booking.cancel", key, { id }, (tx) =>
    cancelBooking(tx, id, customerId),
  );
}
export async function cancelBooking(
  tx: Tx,
  id: string,
  actorId: string,
  businessId?: string,
) {
  const lookup = await tx.booking.findFirst({
    where: {
      id,
      ...(businessId
        ? {
            slot: {
              resource: {
                branch: {
                  businessId,
                  business: {
                    memberships: {
                      some: {
                        userId: actorId,
                        role: "OWNER",
                        user: { role: "OWNER" },
                      },
                    },
                  },
                },
              },
            },
          }
        : { customerId: actorId }),
    },
    select: { slotId: true },
  });
  if (!lookup) missing();
  const { business, now } = await lockSlot(tx, lookup.slotId);
  await expireLocked(tx, lookup.slotId, business.id, now);
  const b = await tx.booking.findUniqueOrThrow({
    where: { id },
    include: { slot: true },
  });
  if (
    b.status === "EXPIRED" ||
    b.status === "CANCELLED" ||
    b.status === "REFUND_PENDING" ||
    b.status === "REFUNDED"
  )
    return b;
  assertTransition(b.status, "CANCELLED");
  if (b.status === "PENDING")
    return transition(tx, b, "CANCELLED", business.id, actorId, now);
  if (
    b.status === "CONFIRMED" &&
    !eligibleConfirmedCancellation(b.slot.startsAt, now, b.cancelLeadMinutes)
  )
    throw new BookingError(
      409,
      "CANCELLATION_CLOSED",
      "The cancellation deadline has passed.",
    );
  const released = await release(tx, b, "CANCELLED", business.id, actorId, now);
  if (b.status === "CONFIRMED") {
    await publish(
      tx,
      business.id,
      {
        slotId: b.slotId,
        sourceBookingId: b.id,
        fixed: null,
        cutoffBefore: 0,
      },
      now,
    );
    const payment = await tx.payment.findFirst({
      where: { bookingId: id, status: "SUCCEEDED" },
    });
    if (payment) {
      const amountPaise = Math.round(
        (payment.amountPaise * b.refundBps) / 10000,
      );
      if (amountPaise > 0) {
        await tx.refund.create({
          data: {
            paymentId: payment.id,
            amountPaise,
            reference: randomBytes(10).toString("hex"),
            status: "PENDING",
          },
        });
        return transition(
          tx,
          released,
          "REFUND_PENDING",
          business.id,
          actorId,
          now,
        );
      }
    }
  }
  return released;
}
async function expireSlot(slotId: string) {
  return database().$transaction(async (tx) => {
    const { business, now } = await lockSlot(tx, slotId);
    return !!(await expireLocked(tx, slotId, business.id, now));
  }, options);
}
export async function getBooking(customerId: string, id: string) {
  const db = database();
  const booking = await db.booking.findFirst({ where: { id, customerId } });
  if (!booking) missing();
  if (
    holds.includes(booking.status) &&
    booking.expiresAt &&
    +booking.expiresAt <= Date.now()
  ) {
    await expireSlot(booking.slotId);
    return view(await db.booking.findUniqueOrThrow({ where: { id } }));
  }
  return view(booking);
}
// Each pass selects a bounded batch using the durable expiry index. The locked recheck makes
// concurrent sweepers and late callbacks harmless, including after the slot has a new holder.
export async function reconcileExpired(batchSize = 100) {
  const due = await database().$queryRaw<
    { slotId: string }[]
  >`SELECT "slotId" FROM "Booking"
    WHERE status IN ('RESERVED','PAYMENT_PENDING') AND "expiresAt" <= statement_timestamp()
    ORDER BY "expiresAt",id LIMIT ${batchSize}`;
  let expired = 0;
  for (const item of due) if (await expireSlot(item.slotId)) expired++;
  return { scanned: due.length, expired };
}
