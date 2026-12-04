import { randomUUID } from "node:crypto";
import { beforeAll, afterAll, expect, test } from "vitest";
import { database } from "@slotswap/database";
import { cancel, reserve } from "../bookings";
import { beginCheckout, reconcileRefund, settle } from "../payments";
import { LOCAL } from "../gateway";
import { quote, publish, expireDeals } from "../recovery";
import { inventory } from "./fixture";
import { redis } from "../redis";
import { requireTestServices } from "../../database/tests/local-target";

requireTestServices();
const db = database();
let customer: string;
beforeAll(async () => {
  process.env.PAYMENT_GATEWAY = LOCAL;
  customer = (
    await db.user.create({
      data: { name: "Recovery fixture", email: randomUUID() + "@example.test" },
    })
  ).id;
});
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});

test("default discount boundaries use exact UTC instants, including a millisecond either side", async () => {
  const f = await inventory(),
    start = new Date("2030-01-02T09:00:00Z");
  for (const [minutes, before, at] of [
    [1440, 10000, 9000],
    [720, 9000, 8000],
    [360, 8000, 7000],
    [120, 7000, 5500],
    [30, 5500, 4000],
  ]) {
    for (const [offset, expected] of [
      [-1, before],
      [0, at],
      [1, at],
    ])
      expect(
        await quote(
          db,
          f.business.id,
          10000,
          null,
          start,
          new Date(+start - minutes * 60000 + offset),
        ),
      ).toBe(expected);
  }
});
test("fixed and disabled pricing, custom tiers, rounding, cap, floor and impossible offers", async () => {
  const f = await inventory(),
    id = f.business.id,
    now = new Date(),
    start = new Date(+now + 60000);
  const calc = (original: number, fixed: number | null = null) =>
    quote(db, id, original, fixed, start, now);
  await db.pricingRule.deleteMany({ where: { businessId: id } });
  await db.pricingRule.create({
    data: {
      businessId: id,
      minutesBefore: 5,
      discountBps: 5000,
      floorPaise: 0,
    },
  });
  expect(await calc(101)).toBe(51);
  expect(await calc(0)).toBe(0);
  expect(await calc(1000, 850)).toBe(850);
  await db.business.update({ where: { id }, data: { maxDiscountBps: 2500 } });
  expect(await calc(101)).toBe(76);
  await db.pricingRule.updateMany({
    where: { businessId: id },
    data: { floorPaise: 90 },
  });
  expect(await calc(101)).toBe(90);
  await db.business.update({
    where: { id },
    data: { dynamicPricing: false, defaultDiscountBps: 1000 },
  });
  expect(await calc(101)).toBe(91);
  await db.business.update({ where: { id }, data: { minimumPaise: 99 } });
  expect(await calc(101)).toBe(99);
  expect(await calc(101, 80)).toBeNull();
  expect(await calc(98)).toBeNull();
});
test("replayed paid cancellation commits one partial refund and replacement; subsequent bookings keep their snapshot", async () => {
  const f = await inventory(),
    id = f.business.id,
    s = await f.slot();
  await db.business.update({
    where: { id },
    data: {
      autoPublish: true,
      dynamicPricing: false,
      defaultDiscountBps: 3000,
      refundBps: 7500,
      maxWindowMinutes: 20000,
      minLeadMinutes: 45,
    },
  });
  const first = await reserve(customer, randomUUID(), { slotId: s.id });
  const paid = await beginCheckout(customer, first.id, "Test card", "success");
  await db.business.update({
    where: { id },
    data: { refundBps: 0, cancelLeadMinutes: 20000 },
  });
  const key = randomUUID();
  await Promise.all([
    cancel(customer, key, first.id),
    cancel(customer, key, first.id),
    cancel(customer, randomUUID(), first.id),
  ]);
  const deal = await db.deal.findUniqueOrThrow({
    where: { sourceBookingId: first.id },
  });
  expect(deal).toMatchObject({
    managed: true,
    status: "ACTIVE",
    originalPaise: 19995,
    pricePaise: 13997,
    cutoffAt: new Date(+s.startsAt - 45 * 60000),
  });
  expect(
    await db.outboxEvent.count({
      where: {
        kind: "deal.published",
        payload: { path: ["dealId"], equals: deal.id },
      },
    }),
  ).toBe(1);
  await Promise.all([
    reconcileRefund(paid.reference),
    reconcileRefund(paid.reference),
  ]);
  await settle(LOCAL, {
    reference: paid.reference,
    amountPaise: first.pricePaise,
    outcome: "paid",
  });
  const receipt = await db.payment.findUniqueOrThrow({
    where: { reference: paid.reference },
    include: { refunds: true },
  });
  expect(receipt.status).toBe("PARTIALLY_REFUNDED");
  expect(receipt.refunds).toHaveLength(1);
  expect(receipt.refunds[0]).toMatchObject({
    amountPaise: 14996,
    status: "SUCCEEDED",
  });
  const second = await reserve(customer, randomUUID(), {
    slotId: s.id,
    dealId: deal.id,
    expectedPricePaise: 13997,
  });
  await db.business.update({
    where: { id },
    data: { defaultDiscountBps: 5000 },
  });
  await beginCheckout(customer, second.id, "Test UPI", "success");
  expect(
    (await db.payment.findFirstOrThrow({ where: { bookingId: second.id } }))
      .amountPaise,
  ).toBe(13997);
  await expect(cancel(customer, randomUUID(), second.id)).rejects.toMatchObject(
    { code: "CANCELLATION_CLOSED" },
  );
});
test("only confirmed cancellations with business opt-in, lead time and listing window qualify", async () => {
  const f = await inventory();
  for (const policy of [
    { autoPublish: false, maxWindowMinutes: 20000, minLeadMinutes: 0 },
    { autoPublish: true, maxWindowMinutes: 1, minLeadMinutes: 0 },
    { autoPublish: true, maxWindowMinutes: 30000, minLeadMinutes: 20000 },
  ]) {
    await db.business.update({
      where: { id: f.business.id },
      data: { ...policy, refundBps: 0 },
    });
    const slot = await f.slot(),
      b = await reserve(customer, randomUUID(), { slotId: slot.id });
    await beginCheckout(customer, b.id, "Test UPI", "success");
    expect((await cancel(customer, randomUUID(), b.id)).status).toBe(
      "CANCELLED",
    );
    expect(await db.deal.count({ where: { sourceBookingId: b.id } })).toBe(0);
    expect(
      await db.refund.count({ where: { payment: { bookingId: b.id } } }),
    ).toBe(0);
    expect(
      (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
    ).toBe("AVAILABLE");
  }
  await db.business.update({
    where: { id: f.business.id },
    data: { minLeadMinutes: 0 },
  });
  const hold = await reserve(customer, randomUUID(), {
    slotId: (await f.slot()).id,
  });
  await cancel(customer, randomUUID(), hold.id);
  expect(await db.deal.count({ where: { sourceBookingId: hold.id } })).toBe(0);
});
test("stale displayed price, catalogue reductions, protected floors and cutoff are rechecked at reserve", async () => {
  const f = await inventory(),
    s = await f.slot(),
    id = f.business.id;
  const deal = await publish(
    db,
    id,
    { slotId: s.id, cutoffBefore: 1, fixed: null },
    new Date(),
  );
  if (!deal) throw Error("Expected manual offer");
  await db.business.update({
    where: { id },
    data: { defaultDiscountBps: 2000 },
  });
  await expect(
    reserve(customer, randomUUID(), {
      slotId: s.id,
      dealId: deal.id,
      expectedPricePaise: deal.pricePaise,
    }),
  ).rejects.toMatchObject({ code: "PRICE_CHANGED" });
  await db.business.update({ where: { id }, data: { minimumPaise: 18000 } });
  await db.resource.update({
    where: { id: f.resource.id },
    data: { pricePaise: 17000 },
  });
  await expect(
    reserve(customer, randomUUID(), { slotId: s.id, dealId: deal.id }),
  ).rejects.toMatchObject({ status: 409 });
  await db.deal.update({
    where: { id: deal.id },
    data: { cutoffAt: new Date(Date.now() - 1) },
  });
  await expect(
    reserve(customer, randomUUID(), { slotId: s.id, dealId: deal.id }),
  ).rejects.toMatchObject({ code: "DEAL_UNAVAILABLE" });
  await Promise.all([expireDeals(), expireDeals()]);
  expect(
    (await db.deal.findUniqueOrThrow({ where: { id: deal.id } })).status,
  ).toBe("EXPIRED");
  expect(
    await db.outboxEvent.count({
      where: {
        kind: "deal.expired",
        payload: { path: ["dealId"], equals: deal.id },
      },
    }),
  ).toBe(1);
});
