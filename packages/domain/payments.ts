import { settlementReversal } from "./promotions/cart";
import { createHash, createHmac, randomBytes } from "node:crypto";
import { database } from "@slotswap/database";
import {
  BookingError,
  expireLocked,
  lockSlot,
  release,
  transition,
} from "./bookings";
import {
  configuredProvider,
  checkoutProviders,
  RAZORPAY,
  gateway,
  JUSPAY,
  LOCAL,
  type Evidence,
  type Scenario,
} from "./gateway";
import { razorpay } from "./razorpay";

const ref = () => randomBytes(10).toString("hex");
const digest = (token: string) =>
  createHash("sha256").update(token).digest("hex");
export function ticketToken(id: string) {
  const secret = process.env.BETTER_AUTH_SECRET;
  if (!secret) throw new Error("Ticket signing unavailable");
  return createHmac("sha256", secret)
    .update("slotswap/check-in/v1/" + id)
    .digest("base64url");
}
// An authenticated receipt can reissue a ticket for older bookings or after key rotation.
export async function receiptTicket(booking: {
  id: string;
  customerId: string;
  slotId: string;
  status: string;
  checkIn: { redeemedAt: Date | null; tokenDigest: string } | null;
}) {
  if (booking.status !== "CONFIRMED" || booking.checkIn?.redeemedAt)
    return null;
  const token = ticketToken(booking.id),
    tokenDigest = digest(token);
  if (booking.checkIn?.tokenDigest === tokenDigest) return token;
  return database().$transaction(async (tx) => {
    await lockSlot(tx, booking.slotId);
    const current = await tx.booking.findFirst({
      where: {
        id: booking.id,
        customerId: booking.customerId,
        status: "CONFIRMED",
      },
      include: { checkIn: true },
    });
    if (!current || current.checkIn?.redeemedAt) return null;
    await tx.checkIn.upsert({
      where: { bookingId: booking.id },
      create: { bookingId: booking.id, tokenDigest },
      update: { tokenDigest },
    });
    return token;
  });
}
function missing(): never {
  throw new BookingError(404, "NOT_FOUND", "Booking or payment not found.");
}
function closed(): never {
  throw new BookingError(
    409,
    "CHECKOUT_CLOSED",
    "This reservation is no longer available for checkout.",
  );
}
function simulationRequired(): never {
  throw new BookingError(
    409,
    "SIMULATION_UNAVAILABLE",
    "SlotSwap test payment is unavailable for this booking.",
  );
}
const options = { maxWait: 20000, timeout: 20000 };
async function order(reference: string) {
  const p = await database().payment.findUnique({
    where: { reference },
    include: {
      booking: { select: { customerId: true, status: true, expiresAt: true } },
      refunds: true,
    },
  });
  if (!p) missing();
  return {
    ...p,
    customerId: p.booking.customerId,
    expiresAt: p.booking.expiresAt,
    closed: ["EXPIRED", "CANCELLED"].includes(p.booking.status),
  };
}
export async function beginCheckout(
  customerId: string,
  id: string,
  method: string,
  scenario: Scenario,
  simulationOnly = false,
) {
  const provider = configuredProvider(),
    db = database();
  if (simulationOnly && provider !== LOCAL) simulationRequired();
  const payment = await db.$transaction(async (tx) => {
    const owned = await tx.booking.findFirst({
      where: { customerId, id },
      select: { slotId: true },
    });
    if (!owned) missing();
    const { business, now } = await lockSlot(tx, owned.slotId);
    await expireLocked(tx, owned.slotId, business.id, now);
    const b = await tx.booking.findUniqueOrThrow({ where: { id } });
    if (b.status === "EXPIRED") return null;
    const existing = await tx.payment.findFirst({
      where: { bookingId: id, provider: { in: checkoutProviders } },
    });
    if (simulationOnly && existing && existing.provider !== LOCAL)
      simulationRequired();
    if (existing && existing.status !== "PENDING")
      return { ...existing, expiresAt: b.expiresAt };
    if (business.status !== "APPROVED" || business.archivedAt) return null;
    if (existing && b.status === "PAYMENT_PENDING")
      return { ...existing, expiresAt: b.expiresAt };
    if (b.status !== "RESERVED") return null;
    if (provider === RAZORPAY && b.pricePaise < 100) {
      throw new BookingError(
        409,
        "MINIMUM_PAYMENT",
        "Razorpay payments start at ₹1.",
      );
    }
    gateway(provider); // Validate merchant settings before moving the hold into checkout.
    await transition(tx, b, "PAYMENT_PENDING", business.id, customerId, now);
    const created = await tx.payment.create({
      data: {
        bookingId: id,
        reference: ref(),
        amountPaise: b.pricePaise,
        provider,
        status: "PENDING",
        method:
          provider === LOCAL
            ? method
            : provider === RAZORPAY
              ? "Razorpay"
              : "Juspay HyperCheckout",
        scenario: provider === LOCAL ? scenario : null,
        dueAt:
          provider !== LOCAL
            ? new Date(+now + 60000)
            : scenario === "delayed"
              ? new Date(+now + 10000)
              : scenario === "pending"
                ? null
                : now,
      },
    });
    return { ...created, expiresAt: b.expiresAt };
  }, options);
  if (!payment) closed();
  if (payment.status !== "PENDING")
    return { reference: payment.reference, checkoutUrl: null };
  const o = { ...payment, customerId };
  if (payment.provider === RAZORPAY) {
    const link =
      payment.checkoutUrl && payment.providerOrderId
        ? { url: payment.checkoutUrl, id: payment.providerOrderId }
        : await razorpay().createLink(o);
    const active = await db.payment.updateMany({
      where: {
        id: payment.id,
        status: "PENDING",
        booking: { status: "PAYMENT_PENDING", expiresAt: { gt: new Date() } },
      },
      data: { checkoutUrl: link.url, providerOrderId: link.id },
    });
    if (!active.count) {
      await db.payment.updateMany({
        where: { id: payment.id, status: { in: ["PENDING", "FAILED"] } },
        data: { providerOrderId: link.id, dueAt: new Date() },
      });
      closed();
    }
    return { reference: o.reference, checkoutUrl: link.url };
  }
  if (payment.provider !== LOCAL) {
    const checkoutUrl =
      payment.checkoutUrl ?? (await gateway(payment.provider).session(o));
    if (!payment.checkoutUrl)
      await db.payment.update({
        where: { id: payment.id },
        data: { checkoutUrl },
      });
    return { reference: o.reference, checkoutUrl };
  }
  if (payment.scenario !== "delayed") {
    const evidence = await gateway(LOCAL).status(o);
    await settle(LOCAL, evidence);
    if (payment.scenario === "duplicate") await settle(LOCAL, evidence);
  }
  return { reference: o.reference, checkoutUrl: null };
}
// All callbacks and worker retries serialize against expiry, cancellation and new reservations.
export async function settle(provider: string, event: Evidence) {
  const db = database();
  await db.$transaction(async (tx) => {
    const lookup = await tx.payment.findUnique({
      where: { reference: event.reference },
      include: { booking: { select: { slotId: true } } },
    });
    if (!lookup || lookup.provider !== provider) missing();
    const { business, now } = await lockSlot(tx, lookup.booking.slotId);
    const p = await tx.payment.findUniqueOrThrow({
      where: { id: lookup.id },
      include: { booking: true },
    });
    if (
      event.amountPaise !== p.amountPaise ||
      p.amountPaise !== p.booking.pricePaise
    )
      throw new BookingError(
        409,
        "AMOUNT_MISMATCH",
        "Payment amount differs from the reservation.",
      );
    await expireLocked(tx, p.booking.slotId, business.id, now);
    if (
      p.status === "REFUNDED" ||
      p.status === "PARTIALLY_REFUNDED" ||
      p.status === "SUCCEEDED" ||
      event.outcome === "pending"
    )
      return;
    let b = await tx.booking.findUniqueOrThrow({ where: { id: p.bookingId } });
    if (event.outcome === "failed") {
      if (b.status === "PAYMENT_PENDING")
        await release(tx, b, "CANCELLED", business.id, null, now);
      await tx.payment.update({
        where: { id: p.id },
        data: { status: "FAILED", dueAt: null },
      });
      return;
    }
    await tx.payment.update({
      where: { id: p.id },
      data: { status: "SUCCEEDED", dueAt: null },
    });
    if (
      b.status === "PAYMENT_PENDING" &&
      (business.status !== "APPROVED" || business.archivedAt)
    )
      b = await release(tx, b, "CANCELLED", business.id, null, now);
    if (b.status !== "PAYMENT_PENDING") {
      if (b.status === "CANCELLED")
        await transition(tx, b, "REFUND_PENDING", business.id, null, now);
      await tx.refund.create({
        data: {
          amountPaise: p.amountPaise,
          paymentId: p.id,
          reference: ref(),
          status: "PENDING",
        },
      });
      return;
    }
    const changed = await tx.slot.updateMany({
      where: { id: b.slotId, status: "HELD", retiredAt: null },
      data: { status: "BOOKED" },
    });
    if (changed.count !== 1)
      throw new Error("Inconsistent reservation inventory");
    if (b.dealId)
      await tx.deal.update({
        where: { id: b.dealId },
        data: { status: "SOLD" },
      });
    // Other offers for the same inventory cannot be purchased once the slot is booked.
    await tx.deal.updateMany({
      where: { slotId: b.slotId, status: "ACTIVE" },
      data: { status: "WITHDRAWN" },
    });
    await transition(tx, b, "CONFIRMED", business.id, null, now);
    await tx.commission.create({
      data: {
        bookingId: b.id,
        rateBps: b.commissionBps,
        amountPaise: b.commissionPaise,
      },
    });
    await tx.checkIn.create({
      data: { bookingId: b.id, tokenDigest: digest(ticketToken(b.id)) },
    });
  }, options);
}
export async function reconcileRefund(reference: string) {
  const db = database();
  const o = await order(reference);
  if (
    o.status !== "SUCCEEDED" ||
    (o.booking.status !== "REFUND_PENDING" &&
      !o.refunds.some((r) => r.status === "PENDING"))
  )
    return;
  const intent = await db.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "Payment" WHERE id=${o.id}::uuid FOR UPDATE`;
    const existing = await tx.refund.findFirst({ where: { paymentId: o.id } });
    return (
      existing ??
      tx.refund.create({
        data: {
          paymentId: o.id,
          reference: ref(),
          amountPaise: o.amountPaise,
          status: "PENDING",
        },
      })
    );
  });
  if (intent.status !== "PENDING") return;
  const result = await gateway(o.provider).refund(
    o,
    intent.reference,
    intent.amountPaise,
  );
  if (result === "PENDING") return;
  await db.$transaction(async (tx) => {
    const b = await tx.booking.findUniqueOrThrow({
      where: { id: o.bookingId },
    });
    const { business, now } = await lockSlot(tx, b.slotId);
    const changed = await tx.refund.updateMany({
      where: { id: intent.id, status: "PENDING" },
      data: { status: result },
    });
    if (!changed.count) return;
    if (result === "FAILED") {
      await tx.payment.update({ where: { id: o.id }, data: { dueAt: null } });
      await tx.auditLog.create({
        data: {
          action: "payment.refund_failed",
          target: o.id,
          businessId: business.id,
          at: now,
        },
      });
      return;
    }
    await tx.payment.update({
      where: { id: o.id },
      data: {
        status:
          intent.amountPaise === o.amountPaise
            ? "REFUNDED"
            : "PARTIALLY_REFUNDED",
        dueAt: null,
      },
    });
    await settlementReversal(tx, b.id, intent.id, intent.amountPaise);
    const current = await tx.booking.findUniqueOrThrow({ where: { id: b.id } });
    if (current.status === "REFUND_PENDING")
      await transition(tx, current, "REFUNDED", business.id, null, now);
    await tx.outboxEvent.create({
      data: {
        kind: "payment.refunded",
        payload: {
          bookingId: b.id,
          customerId: b.customerId,
          refundId: intent.id,
        },
      },
    });
    await tx.auditLog.create({
      data: {
        action: "payment.refunded",
        target: o.id,
        businessId: business.id,
        at: now,
      },
    });
  }, options);
}
async function verifyGateway(reference: string, provider: string) {
  const o = await order(reference);
  if (o.provider !== provider) missing();
  if (
    o.status === "PENDING" ||
    (o.status === "FAILED" && o.dueAt) ||
    provider === JUSPAY
  )
    await settle(provider, await gateway(provider).status(o));
  await reconcileRefund(reference);
  return o.bookingId;
}
export const verifyJuspay = (reference: string) =>
  verifyGateway(reference, JUSPAY);
export const verifyRazorpay = (reference: string) =>
  verifyGateway(reference, RAZORPAY);

export async function refreshCheckout(
  customerId: string,
  bookingId: string,
  finishPending = false,
  simulationOnly = false,
) {
  const db = database();
  const p = await db.payment.findFirst({
    where: {
      bookingId,
      booking: { customerId },
      provider: { in: checkoutProviders },
    },
  });
  if (!p) missing();
  if (p.provider !== LOCAL) {
    if (simulationOnly) simulationRequired();
    if (finishPending) closed();
    await verifyGateway(p.reference, p.provider);
  } else {
    if (
      (p.scenario === "delayed" && p.dueAt && +p.dueAt <= Date.now()) ||
      (finishPending && p.scenario === "pending")
    ) {
      await settle(LOCAL, {
        reference: p.reference,
        amountPaise: p.amountPaise,
        outcome: "paid",
      });
    }
    await reconcileRefund(p.reference);
  }
}
// Durable delayed callbacks, missed sandbox returns and outstanding refunds survive restarts.
export async function reconcilePayments() {
  const db = database(),
    now = new Date();
  const due = await db.payment.findMany({
    where: {
      provider: { in: checkoutProviders },
      OR: [
        { dueAt: { lte: now } },
        {
          status: "SUCCEEDED",
          dueAt: null,
          OR: [
            { booking: { status: "REFUND_PENDING" }, refunds: { none: {} } },
            { refunds: { some: { status: "PENDING" } } },
          ],
        },
      ],
    },
    orderBy: [{ dueAt: "asc" }, { createdAt: "asc" }],
    include: { booking: { select: { customerId: true } } },
    take: 100,
  });
  for (const p of due) {
    // Defer retries independently so one slow merchant order cannot monopolize the queue.
    const claimed = await db.payment.updateMany({
      where: { id: p.id, dueAt: p.dueAt, status: p.status },
      data: { dueAt: new Date(+now + 60000) },
    });
    if (!claimed.count) continue;
    try {
      if (p.status === "SUCCEEDED") await reconcileRefund(p.reference);
      else if (p.provider !== LOCAL)
        await verifyGateway(p.reference, p.provider);
      else
        await settle(
          LOCAL,
          await gateway(LOCAL).status({
            ...p,
            customerId: p.booking.customerId,
          }),
        );
    } catch {
      console.error("Test payment reconciliation deferred.");
    }
  }
}
export async function redeem(
  userId: string,
  businessId: string,
  token: string,
) {
  const db = database();
  await db.$transaction(async (tx) => {
    const check = await tx.checkIn.findFirst({
      where: {
        tokenDigest: digest(token),
        booking: {
          slot: {
            service: {
              branch: {
                businessId,
                business: {
                  memberships: {
                    some: { userId, role: "OWNER", user: { role: "OWNER" } },
                  },
                },
              },
            },
          },
        },
      },
      include: { booking: true },
    });
    if (!check) missing();
    const { business, now } = await lockSlot(tx, check.booking.slotId);
    const b = await tx.booking.findUniqueOrThrow({
      where: { id: check.bookingId },
      include: { slot: true },
    });
    if (
      business.status !== "APPROVED" ||
      business.archivedAt ||
      b.status !== "CONFIRMED" ||
      +now < +b.slot.startsAt - 1800000 ||
      now >= b.slot.endsAt
    )
      throw new BookingError(
        409,
        "INELIGIBLE",
        "Ticket is used or outside the check-in window.",
      );
    await tx.checkIn.update({
      where: { id: check.id, redeemedAt: null },
      data: { redeemedAt: now },
    });
    await transition(tx, b, "COMPLETED", business.id, userId, now);
  }, options);
}
