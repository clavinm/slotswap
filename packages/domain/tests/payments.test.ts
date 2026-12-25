import { randomUUID } from "node:crypto";
import { afterAll, beforeAll, expect, test, vi } from "vitest";
import { database } from "@slotswap/database";
import { reserve, cancel, getBooking, reconcileExpired } from "../bookings";
import {
  beginCheckout,
  reconcilePayments,
  reconcileRefund,
  redeem,
  refreshCheckout,
  settle,
  ticketToken,
} from "../payments";
import { LOCAL, JUSPAY, RAZORPAY } from "../gateway";
import { redis } from "../redis";
import { inventory } from "./fixture";
import { requireTestServices } from "../../database/tests/local-target";
requireTestServices();
const db = database();
let f: Awaited<ReturnType<typeof inventory>>, customer: string, owner: string;
async function account(role: "OWNER" | "CUSTOMER") {
  return db.user.create({
    data: {
      name: "Ticket fixture",
      email: randomUUID() + "@example.test",
      role,
    },
  });
}
beforeAll(async () => {
  process.env.PAYMENT_GATEWAY = LOCAL;
  f = await inventory();
  customer = (await account("CUSTOMER")).id;
  owner = (await account("OWNER")).id;
  await db.businessMembership.create({
    data: { businessId: f.business.id, userId: owner },
  });
});
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});
const hold = async () =>
  reserve(customer, randomUUID(), { slotId: (await f.slot()).id });
