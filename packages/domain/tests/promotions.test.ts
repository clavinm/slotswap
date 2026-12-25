import { randomUUID } from "node:crypto";
import { afterAll, beforeAll, test, expect } from "vitest";
import { database } from "@slotswap/database";
import { requireTestServices } from "../../database/tests/local-target";
import { inventory } from "./fixture";
import { reserve, cancel, getBooking } from "../bookings";
import { beginCheckout, settle } from "../payments";
import { LOCAL } from "../gateway";
import { redis } from "../redis";
import { editCart, reservationInput } from "../promotions/cart";
import { manage, campaignDesk } from "../promotions/management";
import { basis, discount } from "../promotions/pricing";
requireTestServices();
const db = database();
let f: Awaited<ReturnType<typeof inventory>>, admin: string, owner: string;
const account = async (role: "ADMIN" | "OWNER" | "CUSTOMER" = "CUSTOMER") =>
  (
    await db.user.create({
      data: {
        role,
        email: randomUUID() + "@example.test",
        name: "Campaign fixture",
      },
    })
  ).id;
beforeAll(async () => {
  f = await inventory();
  admin = await account("ADMIN");
  owner = await account("OWNER");
  await db.businessMembership.create({
    data: { businessId: f.business.id, userId: owner },
  });
  process.env.PAYMENT_GATEWAY = LOCAL;
});
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});
async function campaign(extra: Record<string, unknown> = {}) {
  const code = randomUUID().slice(0, 8).toUpperCase();
  const data = await manage(admin, {
    action: "create",
    code,
    config: {
      name: code,
      title: "Opening offer",
      businessId: f.business.id,
      value: 5000,
      startsAt: new Date(Date.now() - 86400000),
      endsAt: new Date(Date.now() + 86400000),
      ...extra,
    },
  });
  const id = (data as { id: string }).id;
  await manage(admin, { action: "state", id, state: "ACTIVE", confirm: true });
  return { id, code };
}
async function select(user: string) {
  return (await editCart(user, {
    action: "select",
    slotId: (await f.slot()).id,
  }))!;
}
async function apply(user: string, code: string) {
  const current = await select(user);
  return (await editCart(user, {
    action: "apply",
    version: current.version,
    code,
  }))!;
}
async function hold(user: string, q: string) {
  return reserve(user, q, await reservationInput(user, q));
}
async function confirm(user: string, id: string, amount: number) {
  const payment = await beginCheckout(user, id, "Test UPI", "pending", true);
  const event = {
    reference: payment.reference,
    amountPaise: amount,
    outcome: "paid" as const,
  };
  await Promise.all([settle(LOCAL, event), settle(LOCAL, event)]);
}
test("integer half-up, caps, clamping and original versus remaining base", () => {
  expect(basis(19995, 1000)).toBe(2000);
  expect(
    discount(
      { value: 2000, percent: true, cap: 15000, originalBase: false },
      100000,
      200000,
    ),
  ).toBe(15000);
  expect(
    discount(
      { value: 999999, percent: false, cap: null, originalBase: false },
      1,
      200,
    ),
  ).toBe(1);
  expect(
    discount(
      { value: 1000, percent: true, cap: null, originalBase: true },
      15,
      100,
    ),
  ).toBe(10);
});
test("cart revisions, removal, invalidation, stale and expired quote", async () => {
  const user = await account(),
    c = await campaign({ resourceId: f.resource.id });
  const q = await apply(user, c.code.toLowerCase());
  expect(q.bill.total).toBe(14995);
  const removed = (await editCart(user, {
    action: "remove",
    version: q.version,
  }))!;
  expect(removed.bill.total).toBe(19995);
  await expect(hold(user, q.quoteId)).rejects.toMatchObject({
    code: "CART_CHANGED",
  });
  await db.checkoutQuote.update({
    where: { id: removed.quoteId },
    data: { expiresAt: new Date(0) },
  });
  await expect(hold(user, removed.quoteId)).rejects.toMatchObject({
    code: "QUOTE_EXPIRED",
  });
  await apply(user, c.code);
  const other = await inventory();
  const changed = (await editCart(user, {
    action: "select",
    slotId: (await other.slot()).id,
  }))!;
  expect(changed.notice).toBeTruthy();
  expect(changed.bill.adjustments).toHaveLength(0);
});
test("private assignments, discovery, blocked and temporary access, tenant authorization", async () => {
  const user = await account(),
    c = await campaign({ access: "PRIVATE", funding: "MERCHANT" });
  expect((await select(user)).offers.map((o) => o.code)).not.toContain(c.code);
  await expect(apply(user, c.code)).rejects.toMatchObject({
    code: "COUPON_NOT_FOUND",
  });
  await expect(
    manage(user, {
      action: "assign",
      id: c.id,
      customerId: user,
      assigned: true,
    }),
  ).rejects.toMatchObject({ status: 403 });
  const outsider = await account("OWNER");
  await expect(
    manage(outsider, {
      action: "assign",
      id: c.id,
      customerId: user,
      assigned: true,
    }),
  ).rejects.toMatchObject({ status: 403 });
  await manage(owner, {
    action: "assign",
    id: c.id,
    customerId: user,
    assigned: true,
  });
  const assigned = await apply(user, c.code);
  expect(assigned.offers.some((o) => o.code === c.code)).toBe(true);
  await expect(
    manage(owner, { action: "block", customerId: user, reason: "global" }),
  ).rejects.toMatchObject({ status: 403 });
  const r = await manage(admin, {
    action: "block",
    customerId: user,
    reason: "global",
  });
  await expect(hold(user, assigned.quoteId)).rejects.toMatchObject({
    code: "CUSTOMER_NOT_ELIGIBLE",
  });
  await db.promotionRestriction.update({
    where: { id: (r as { id: string }).id },
    data: { until: new Date(0) },
  });
  expect((await apply(user, c.code)).bill.total).toBe(14995);
  await manage(owner, {
    action: "block",
    id: c.id,
    customerId: user,
    reason: "merchant restriction",
  });
  await expect(apply(user, c.code)).rejects.toMatchObject({
    code: "CUSTOMER_NOT_ELIGIBLE",
  });
  expect((await hold(user, (await select(user)).quoteId)).status).toBe(
    "RESERVED",
  );
  expect((await campaignDesk(outsider)).campaigns).toHaveLength(0);
});
test("first booking, alias usage, shared settlement, duplicate confirmation and cancellation history", async () => {
  const user = await account(),
    c = await campaign({
      perUser: 1,
      firstOnly: true,
      funding: "SHARED",
      merchantBps: 3000,
    });
  const alias = (
    (await manage(admin, { action: "code", id: c.id })) as { code: string }
  ).code;
  const q = await apply(user, c.code),
    b = await hold(user, q.quoteId);
  expect(await hold(user, q.quoteId)).toEqual(b);
  await expect(apply(user, alias)).rejects.toMatchObject({
    code: "FIRST_BOOKING_REQUIRED",
  });
  await manage(admin, {
    action: "state",
    id: c.id,
    state: "PAUSED",
    confirm: true,
  });
  await confirm(user, b.id, b.pricePaise);
  const s = await db.bookingSettlement.findUniqueOrThrow({
    where: { bookingId: b.id },
  });
  expect(s.merchantPaise).toBe(18495 - 1850);
  expect(s.platformPaise).toBe(1850 - 3500);
  await cancel(user, randomUUID(), b.id);
  expect(
    (await db.couponRedemption.findFirstOrThrow({ where: { bookingId: b.id } }))
      .status,
  ).toBe("REDEEMED");
  await expect(apply(user, c.code)).rejects.toMatchObject({
    code: "CAMPAIGN_UNAVAILABLE",
  });
});
test("configured restoration, group across codes, expiry and failed payment release allowances", async () => {
  const user = await account(),
    group = (
      (await manage(admin, {
        action: "group",
        name: "Trial",
        perCustomer: 1,
      })) as { id: string }
    ).id;
  const c = await campaign({
      groupId: group,
      restoration: "RESTORE_ON_ELIGIBLE_CUSTOMER_CANCELLATION",
    }),
    other = await campaign({ groupId: group });
  const q = await apply(user, c.code),
    b = await hold(user, q.quoteId);
  await expect(apply(user, other.code)).rejects.toMatchObject({
    code: "USER_LIMIT_REACHED",
  });
  await confirm(user, b.id, b.pricePaise);
  await cancel(user, randomUUID(), b.id);
  expect(
    (await db.couponRedemption.findFirstOrThrow({ where: { bookingId: b.id } }))
      .status,
  ).toBe("REVERSED");
  const next = await hold(user, (await apply(user, other.code)).quoteId);
  await db.booking.update({
    where: { id: next.id },
    data: { expiresAt: new Date(0) },
  });
  await getBooking(user, next.id);
  expect(
    (
      await db.couponRedemption.findFirstOrThrow({
        where: { bookingId: next.id },
      })
    ).status,
  ).toBe("EXPIRED");
  const last = await hold(user, (await apply(user, c.code)).quoteId);
  const payment = await beginCheckout(
    user,
    last.id,
    "Test UPI",
    "pending",
    true,
  );
  await settle(LOCAL, {
    reference: payment.reference,
    amountPaise: last.pricePaise,
    outcome: "failed",
  });
  expect(
    (
      await db.couponRedemption.findFirstOrThrow({
        where: { bookingId: last.id },
      })
    ).status,
  ).toBe("RELEASED");
});
test("100 distinct slot reservations cannot overspend ten allowances", async () => {
  const c = await campaign({ totalLimit: 10, budget: 50000 });
  const attempts = [];
  for (let i = 0; i < 100; i++) {
    const user = await account();
    const q = await apply(user, c.code);
    attempts.push({ user, q: q.quoteId });
  }
  const results = await Promise.allSettled(
    attempts.map(({ user, q }) => hold(user, q)),
  );
  expect(results.filter((r) => r.status === "fulfilled")).toHaveLength(10);
  for (const r of results)
    if (r.status === "rejected")
      expect(r.reason.code).toMatch(/CAMPAIGN_LIMIT_REACHED|BUDGET_EXHAUSTED/);
  const sum = await db.couponRedemption.aggregate({
    where: { promotionId: c.id },
    _sum: { amount: true },
    _count: true,
  });
  expect(sum._sum.amount).toBe(50000);
  expect(sum._count).toBe(10);
}, 120000);

