import { database } from "@slotswap/database";
import { isDeepStrictEqual } from "node:util";
import { type BookingCart, type BookingStatus } from "@prisma/client";
import { BookingError, setting } from "../state";
import { evaluate, ledgerLock, normalize, rejectCoupon } from "./eligibility";
import { slotPrice, type Bill, type Selection, type Tx } from "./pricing";
export async function clock(tx: Tx) {
  const [row] = await tx.$queryRaw<
    { now: Date }[]
  >`SELECT clock_timestamp() AS now`;
  return row.now;
}
export async function rate(tx: Tx) {
  return (
    (await tx.platformSettings.findUnique({ where: { id: 1 } }))
      ?.commissionBps ?? setting("BOOKING_COMMISSION_BPS", 1000, 0, 10000)
  );
}
type Edit =
  | { action: "select"; slotId: string; dealId?: string; version?: number }
  | { action: "apply"; code: string; cartId?: string; version: number }
  | { action: "remove" | "discard"; cartId?: string; version: number }
  | { action: "read" | "quote" };
function changed(): never {
  throw new BookingError(
    409,
    "CART_CHANGED",
    "Your selection changed. Refresh your booking.",
  );
}
export async function editCart(user: string, edit: Edit) {
  return database().$transaction(
    async (tx) => {
      await tx.$queryRaw`SELECT 1 FROM pg_advisory_xact_lock(hashtextextended(${"cart/" + user},1))`;
      let cart = await tx.bookingCart.findFirst({
        where: { customerId: user, status: "OPEN" },
      });
      if (
        "cartId" in edit &&
        edit.cartId !== undefined &&
        cart?.id !== edit.cartId
      )
        changed();
      if (
        "version" in edit &&
        edit.version !== undefined &&
        cart?.version !== edit.version
      )
        changed();
      if (edit.action === "select") {
        if (!(await tx.slot.count({ where: { id: edit.slotId } })))
          throw new BookingError(404, "NOT_FOUND", "Slot not found.");
        if (
          edit.dealId &&
          !(await tx.deal.count({
            where: { id: edit.dealId, slotId: edit.slotId },
          }))
        )
          throw new BookingError(
            409,
            "DEAL_UNAVAILABLE",
            "This offer is no longer available.",
          );
        if (cart) {
          const updated = await tx.bookingCart.updateMany({
            where: { id: cart.id, status: "OPEN", version: cart.version },
            data: {
              slotId: edit.slotId,
              dealId: edit.dealId ?? null,
              version: { increment: 1 },
            },
          });
          if (!updated.count) changed();
          cart = await tx.bookingCart.findUniqueOrThrow({
            where: { id: cart.id },
          });
        } else {
          cart = await tx.bookingCart.create({
            data: {
              customerId: user,
              slotId: edit.slotId,
              dealId: edit.dealId,
            },
          });
        }
      }
      if (!cart) {
        if (edit.action === "read") return null;
        throw new BookingError(
          404,
          "CART_MISSING",
          "Choose an appointment first.",
        );
      }
      await tx.$queryRaw`SELECT id FROM "BookingCart" WHERE id=${cart.id}::uuid FOR UPDATE`;
      cart = await tx.bookingCart.findUniqueOrThrow({ where: { id: cart.id } });
      if (cart.status !== "OPEN") changed();
      if (edit.action === "discard") {
        await tx.bookingCart.update({
          where: { id: cart.id },
          data: { status: "DISCARDED", version: { increment: 1 } },
        });
        return null;
      }
      const now = await clock(tx);
      const selection = await slotPrice(tx, cart.slotId, cart.dealId, now);
      let couponId = cart.couponId,
        notice: string | null = null;
      if (edit.action === "apply") {
        const code = await tx.couponCode.findUnique({
          where: { code: normalize(edit.code) },
        });
        if (!code) rejectCoupon("COUPON_NOT_FOUND");
        couponId = code.id;
      }
      if (edit.action === "remove") couponId = null;
      const commission = await rate(tx);
      let result = await evaluate(
        tx,
        selection,
        user,
        now,
        couponId,
        commission,
      );
      if (result.reason) {
        if (edit.action === "apply") rejectCoupon(result.reason);
        notice = "Your previous coupon no longer applies to this appointment.";
        couponId = null;
        result = await evaluate(tx, selection, user, now, null, commission);
      }
      if (couponId !== cart.couponId)
        cart = await tx.bookingCart.update({
          where: { id: cart.id },
          data: { couponId, version: { increment: 1 } },
        });
      if (edit.action === "apply")
        await tx.promotionEvent.create({
          data: {
            actorId: user,
            promotionId: result.bill.adjustments.find(
              (a) => a.couponId === couponId,
            )!.promotionId,
            action: "coupon.applied",
            details: { cartId: cart.id },
          },
        });
      const last = await tx.checkoutQuote.findFirst({
        where: {
          cartId: cart.id,
          version: cart.version,
          expiresAt: { gt: now },
          bookingId: null,
        },
        orderBy: { createdAt: "desc" },
      });
      const q =
        last && isDeepStrictEqual(last.bill, result.bill)
          ? last
          : await tx.checkoutQuote.create({
              data: {
                cartId: cart.id,
                version: cart.version,
                bill: result.bill,
                expiresAt: new Date(
                  Math.min(+now + 120000, +selection.slot.startsAt),
                ),
              },
            });
      return {
        id: cart.id,
        version: cart.version,
        slotId: cart.slotId,
        dealId: cart.dealId,
        businessId: selection.slot.branch.businessId,
        branchId: selection.slot.branchId,
        resourceId: selection.slot.resourceId,
        serviceId: selection.slot.serviceId,
        endsAt: selection.slot.endsAt,
        venue: selection.slot.branch.business.name,
        resource: selection.slot.resource.name,
        timezone: selection.slot.branch.timezone,
        startsAt: selection.slot.startsAt,
        quoteId: q.id,
        expiresAt: q.expiresAt,
        bill: result.bill,
        offers: result.offers,
        best: result.best,
        notice,
      };
    },
    { timeout: 20000, maxWait: 20000 },
  );
}
export async function finalQuote(
  tx: Tx,
  user: string,
  id: string,
  selection: Selection,
  commission: number,
) {
  await ledgerLock(tx);
  const q = await tx.checkoutQuote.findFirst({
    where: { id, cart: { customerId: user } },
    include: { cart: true },
  });
  if (!q) throw new BookingError(404, "NOT_FOUND", "Quote not found.");
  await tx.$queryRaw`SELECT id FROM "BookingCart" WHERE id=${q.cartId}::uuid FOR UPDATE`;
  const cart = await tx.bookingCart.findUniqueOrThrow({
    where: { id: q.cartId },
  });
  if (
    cart.slotId !== selection.slot.id ||
    cart.dealId !== selection.dealId ||
    cart.version !== q.version ||
    cart.status !== "OPEN"
  )
    changed();
  const now = await clock(tx);
  if (q.expiresAt <= now)
    throw new BookingError(
      409,
      "QUOTE_EXPIRED",
      "Your quote expired. Review the current total.",
    );
  const result = await evaluate(
    tx,
    selection,
    user,
    now,
    cart.couponId,
    commission,
    true,
  );
  if (result.reason) rejectCoupon(result.reason);
  if (!isDeepStrictEqual(q.bill, result.bill))
    throw new BookingError(
      409,
      "PRICE_CHANGED",
      "Your price or offer changed. Review the updated bill.",
    );
  return { cart, bill: result.bill };
}
export async function attachQuote(
  tx: Tx,
  cart: BookingCart,
  quoteId: string,
  bill: Bill,
  bookingId: string,
  expiresAt: Date,
) {
  await tx.checkoutQuote.update({
    where: { id: quoteId },
    data: { bookingId, expiresAt },
  });
  await tx.bookingCart.update({
    where: { id: cart.id },
    data: { status: "RESERVED" },
  });
  for (const a of bill.adjustments) {
    const {
      promotionId,
      couponId,
      groupSnapshot,
      amount,
      merchant,
      platform,
      firstOnly,
      restoration,
      cutoffMinutes,
    } = a;
    await tx.couponRedemption.create({
      data: {
        promotionId,
        couponId,
        groupSnapshot,
        amount,
        merchant,
        platform,
        firstOnly,
        restoration,
        cutoffMinutes,
        bookingId,
        customerId: cart.customerId,
      },
    });
    await tx.promotionEvent.create({
      data: {
        promotionId,
        actorId: cart.customerId,
        action: "redemption.reserved",
        details: { bookingId, amount },
      },
    });
  }
}
export async function settleTransition(
  tx: Tx,
  booking: {
    id: string;
    status: BookingStatus;
    customerId: string;
    slotId: string;
  },
  to: BookingStatus,
  actor: string | null,
  now: Date,
) {
  if (!["CONFIRMED", "CANCELLED", "EXPIRED"].includes(to)) return;
  await ledgerLock(tx);
  const q = await tx.checkoutQuote.findUnique({
    where: { bookingId: booking.id },
  });
  if (!q) return;
  const bill = q.bill as unknown as Bill;
  if (to === "CONFIRMED")
    await tx.bookingSettlement.create({
      data: {
        bookingId: booking.id,
        bill,
        merchantPaise: bill.merchantSettlement,
        platformPaise: bill.platformContribution,
      },
    });
  const slot = await tx.slot.findUniqueOrThrow({
    where: { id: booking.slotId },
    select: { startsAt: true },
  });
  for (const a of bill.adjustments) {
    let status: "REDEEMED" | "EXPIRED" | "RELEASED" | "REVERSED";
    if (to === "CONFIRMED") status = "REDEEMED";
    else if (booking.status !== "CONFIRMED")
      status = to === "EXPIRED" ? "EXPIRED" : "RELEASED";
    else {
      const allowed =
        (a.restoration === "RESTORE_ON_MERCHANT_CANCELLATION" &&
          actor !== null &&
          actor !== booking.customerId) ||
        (a.restoration === "RESTORE_ON_ELIGIBLE_CUSTOMER_CANCELLATION" &&
          actor === booking.customerId) ||
        (a.restoration === "RESTORE_BEFORE_APPOINTMENT_CUTOFF" &&
          +slot.startsAt - +now > a.cutoffMinutes * 60000);
      if (!allowed) continue;
      status = "REVERSED";
    }
    await tx.couponRedemption.update({
      where: {
        bookingId_promotionId: {
          bookingId: booking.id,
          promotionId: a.promotionId,
        },
      },
      data: { status },
    });
    await tx.promotionEvent.create({
      data: {
        promotionId: a.promotionId,
        actorId: actor,
        action: "redemption." + status.toLowerCase(),
        details: { bookingId: booking.id, amount: a.amount },
      },
    });
  }
}