const start = (
  id: string,
  scenario: "success" | "failure" | "pending" | "duplicate" | "delayed",
) => beginCheckout(customer, id, "Test UPI", scenario);
test("simulation-only checkout rejects hosted configurations and existing hosted orders", async () => {
  const booking = await hold();
  vi.stubEnv("PAYMENT_GATEWAY", JUSPAY);
  try {
    await expect(
      beginCheckout(customer, booking.id, "Test UPI", "success", true),
    ).rejects.toMatchObject({ code: "SIMULATION_UNAVAILABLE" });
    expect((await getBooking(customer, booking.id)).status).toBe("RESERVED");
    expect(await db.payment.count({ where: { bookingId: booking.id } })).toBe(
      0,
    );
  } finally {
    vi.unstubAllEnvs();
  }
  await db.payment.create({
    data: {
      bookingId: booking.id,
      amountPaise: booking.pricePaise,
      provider: JUSPAY,
      reference: randomUUID().replaceAll("-", "").slice(0, 20),
      status: "PENDING",
    },
  });
  await expect(
    beginCheckout(customer, booking.id, "Test UPI", "success", true),
  ).rejects.toMatchObject({ code: "SIMULATION_UNAVAILABLE" });
  await expect(
    refreshCheckout(customer, booking.id, false, true),
  ).rejects.toMatchObject({ code: "SIMULATION_UNAVAILABLE" });
});
test("duplicate callbacks preserve offer snapshot, one commission and one single-use, tenant-scoped QR", async () => {
  const slot = await f.slot();
  const deal = await db.deal.create({
    data: {
      slotId: slot.id,
      pricePaise: 9999,
      originalPaise: 19995,
      status: "ACTIVE",
      cutoffAt: slot.startsAt,
    },
  });
  const b = await reserve(customer, randomUUID(), {
    slotId: slot.id,
    dealId: deal.id,
  });
  await db.deal.update({
    where: { id: deal.id },
    data: { pricePaise: 12345, originalPaise: 55555 },
  });
  await expect(
    beginCheckout(owner, b.id, "Test UPI", "success"),
  ).rejects.toMatchObject({ status: 404 });
  const p = await start(b.id, "duplicate"),
    event = {
      reference: p.reference,
      amountPaise: 9999,
      outcome: "paid" as const,
    };
  await Promise.all([settle(LOCAL, event), settle(LOCAL, event)]);
  const row = await db.booking.findUniqueOrThrow({
    where: { id: b.id },
    include: {
      commission: true,
      checkIn: true,
      slot: true,
      deal: true,
      payments: true,
    },
  });
  expect(row).toMatchObject({
    originalPaise: 19995,
    pricePaise: 9999,
    status: "CONFIRMED",
    commission: { amountPaise: 1000 },
    slot: { status: "BOOKED" },
    deal: { status: "SOLD" },
  });
  expect(row.payments).toHaveLength(1);
  expect((await start(b.id, "success")).reference).toBe(p.reference);
  expect(row.checkIn?.tokenDigest).not.toBe(ticketToken(b.id));
  expect(
    await db.bookingStatusHistory.count({
      where: { bookingId: b.id, status: "CONFIRMED" },
    }),
  ).toBe(1);
  await expect(
    redeem(owner, f.business.id, ticketToken(b.id)),
  ).rejects.toMatchObject({ status: 409 });
  const other = await inventory();
  const otherOwner = await account("OWNER");
  await db.businessMembership.create({
    data: { businessId: other.business.id, userId: otherOwner.id },
  });
  await expect(
    redeem(otherOwner.id, other.business.id, ticketToken(b.id)),
  ).rejects.toMatchObject({ status: 404 });
  await expect(
    redeem(otherOwner.id, f.business.id, ticketToken(b.id)),
  ).rejects.toMatchObject({ status: 404 });
  await db.slot.update({
    where: { id: slot.id },
    data: {
      startsAt: new Date(Date.now() + 300000),
      endsAt: new Date(Date.now() + 1800000),
    },
  });
  const redemption = await Promise.allSettled([
    redeem(owner, f.business.id, ticketToken(b.id)),
    redeem(owner, f.business.id, ticketToken(b.id)),
  ]);
  expect(redemption.map((r) => r.status).sort()).toEqual([
    "fulfilled",
    "rejected",
  ]);
  expect((await getBooking(customer, b.id)).status).toBe("COMPLETED");
  expect(
    (await db.checkIn.findUniqueOrThrow({ where: { bookingId: b.id } }))
      .redeemedAt,
  ).toBeInstanceOf(Date);
});
test("simultaneous checkout retries share one order, reject amount and provider mismatch, simulate pending and refund exactly once", async () => {
  const b = await hold();
  const [p, q] = await Promise.all([
    start(b.id, "pending"),
    start(b.id, "pending"),
  ]);
  expect(p.reference).toBe(q.reference);
  await expect(
    settle(LOCAL, { reference: p.reference, amountPaise: 1, outcome: "paid" }),
  ).rejects.toMatchObject({ code: "AMOUNT_MISMATCH" });
  await expect(
    settle(JUSPAY, {
      reference: p.reference,
      amountPaise: b.pricePaise,
      outcome: "paid",
    }),
  ).rejects.toMatchObject({ status: 404 });
  expect((await getBooking(customer, b.id)).status).toBe("PAYMENT_PENDING");
  await refreshCheckout(customer, b.id, true);
  await cancel(customer, randomUUID(), b.id);
  await Promise.all([
    reconcileRefund(p.reference),
    reconcileRefund(p.reference),
  ]);
  const payment = await db.payment.findUniqueOrThrow({
    where: { reference: p.reference },
    include: { refunds: true },
  });
  expect(payment.status).toBe("REFUNDED");
  expect(payment.refunds).toHaveLength(1);
  expect(payment.refunds[0]).toMatchObject({
    status: "SUCCEEDED",
    amountPaise: b.pricePaise,
  });
  expect((await getBooking(customer, b.id)).status).toBe("REFUNDED");
});
test("a failed payment releases inventory, a delayed callback survives a worker restart", async () => {
  const a = await hold();
  await start(a.id, "failure");
  expect((await getBooking(customer, a.id)).status).toBe("CANCELLED");
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: a.slotId } })).status,
  ).toBe("AVAILABLE");
  const b = await hold(),
    p = await start(b.id, "delayed");
  await refreshCheckout(customer, b.id);
  expect((await getBooking(customer, b.id)).status).toBe("PAYMENT_PENDING");
  await db.payment.update({
    where: { reference: p.reference },
    data: { dueAt: new Date(Date.now() - 100) },
  });
  await reconcilePayments();
  expect((await getBooking(customer, b.id)).status).toBe("CONFIRMED");
});
test("expiry wins a concurrent late callback, refunds once and preserves a subsequent reservation", async () => {
  const b = await hold(),
    p = await start(b.id, "pending");
  await db.booking.update({
    where: { id: b.id },
    data: { expiresAt: new Date(Date.now() - 100) },
  });
  const event = {
    reference: p.reference,
    amountPaise: b.pricePaise,
    outcome: "paid" as const,
  };
  await Promise.all([reconcileExpired(), settle(LOCAL, event)]);
  expect((await getBooking(customer, b.id)).status).toBe("EXPIRED");
  await expect(start(b.id, "success")).rejects.toMatchObject({
    code: "CHECKOUT_CLOSED",
  });
  const next = await reserve(customer, randomUUID(), { slotId: b.slotId });
  await Promise.all([settle(LOCAL, event), reconcileRefund(p.reference)]);
  expect((await getBooking(customer, next.id)).status).toBe("RESERVED");
  expect(await db.commission.count({ where: { bookingId: b.id } })).toBe(0);
  expect(
    await db.refund.count({
      where: { payment: { reference: p.reference }, status: "SUCCEEDED" },
    }),
  ).toBe(1);
});