test("effective schedules, manual visibility, appointment targeting and stacking", async () => {
  const user = await account(),
    other = await inventory(),
    c = await campaign({
      access: "HIDDEN",
      percent: true,
      value: 2000,
      cap: 1000,
      minimum: 19000,
    });
  const q = await apply(user, c.code);
  expect(q.offers.some((o) => o.code === c.code)).toBe(false);
  expect(q.bill.total).toBe(18995);
  for (const [rules, reason] of [
    [{ minimum: 20000 }, "MINIMUM_VALUE_NOT_MET"],
    [
      {
        categoryId: (await db.category.create({ data: { name: randomUUID() } }))
          .id,
      },
      "CATEGORY_NOT_ELIGIBLE",
    ],
    [{ appointmentUntil: new Date(0) }, "APPOINTMENT_NOT_ELIGIBLE"],
    [{ serviceId: other.service.id }, "BUSINESS_NOT_ELIGIBLE"],
    [
      {
        weekdays: [],
        minuteFrom: 0,
        minuteUntil: 1,
        appointmentFrom: new Date("2050-01-01"),
      },
      "APPOINTMENT_NOT_ELIGIBLE",
    ],
    [{ startsAt: new Date(0), endsAt: new Date(1) }, "COUPON_EXPIRED"],
  ] as const) {
    await db.promotion.update({
      where: { id: c.id },
      data: { ...rules } as never,
    });
    await expect(apply(user, c.code)).rejects.toMatchObject({ code: reason });
    await db.promotion.update({
      where: { id: c.id },
      data: {
        minimum: 0,
        categoryId: null,
        serviceId: null,
        appointmentUntil: null,
        minuteFrom: null,
        minuteUntil: null,
        appointmentFrom: null,
      },
    });
  }
  const a = await campaign({
    automatic: true,
    stackAuto: true,
    exclusiveGroup: "slot",
    priority: 99,
    value: 1000,
  });
  try {
    const exclusive = await campaign({
      stackAuto: true,
      exclusiveGroup: "slot",
    });
    await expect(apply(user, exclusive.code)).rejects.toMatchObject({
      code: "STACKING_NOT_ALLOWED",
    });
    const compatible = await campaign({
      stackAuto: true,
      percent: true,
      value: 1000,
    });
    const stacked = await apply(user, compatible.code);
    expect(stacked.bill.adjustments.map((a) => a.amount)).toEqual([1000, 1900]);
  } finally {
    await manage(admin, {
      action: "state",
      id: a.id,
      state: "PAUSED",
      confirm: true,
    });
  }
});
test("budget alone, campaign aliases, period limits and group blocking", async () => {
  const user = await account(),
    c = await campaign({ budget: 7500, perUser: 1 });
  const first = await hold(user, (await apply(user, c.code)).quoteId);
  await confirm(user, first.id, first.pricePaise);
  const alias = (
    (await manage(admin, { action: "code", id: c.id })) as { code: string }
  ).code;
  await expect(apply(user, alias)).rejects.toMatchObject({
    code: "USER_LIMIT_REACHED",
  });
  const next = await account();
  await expect(apply(next, alias)).rejects.toMatchObject({
    code: "BUDGET_EXHAUSTED",
  });
  for (const period of ["daily", "weekly", "monthly"]) {
    const limited = await campaign({ [period]: 1 });
    await hold(user, (await apply(user, limited.code)).quoteId);
    await expect(apply(next, limited.code)).rejects.toMatchObject({
      code: "CAMPAIGN_LIMIT_REACHED",
    });
  }
  const group = (
    (await manage(admin, {
      action: "group",
      name: "Local offers",
      perCustomer: 2,
    })) as { id: string }
  ).id;
  const grouped = await campaign({ groupId: group });
  const block = await manage(admin, {
    action: "block",
    groupId: group,
    customerId: next,
    reason: "Locked",
  });
  await expect(apply(next, grouped.code)).rejects.toMatchObject({
    code: "CUSTOMER_NOT_ELIGIBLE",
  });
  await manage(admin, {
    action: "unblock",
    restrictionId: (block as { id: string }).id,
  });
  expect((await apply(next, grouped.code)).bill.total).toBe(14995);
});
test("distinct requests racing one first-time quote, full subsidy, fees, tax and refund reversal", async () => {
  const user = await account(),
    c = await campaign({ firstOnly: true, value: 9999999 });
  await db.branchCharges.create({
    data: {
      branchId: f.branch.id,
      feePaise: 100,
      feeTaxBps: 1800,
      serviceTaxBps: 500,
    },
  });
  try {
    const q = await apply(user, c.code);
    expect(q.bill.total).toBe(118);
    const input = await reservationInput(user, q.quoteId);
    const race = await Promise.allSettled([
      reserve(user, randomUUID(), input),
      reserve(user, randomUUID(), input),
    ]);
    const winners = race.filter((x) => x.status === "fulfilled");
    expect(winners).toHaveLength(1);
    const booking = winners[0]!.value;
    await confirm(user, booking.id, 118);
    await cancel(user, randomUUID(), booking.id);
    const payment = await db.payment.findFirstOrThrow({
      where: { bookingId: booking.id },
    });
    const { reconcileRefund } = await import("../payments");
    await reconcileRefund(payment.reference);
    await reconcileRefund(payment.reference);
    expect(
      await db.settlementReversal.count({ where: { bookingId: booking.id } }),
    ).toBe(1);
    const reversal = await db.settlementReversal.findFirstOrThrow({
      where: { bookingId: booking.id },
    });
    expect(reversal.paidRefundPaise).toBe(118);
    expect(
      reversal.merchantReversalPaise +
        reversal.platformReversalPaise +
        reversal.taxReversalPaise,
    ).toBe(118);
  } finally {
    await db.branchCharges.delete({ where: { branchId: f.branch.id } });
  }
});

