import { randomUUID } from "node:crypto";
import { test, expect, afterAll } from "vitest";
import { database } from "@slotswap/database";
import { inventory } from "../../../packages/domain/tests/fixture";
import { requireTestServices } from "../../../packages/database/tests/local-target";
import {
  processEvent,
  refreshDealPrices,
} from "@slotswap/domain/notifications";
import { publish } from "@slotswap/domain/recovery";
import { reserve, cancel } from "@slotswap/domain";
import {
  beginCheckout,
  reconcileRefund,
  redeem,
  ticketToken,
} from "@slotswap/domain/payments";
import { redis } from "@slotswap/domain/redis";
requireTestServices();
const db = database();
const recipient = (alertChannels: string[]) =>
  db.user.create({
    data: {
      name: "Waitlist test",
      email: randomUUID() + "@example.test",
      alertChannels,
    },
  });
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});
test("inclusive window and price, optional business/resource, case-insensitive locality, channel intersection and replay", async () => {
  const f = await inventory(),
    s = await f.slot(),
    other = await inventory();
  const category = await db.category.create({ data: { name: randomUUID() } });
  const user = await recipient(["in_app", "email", "whatsapp"]);
  const base = {
    userId: user.id,
    locality: "kADri",
    categoryId: f.service.categoryId,
    maxPricePaise: 19000,
    startsAt: s.startsAt,
    endsAt: s.endsAt,
    businessId: f.business.id,
    resourceId: f.resource.id,
    channels: ["in_app", "email"],
  };
  const match = await db.waitlist.create({ data: base });
  await db.waitlist.createMany({
    data: [
      { categoryId: category.id },
      { locality: "Other" },
      { businessId: other.business.id },
      { resourceId: other.resource.id },
      { startsAt: new Date(+s.startsAt + 1) },
      { endsAt: new Date(+s.endsAt - 1) },
      { maxPricePaise: 18999 },
    ].map((m) => ({ ...base, ...m })),
  });
  const silent = await recipient([]),
    emailOnly = await recipient(["email"]),
    broad = await recipient(["in_app"]);
  for (const r of [silent, emailOnly, broad])
    await db.waitlist.create({
      data: { ...base, userId: r.id, resourceId: null, businessId: null },
    });
  const d = await db.$transaction((tx) =>
    publish(
      tx,
      f.business.id,
      { slotId: s.id, fixed: 19000, cutoffBefore: 0 },
      new Date(),
    ),
  );
  const pub = await db.outboxEvent.findFirstOrThrow({
    where: {
      kind: "deal.published",
      payload: { path: ["dealId"], equals: d!.id },
    },
  });
  const replay = await db.outboxEvent.create({
    data: { kind: pub.kind, payload: { dealId: d!.id } },
  });
  const joined = await db.outboxEvent.create({
    data: { kind: "waitlist.joined", payload: { waitlistId: match.id } },
  });
  await Promise.all([
    processEvent(pub.id),
    processEvent(replay.id),
    processEvent(joined.id),
  ]);
  await processEvent(pub.id);
  const matches = await db.notification.findMany({
    where: { dedupeKey: { startsWith: "match/" + d!.id + "/" } },
    include: { deliveries: true },
  });
  const mine = matches.filter((n) => n.userId === user.id);
  expect(mine).toHaveLength(1);
  expect(mine[0]).toMatchObject({
    dedupeKey: "match/" + d!.id + "/" + match.id,
    inApp: true,
    readAt: null,
    deliveries: [{ channel: "email" }],
  });
  expect(matches.some((n) => n.userId === silent.id)).toBe(false);
  expect(matches.find((n) => n.userId === emailOnly.id)).toMatchObject({
    inApp: false,
    deliveries: [{ channel: "email" }],
  });
  expect(matches.find((n) => n.userId === broad.id)).toMatchObject({
    inApp: true,
    deliveries: [],
  });
  expect(
    await db.outboxEvent.count({
      where: {
        kind: "notification.created",
        payload: { path: ["notificationId"], equals: mine[0].id },
      },
    }),
  ).toBe(1);
});
test("a new lower quote matches a previously unaffordable waitlist using the business pricing rules", async () => {
  const f = await inventory(),
    s = await f.slot(),
    u = await recipient(["whatsapp"]);
  await db.business.update({
    where: { id: f.business.id },
    data: { dynamicPricing: false, defaultDiscountBps: 0 },
  });
  const w = await db.waitlist.create({
    data: {
      userId: u.id,
      categoryId: f.service.categoryId,
      locality: f.branch.locality,
      resourceId: f.resource.id,
      startsAt: s.startsAt,
      endsAt: s.endsAt,
      maxPricePaise: 15000,
    },
  });
  const d = await db.$transaction((tx) =>
    publish(
      tx,
      f.business.id,
      { slotId: s.id, fixed: null, cutoffBefore: 0 },
      new Date(),
    ),
  );
  const key = "match/" + d!.id + "/" + w.id;
  const event = (kind: string) =>
    db.outboxEvent.findFirstOrThrow({
      where: { kind, payload: { path: ["dealId"], equals: d!.id } },
    });
  await processEvent((await event("deal.published")).id);
  expect(await db.notification.count({ where: { dedupeKey: key } })).toBe(0);
  await db.business.update({
    where: { id: f.business.id },
    data: { defaultDiscountBps: 3000 },
  });
  await refreshDealPrices();
  await refreshDealPrices();
  await processEvent((await event("deal.price_reduced")).id);
  expect(
    await db.notification.findUnique({
      where: { dedupeKey: key },
      include: { deliveries: true },
    }),
  ).toMatchObject({
    kind: "deal.price_reduced",
    inApp: false,
    deliveries: [{ channel: "whatsapp" }],
  });
});
test("booking lifecycle schedules warnings and reminders, suppresses stale reminders and reports refunds, check-ins and approvals", async () => {
  const f = await inventory(),
    u = await recipient(["in_app"]),
    s = await f.slot();
  const b = await reserve(u.id, randomUUID(), { slotId: s.id });
  async function deliver(kind: string, bookingId = b.id) {
    const e = await db.outboxEvent.findFirstOrThrow({
      where: { kind, payload: { path: ["bookingId"], equals: bookingId } },
    });
    await processEvent(e.id);
  }
  await deliver("booking.reserved");
  const warning = await db.outboxEvent.findUniqueOrThrow({
    where: { scheduleKey: "reservation.warning/" + b.id },
  });
  expect(+warning.dispatchAfter).toBe(+new Date(b.expiresAt!) - 60000);
  await processEvent(warning.id);
  const paid = await beginCheckout(u.id, b.id, "Test card", "success");
  await deliver("booking.confirmed");
  const reminder = await db.outboxEvent.findUniqueOrThrow({
    where: { scheduleKey: "appointment.reminder/" + b.id },
  });
  expect(+reminder.dispatchAfter).toBe(+s.startsAt - 3600000);
  await cancel(u.id, randomUUID(), b.id);
  await reconcileRefund(paid.reference);
  await deliver("booking.cancelled");
  await deliver("payment.refunded");
  await processEvent(reminder.id);
  await db.businessMembership.create({
    data: { businessId: f.business.id, userId: u.id, role: "OWNER" },
  });
  const approval = await db.outboxEvent.create({
    data: { kind: "business.approved", payload: { businessId: f.business.id } },
  });
  await processEvent(approval.id);
  await db.user.update({ where: { id: u.id }, data: { role: "OWNER" } });
  const near = await f.slot();
  await db.slot.update({
    where: { id: near.id },
    data: {
      startsAt: new Date(Date.now() + 600000),
      endsAt: new Date(Date.now() + 2400000),
    },
  });
  const visit = await reserve(u.id, randomUUID(), { slotId: near.id });
  await beginCheckout(u.id, visit.id, "Test card", "success");
  await deliver("booking.confirmed", visit.id);
  await deliver("appointment.reminder", visit.id);
  await redeem(u.id, f.business.id, ticketToken(visit.id));
  await deliver("booking.completed", visit.id);
  const kinds = (await db.notification.findMany({ where: { userId: u.id } }))
    .map((n) => n.kind)
    .sort();
  expect(kinds).toEqual(
    [
      "reservation.warning",
      "booking.confirmed",
      "booking.cancelled",
      "payment.refunded",
      "business.approved",
      "booking.confirmed",
      "appointment.reminder",
      "booking.completed",
    ].sort(),
  );
});