test("Juspay return and authenticated webhook re-query the merchant order before settling, including on replay", async () => {
  const { webhook, returned } =
    await import("../../../apps/web/src/server/payment/http");
  for (const [k, v] of Object.entries({
    PAYMENT_GATEWAY: JUSPAY,
    JUSPAY_API_KEY: "fixture",
    JUSPAY_MERCHANT_ID: "merchant",
    JUSPAY_CLIENT_ID: "client",
    JUSPAY_PUBLIC_ORIGIN: "https://checkout.example.test",
    JUSPAY_WEBHOOK_USERNAME: "merchant",
    JUSPAY_WEBHOOK_PASSWORD: "fixture",
  }))
    vi.stubEnv(k, v);
  let ref = "",
    status = "NEW",
    amount = "199.95";
  const transport = vi.fn<typeof fetch>(async (url, init) => {
    if (String(url) === "https://sandbox.juspay.in/session") {
      ref = JSON.parse(String(init?.body)).order_id;
      return Response.json({
        order_id: ref,
        payment_links: { web: "https://sandbox.juspay.in/checkout/fixture" },
      });
    }
    if (String(url) !== "https://sandbox.juspay.in/orders/" + ref)
      throw new Error("Unexpected sandbox request");
    return Response.json({
      order_id: ref,
      merchant_id: "merchant",
      currency: "INR",
      amount,
      status,
    });
  });
  vi.stubGlobal("fetch", transport);
  try {
    const b = await hold();
    const { checkoutUrl } = await beginCheckout(
      customer,
      b.id,
      "Hosted checkout",
      "success",
    );
    expect(checkoutUrl).toBe("https://sandbox.juspay.in/checkout/fixture");
    expect(
      (await beginCheckout(customer, b.id, "Hosted checkout", "duplicate"))
        .reference,
    ).toBe(ref);
    expect(transport).toHaveBeenCalledTimes(1);
    await expect(refreshCheckout(customer, b.id, true)).rejects.toMatchObject({
      status: 409,
    });
    const callback = () =>
      new Request(
        "https://checkout.example.test/api/payments/juspay/return?order_id=" +
          ref +
          "&status=CHARGED",
      );
    expect((await returned(callback())).status).toBe(303);
    expect((await getBooking(customer, b.id)).status).toBe("PAYMENT_PENDING");
    const notify = () =>
      webhook(
        new Request("https://checkout.example.test/api/payments/webhook", {
          method: "POST",
          headers: {
            authorization:
              "Basic " + Buffer.from("merchant:fixture").toString("base64"),
          },
          body: JSON.stringify({
            content: { order: { order_id: ref, status: "CHARGED" } },
          }),
        }),
      );
    status = "CHARGED";
    amount = "0.01";
    expect((await notify()).status).toBe(502);
    expect((await getBooking(customer, b.id)).status).toBe("PAYMENT_PENDING");
    amount = "199.95";
    const [hook, back] = await Promise.all([notify(), returned(callback())]);
    expect(hook.status).toBe(200);
    expect(back.headers.get("location")).toBe("/checkout/" + b.id);
    expect((await getBooking(customer, b.id)).status).toBe("CONFIRMED");
    expect(await db.commission.count({ where: { bookingId: b.id } })).toBe(1);
  } finally {
    vi.unstubAllGlobals();
    vi.unstubAllEnvs();
  }
});