test("owner multi-target campaigns, duplication, funding limits and scoped analytics", async () => {
  const user = await account(),
    c = await campaign({ funding: "MERCHANT", merchantBudget: 5000 }),
    outside = await inventory();
  await expect(
    manage(owner, {
      action: "target",
      id: c.id,
      field: "serviceId",
      targetId: outside.service.id,
    }),
  ).rejects.toMatchObject({ status: 403 });
  await manage(owner, {
    action: "target",
    id: c.id,
    field: "resourceId",
    targetId: f.resource.id,
  });
  const copy = (await manage(owner, { action: "duplicate", id: c.id })) as {
    id: string;
  };
  expect(
    await db.promotionTarget.count({
      where: { promotionId: copy.id, resourceId: f.resource.id },
    }),
  ).toBe(1);
  const quote = await apply(user, c.code),
    booking = await hold(user, quote.quoteId);
  await confirm(user, booking.id, booking.pricePaise);
  await expect(apply(await account(), c.code)).rejects.toMatchObject({
    code: "BUDGET_EXHAUSTED",
  });
  const desk = await campaignDesk(owner);
  expect(desk.analytics.find((row) => row.id === c.id)).toMatchObject({
    applications: 1,
    appliedCarts: 1,
    confirmed: 1,
    convertedCarts: 1,
    newCustomers: 1,
    repeatBookings: 0,
    bookingValue: booking.pricePaise,
  });
  expect(
    desk.campaigns.every(
      (p) => p.businessId === f.business.id && p.funding === "MERCHANT",
    ),
  ).toBe(true);
});