export async function reservationInput(user: string, id: string) {
  const quote = await database().checkoutQuote.findFirst({
    where: { id, cart: { customerId: user } },
    select: { bill: true },
  });
  if (!quote) throw new BookingError(404, "NOT_FOUND", "Quote not found.");
  const bill = quote.bill as unknown as Bill;
  return {
    slotId: bill.slotId,
    dealId: bill.dealId ?? undefined,
    quoteId: id,
    expectedPricePaise: bill.total,
  };
}

export async function settlementReversal(
  tx: Tx,
  bookingId: string,
  refundId: string,
  amount: number,
) {
  const settlement = await tx.bookingSettlement.findUnique({
    where: { bookingId },
  });
  if (!settlement) return;
  const bill = settlement.bill as unknown as Bill;
  if (!bill.total || amount > bill.total)
    throw new Error("Refund exceeds settled customer payment.");
  // The current payment domain permits one refund per order. Allocate residual paise to platform contribution.
  const prorate = (value: number) =>
    Number(
      (2n * BigInt(value) * BigInt(amount) + BigInt(bill.total)) /
        (2n * BigInt(bill.total)),
    );
  const merchant = prorate(bill.merchantSettlement),
    tax = prorate(bill.tax);
  await tx.settlementReversal.create({
    data: {
      refundId,
      bookingId,
      paidRefundPaise: amount,
      merchantReversalPaise: merchant,
      taxReversalPaise: tax,
      commissionReversalPaise: prorate(bill.commission),
      platformReversalPaise: amount - merchant - tax,
    },
  });
}

export function customerCart(cart: Awaited<ReturnType<typeof editCart>>) {
  if (!cart) return null;
  const { bill, ...rest } = cart;
  return {
    ...rest,
    bill: {
      currency: bill.currency,
      original: bill.original,
      sale: bill.sale,
      dealSaving: bill.dealSaving,
      service: bill.service,
      fee: bill.fee,
      tax: bill.tax,
      total: bill.total,
      adjustments: bill.adjustments.map(({ code, title, amount }) => ({
        code,
        title,
        amount,
      })),
    },
  };
}
export type CustomerCart = NonNullable<ReturnType<typeof customerCart>>;