test("a confirmed payment wins before expiry and retries leave its slot booked", async () => {
  const b = await hold(),
    p = await start(b.id, "pending");
  const unusedOffer = await db.deal.create({
    data: {
      slotId: b.slotId,
      originalPaise: b.pricePaise,
      pricePaise: b.pricePaise - 100,
      cutoffAt: new Date(Date.now() + 3600000),
      status: "ACTIVE",
    },
  });
  await Promise.all([
    settle(LOCAL, {
      reference: p.reference,
      amountPaise: b.pricePaise,
      outcome: "paid",
    }),
    reconcileExpired(),
  ]);
  await db.booking.update({
    where: { id: b.id },
    data: { expiresAt: new Date(Date.now() - 1) },
  });
  await reconcileExpired();
  expect((await getBooking(customer, b.id)).status).toBe("CONFIRMED");
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: b.slotId } })).status,
  ).toBe("BOOKED");
  expect(
    (await db.deal.findUniqueOrThrow({ where: { id: unusedOffer.id } })).status,
  ).toBe("WITHDRAWN");
});

test("Razorpay reuses one link and confirms only a matching captured payment", async () => {
  const holdBooking = await hold();
  vi.stubEnv("PAYMENT_GATEWAY", RAZORPAY);
  vi.stubEnv("RAZORPAY_KEY_ID", "rzp_test_fixture");
  vi.stubEnv("RAZORPAY_KEY_SECRET", "fixture-secret");
  let captures = false,
    amountMatches = true,
    created = 0;
  let orderReference = "";
  const linkId = "plink_Fixture";
  const payId = "pay_Fixture";
  const link = () => ({
    id: linkId,
    reference_id: orderReference,
    currency: "INR",
    amount: amountMatches ? holdBooking.pricePaise : holdBooking.pricePaise + 1,
    amount_paid: captures ? holdBooking.pricePaise : 0,
    status: captures ? "paid" : "created",
    short_url: "https://rzp.io/rzp/fixture",
    payments: captures
      ? [
          {
            payment_id: payId,
            amount: holdBooking.pricePaise,
            status: "captured",
            plink_id: linkId,
          },
        ]
      : null,
  });
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: string, init: RequestInit) => {
      const url = new URL(input);
      expect(url.origin).toBe("https://api.razorpay.com");
      if (init.method === "POST" && url.pathname === "/v1/payment_links") {
        created++;
        const payload = JSON.parse(String(init.body));
        orderReference = payload.reference_id;
        expect(payload.amount).toBe(holdBooking.pricePaise);
        expect(payload.accept_partial).toBe(false);
        expect(payload.notify).toEqual({ sms: false, email: false });
        return Response.json(link());
      }
      if (url.pathname === "/v1/payment_links")
        return Response.json({ payment_links: [] });
      expect(url.pathname).toBe("/v1/payment_links/" + linkId);
      return Response.json(link());
    }),
  );
  try {
    const first = await start(holdBooking.id, "success");
    expect(first.checkoutUrl).toBe(link().short_url);
    expect(await start(holdBooking.id, "success")).toEqual(first);
    expect(created).toBe(1);
    await refreshCheckout(customer, holdBooking.id);
    expect((await getBooking(customer, holdBooking.id)).status).toBe(
      "PAYMENT_PENDING",
    );

    captures = true;
    amountMatches = false;
    await expect(
      refreshCheckout(customer, holdBooking.id),
    ).rejects.toMatchObject({ code: "RAZORPAY_RESPONSE" });
    expect((await getBooking(customer, holdBooking.id)).status).toBe(
      "PAYMENT_PENDING",
    );

    amountMatches = true;
    await refreshCheckout(customer, holdBooking.id);
    expect((await getBooking(customer, holdBooking.id)).status).toBe(
      "CONFIRMED",
    );
    expect(
      await db.checkIn.count({ where: { bookingId: holdBooking.id } }),
    ).toBe(1);
    expect(
      await db.payment.findUnique({ where: { reference: first.reference } }),
    ).toMatchObject({
      provider: RAZORPAY,
      providerOrderId: linkId,
      status: "SUCCEEDED",
    });
  } finally {
    vi.unstubAllGlobals();
    vi.unstubAllEnvs();
  }
});