test("cancelling a fully subsidized session reverses funding without issuing a customer refund", async () => {
  const user = await account(),
    c = await campaign({ value: 50000 });
  const q = await apply(user, c.code);
  expect(q.bill.total).toBe(0);
  const b = await hold(user, q.quoteId);
  await confirm(user, b.id, 0);
  await cancel(user, randomUUID(), b.id);
  await cancel(user, randomUUID(), b.id);
  const reversal = await db.settlementReversal.findFirstOrThrow({
    where: { bookingId: b.id },
  });
  expect(reversal.refundId).toBeNull();
  expect(reversal.paidRefundPaise).toBe(0);
  expect(reversal.merchantReversalPaise).toBe(q.bill.merchantSettlement);
  expect(reversal.platformReversalPaise).toBe(-q.bill.merchantSettlement);
});

test("campaign reconciliation resumes after restart and respects live allowances", async () => {
  const { reconcileCampaigns } = await import("../promotions/management");
  const c = await campaign({ totalLimit: 1 }),
    user = await account(),
    q = await apply(user, c.code);
  const booking = await hold(user, q.quoteId);
  await reconcileCampaigns();
  await reconcileCampaigns();
  expect(
    (await db.promotion.findUniqueOrThrow({ where: { id: c.id } })).state,
  ).toBe("EXHAUSTED");
  await cancel(user, randomUUID(), booking.id);
  // Simulate an imported stale allowance with a durable cancelled-unpaid booking.
  await db.couponRedemption.update({
    where: {
      bookingId_promotionId: { bookingId: booking.id, promotionId: c.id },
    },
    data: { status: "RESERVED" },
  });
  await reconcileCampaigns();
  await reconcileCampaigns();
  expect(
    await db.promotionEvent.count({
      where: { promotionId: c.id, action: "redemption.reconciled" },
    }),
  ).toBe(1);
  expect(
    (await db.promotion.findUniqueOrThrow({ where: { id: c.id } })).state,
  ).toBe("ACTIVE");
  expect(
    await db.promotionEvent.count({
      where: { promotionId: c.id, action: "campaign.reconciled" },
    }),
  ).toBe(2);
});

test("a schedule change requires fresh consent even when the price is unchanged", async () => {
  const user = await account(),
    cart = await select(user);
  await db.slot.update({
    where: { id: cart.slotId },
    data: {
      startsAt: new Date(+cart.startsAt + 60000),
      endsAt: new Date(+cart.endsAt + 60000),
    },
  });
  await expect(hold(user, cart.quoteId)).rejects.toMatchObject({
    code: "PRICE_CHANGED",
  });
  const fresh = await editCart(user, { action: "quote" });
  expect(fresh?.bill.total).toBe(cart.bill.total);
  expect(fresh?.quoteId).not.toBe(cart.quoteId);
});

test("owner funding permissions and snapshotted merchant and cutoff restoration", async () => {
  const { cancelBooking } = await import("../bookings");
  const config = {
    name: "Evening opening",
    title: "Evening opening",
    businessId: f.business.id,
    value: 3000,
    startsAt: new Date(Date.now() - 60000),
    endsAt: new Date(Date.now() + 86400000),
    funding: "MERCHANT",
    restoration: "RESTORE_ON_MERCHANT_CANCELLATION",
  };
  await expect(
    manage(owner, {
      action: "create",
      config: { ...config, funding: "PLATFORM" },
    }),
  ).rejects.toMatchObject({ status: 403 });
  const code = randomUUID().slice(0, 8).toUpperCase();
  const offer = (await manage(owner, { action: "create", code, config })) as {
    id: string;
  };
  await manage(owner, {
    action: "state",
    id: offer.id,
    state: "ACTIVE",
    confirm: true,
  });
  const user = await account(),
    q = await apply(user, code),
    b = await hold(user, q.quoteId);
  // A price/funding edit after reservation must not affect the accepted bill or restoration terms.
  const active = await db.promotion.findUniqueOrThrow({
    where: { id: offer.id },
  });
  await manage(owner, {
    action: "edit",
    id: offer.id,
    version: active.version,
    confirm: true,
    config: { ...config, value: 1000, restoration: "NEVER_RESTORE" },
  });
  await expect(
    db.checkoutQuote.update({
      where: { id: q.quoteId },
      data: { bill: { total: 1 } },
    }),
  ).rejects.toThrow();
  await confirm(user, b.id, b.pricePaise);
  await db.$transaction((tx) => cancelBooking(tx, b.id, owner, f.business.id));
  expect(
    await db.couponRedemption.findUniqueOrThrow({
      where: {
        bookingId_promotionId: { bookingId: b.id, promotionId: offer.id },
      },
    }),
  ).toMatchObject({ amount: 3000, status: "REVERSED" });
  for (const [cutoff, expected] of [
    [1, "REVERSED"],
    [1000000, "REDEEMED"],
  ] as const) {
    const c = await campaign({
      restoration: "RESTORE_BEFORE_APPOINTMENT_CUTOFF",
      cutoffMinutes: cutoff,
    });
    const booked = await hold(user, (await apply(user, c.code)).quoteId);
    await confirm(user, booked.id, booked.pricePaise);
    await cancel(user, randomUUID(), booked.id);
    const line = await db.couponRedemption.findUniqueOrThrow({
      where: {
        bookingId_promotionId: { bookingId: booked.id, promotionId: c.id },
      },
    });
    expect(line.status).toBe(expected);
  }
});

test("additional resources extend the primary target within the same merchant", async () => {
  const c = await campaign({ resourceId: f.resource.id, funding: "MERCHANT" });
  const alt = await db.resource.create({
    data: { name: "Second court", branchId: f.branch.id, pricePaise: 19995 },
  });
  await manage(owner, {
    action: "target",
    id: c.id,
    field: "resourceId",
    targetId: alt.id,
  });
  const user = await account();
  expect((await apply(user, c.code)).bill.total).toBe(14995);
  const slot = await f.slot();
  await db.slot.update({
    where: { id: slot.id },
    data: { resourceId: alt.id },
  });
  const q = await editCart(user, { action: "select", slotId: slot.id });
  expect(q?.bill.adjustments.map((row) => row.code)).toContain(c.code);
});
