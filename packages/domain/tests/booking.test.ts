import { afterAll, beforeAll, expect, test } from "vitest";
import { randomUUID } from "node:crypto";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { setTimeout as delay } from "node:timers/promises";
import { database } from "@slotswap/database";
import { reserve, cancel, getBooking, reconcileExpired } from "../bookings";
import { assertTransition } from "../state";
import { redis } from "../redis";
import { inventory } from "./fixture";
import { requireTestServices } from "../../database/tests/local-target";
requireTestServices();
const db = database();
let fixture: Awaited<ReturnType<typeof inventory>>, actor: string;
beforeAll(async () => {
  fixture = await inventory();
  actor = (
    await db.user.create({
      data: {
        name: "Reservation fixture",
        email: randomUUID() + "@example.test",
      },
    })
  ).id;
});
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});

test("validates checkout, cancellation and refund state transitions", () => {
  const path = [
    "PENDING",
    "RESERVED",
    "PAYMENT_PENDING",
    "CONFIRMED",
    "COMPLETED",
  ] as const;
  path.slice(1).forEach((to, i) => assertTransition(path[i], to));
  assertTransition("CONFIRMED", "CANCELLED");
  assertTransition("CANCELLED", "REFUND_PENDING");
  assertTransition("REFUND_PENDING", "REFUNDED");
  for (const from of ["RESERVED", "PAYMENT_PENDING"] as const)
    assertTransition(from, "EXPIRED");
  for (const from of [
    "PENDING",
    "RESERVED",
    "EXPIRED",
    "CANCELLED",
    "REFUNDED",
    "COMPLETED",
  ] as const)
    expect(() => assertTransition(from, "CONFIRMED")).toThrow();
});
test("snapshots the price and commission, deduplicates simultaneous retries and releases exactly once", async () => {
  const slot = await fixture.slot(),
    key = randomUUID();
  const deal = await db.deal.create({
    data: {
      slotId: slot.id,
      pricePaise: 12345,
      originalPaise: 25000,
      status: "ACTIVE",
      cutoffAt: slot.startsAt,
    },
  });
  const input = { slotId: slot.id, dealId: deal.id, expectedPricePaise: 12345 };
  const [a, b] = await Promise.all([
    reserve(actor, key, input),
    reserve(actor, key, input),
  ]);
  expect(a).toEqual(b);
  const stored = await db.booking.findUniqueOrThrow({ where: { id: a.id } });
  expect(+stored.expiresAt! - +stored.createdAt).toBe(300000);
  expect(a).toMatchObject({
    pricePaise: 12345,
    commissionBps: 1000,
    commissionPaise: 1235,
    status: "RESERVED",
  });
  await db.deal.update({ where: { id: deal.id }, data: { pricePaise: 10000 } });
  expect(await getBooking(actor, a.id)).toEqual(a);
  await expect(reserve(actor, key, { slotId: slot.id })).rejects.toMatchObject({
    code: "KEY_REUSED",
  });
  await expect(cancel(randomUUID(), randomUUID(), a.id)).rejects.toMatchObject({
    status: 404,
  });
  const cancelKey = randomUUID();
  const both = await Promise.all([
    cancel(actor, cancelKey, a.id),
    cancel(actor, cancelKey, a.id),
  ]);
  expect(both[0]).toEqual(both[1]);
  expect(both[0].status).toBe("CANCELLED");
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
  ).toBe("AVAILABLE");
  expect(
    (await db.deal.findUniqueOrThrow({ where: { id: deal.id } })).status,
  ).toBe("ACTIVE");
  expect(await db.auditLog.count({ where: { target: a.id } })).toBe(3);
  expect(
    await db.bookingStatusHistory.count({ where: { bookingId: a.id } }),
  ).toBe(3);
});
test("rejects changed prices, unavailable deals, blocked slots and suspended businesses", async () => {
  const slot = await fixture.slot();
  await expect(
    reserve(actor, randomUUID(), { slotId: slot.id, expectedPricePaise: 1 }),
  ).rejects.toMatchObject({ code: "PRICE_CHANGED" });
  const deal = await db.deal.create({
    data: {
      slotId: slot.id,
      pricePaise: 100,
      originalPaise: 200,
      status: "ACTIVE",
      cutoffAt: new Date(0),
    },
  });
  await expect(
    reserve(actor, randomUUID(), { slotId: slot.id, dealId: deal.id }),
  ).rejects.toMatchObject({ code: "DEAL_UNAVAILABLE" });
  await db.slot.update({ where: { id: slot.id }, data: { status: "BLOCKED" } });
  await expect(
    reserve(actor, randomUUID(), { slotId: slot.id }),
  ).rejects.toMatchObject({ code: "SLOT_UNAVAILABLE" });
  const next = await fixture.slot();
  await db.business.update({
    where: { id: fixture.business.id },
    data: { status: "SUSPENDED" },
  });
  try {
    await expect(
      reserve(actor, randomUUID(), { slotId: next.id }),
    ).rejects.toMatchObject({ code: "SLOT_UNAVAILABLE" });
  } finally {
    await db.business.update({
      where: { id: fixture.business.id },
      data: { status: "APPROVED" },
    });
  }
  expect(
    await db.booking.count({ where: { slotId: { in: [slot.id, next.id] } } }),
  ).toBe(0);
});
test("recovers an abandoned payment-pending reservation in a fresh Node process", async () => {
  const slot = await fixture.slot(),
    key = randomUUID();
  const deal = await db.deal.create({
    data: {
      slotId: slot.id,
      pricePaise: 100,
      originalPaise: 200,
      status: "ACTIVE",
      cutoffAt: slot.startsAt,
    },
  });
  const held = await reserve(actor, key, { slotId: slot.id, dealId: deal.id });
  await db.booking.update({
    where: { id: held.id },
    data: {
      status: "PAYMENT_PENDING",
      expiresAt: new Date(0),
      payments: {
        create: {
          amountPaise: 100,
          status: "PENDING",
          reference: randomUUID(),
        },
      },
    },
  });
  await db.deal.update({
    where: { id: deal.id },
    data: { cutoffAt: new Date(0) },
  });
  await promisify(execFile)(process.execPath, [
    "--import",
    "tsx",
    "scripts/expire-bookings.ts",
  ]);
  expect((await getBooking(actor, held.id)).status).toBe("EXPIRED");
  expect(
    (await db.payment.findFirstOrThrow({ where: { bookingId: held.id } }))
      .status,
  ).toBe("FAILED");
  expect(
    (await db.deal.findUniqueOrThrow({ where: { id: deal.id } })).status,
  ).toBe("EXPIRED");
  const next = await reserve(actor, randomUUID(), { slotId: slot.id });
  expect(next.id).not.toBe(held.id);
  expect(next.pricePaise).toBe(19995);
  await cancel(actor, randomUUID(), held.id);
  await reconcileExpired();
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
  ).toBe("HELD");
  expect(
    await db.bookingStatusHistory.count({
      where: { bookingId: held.id, status: "EXPIRED" },
    }),
  ).toBe(1);
});
test("reclaims overdue inventory on demand and enforces configurable hold duration", async () => {
  const slot = await fixture.slot(),
    held = await reserve(actor, randomUUID(), { slotId: slot.id });
  await db.booking.update({
    where: { id: held.id },
    data: { expiresAt: new Date(0) },
  });
  const prior = process.env.BOOKING_HOLD_MINUTES;
  process.env.BOOKING_HOLD_MINUTES = "2";
  try {
    const next = await reserve(actor, randomUUID(), { slotId: slot.id });
    const row = await db.booking.findUniqueOrThrow({ where: { id: next.id } });
    expect(+row.expiresAt! - +row.createdAt).toBe(120000);
    expect((await getBooking(actor, held.id)).status).toBe("EXPIRED");
  } finally {
    if (prior === undefined) delete process.env.BOOKING_HOLD_MINUTES;
    else process.env.BOOKING_HOLD_MINUTES = prior;
  }
});
test("confirmed cancellations respect the deadline and persist a single refund intent for a settled payment", async () => {
  const slot = await fixture.slot(),
    hold = await reserve(actor, randomUUID(), { slotId: slot.id });
  await db.$transaction([
    db.booking.update({
      where: { id: hold.id },
      data: {
        status: "CONFIRMED",
        payments: {
          create: {
            amountPaise: hold.pricePaise,
            status: "SUCCEEDED",
            reference: randomUUID(),
          },
        },
      },
    }),
    db.slot.update({ where: { id: slot.id }, data: { status: "BOOKED" } }),
  ]);
  const prior = process.env.BOOKING_CANCEL_LEAD_MINUTES;
  process.env.BOOKING_CANCEL_LEAD_MINUTES = "20000";
  try {
    await expect(cancel(actor, randomUUID(), hold.id)).rejects.toMatchObject({
      code: "CANCELLATION_CLOSED",
    });
  } finally {
    if (prior === undefined) delete process.env.BOOKING_CANCEL_LEAD_MINUTES;
    else process.env.BOOKING_CANCEL_LEAD_MINUTES = prior;
  }
  await reconcileExpired();
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
  ).toBe("BOOKED");
  expect((await cancel(actor, randomUUID(), hold.id)).status).toBe(
    "REFUND_PENDING",
  );
  await cancel(actor, randomUUID(), hold.id);
  expect(
    await db.bookingStatusHistory.count({
      where: { bookingId: hold.id, status: "REFUND_PENDING" },
    }),
  ).toBe(1);
});
test("an interrupted Redis connection fails closed and the same request can retry after reconnect", async () => {
  const slot = await fixture.slot(),
    key = randomUUID();
  await redis().ping();
  redis().disconnect();
  await expect.poll(() => redis().status).toBe("end");
  try {
    await expect(
      reserve(actor, key, { slotId: slot.id }),
    ).rejects.toMatchObject({ status: 503 });
    expect(await db.booking.count({ where: { slotId: slot.id } })).toBe(0);
  } finally {
    await redis().connect();
  }
  expect((await reserve(actor, key, { slotId: slot.id })).status).toBe(
    "RESERVED",
  );
});
test("a database failure after writes rolls back the booking, slot, outbox, audit and receipt", async () => {
  const slot = await fixture.slot(),
    key = randomUUID();
  const auditCount = await db.auditLog.count({
    where: { businessId: fixture.business.id },
  });
  // Fail only this fixture's receipt insert, the last statement before commit.
  const constraint = "fixture_" + key.replaceAll("-", "");
  await db.$executeRawUnsafe(
    `ALTER TABLE "IdempotencyRecord" ADD CONSTRAINT "${constraint}" CHECK (key <> '${key}') NOT VALID`,
  );
  try {
    await expect(reserve(actor, key, { slotId: slot.id })).rejects.toThrow();
    expect(await db.booking.count({ where: { slotId: slot.id } })).toBe(0);
    expect(
      (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
    ).toBe("AVAILABLE");
    expect(
      await db.outboxEvent.count({
        where: { payload: { path: ["slotId"], equals: slot.id } },
      }),
    ).toBe(0);
    expect(
      await db.idempotencyRecord.count({ where: { actorId: actor, key } }),
    ).toBe(0);
    expect(
      await db.auditLog.count({ where: { businessId: fixture.business.id } }),
    ).toBe(auditCount);
    expect(await redis().get("slotswap:reserve:" + slot.id)).toBeNull();
  } finally {
    await db.$executeRawUnsafe(
      `ALTER TABLE "IdempotencyRecord" DROP CONSTRAINT "${constraint}"`,
    );
  }
  expect((await reserve(actor, key, { slotId: slot.id })).status).toBe(
    "RESERVED",
  );
});
test("a stale lease owner cannot delete the successor's lock", async () => {
  const slot = await fixture.slot(),
    lock = "slotswap:reserve:" + slot.id;
  let pending: ReturnType<typeof reserve> | undefined;
  await db.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM "Slot" WHERE id=${slot.id}::uuid FOR UPDATE`;
    pending = reserve(actor, randomUUID(), { slotId: slot.id });
    await expect.poll(() => redis().get(lock)).not.toBeNull();
    await redis().pexpire(lock, 5);
    await delay(20);
    expect(await redis().set(lock, "successor", "PX", 5000, "NX")).toBe("OK");
  });
  expect((await pending)?.status).toBe("RESERVED");
  expect(await redis().get(lock)).toBe("successor");
});

test("database exclusivity survives an incorrect legacy availability flag", async () => {
  const slot = await fixture.slot();
  const winner = await reserve(actor, randomUUID(), { slotId: slot.id });
  await db.slot.update({
    where: { id: slot.id },
    data: { status: "AVAILABLE" },
  });
  try {
    await expect(
      reserve(actor, randomUUID(), { slotId: slot.id }),
    ).rejects.toMatchObject({ status: 409, code: "SLOT_UNAVAILABLE" });
    expect(await db.booking.count({ where: { slotId: slot.id } })).toBe(1);
    expect((await getBooking(actor, winner.id)).status).toBe("RESERVED");
  } finally {
    await db.slot.update({ where: { id: slot.id }, data: { status: "HELD" } });
  }
});
test("a near-start hold expires by the appointment start and a late request cannot book the past", async () => {
  const slot = await fixture.slot(),
    startsAt = new Date(Date.now() + 1500);
  await db.slot.update({
    where: { id: slot.id },
    data: { startsAt, endsAt: new Date(+startsAt + 1800000) },
  });
  const hold = await reserve(actor, randomUUID(), { slotId: slot.id });
  expect(hold.expiresAt).toBe(startsAt.toISOString());
  await expect
    .poll(async () => (await getBooking(actor, hold.id)).status, {
      timeout: 5000,
    })
    .toBe("EXPIRED");
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
  ).toBe("AVAILABLE");
  await expect(
    reserve(actor, randomUUID(), { slotId: slot.id }),
  ).rejects.toMatchObject({ status: 409 });
});
test("the adapter reads actual UTC instants and deterministic demo intervals retain their scheduled local hours", async () => {
  const [{ zone, epoch, instant }] = await db.$queryRaw<
    { zone: string; epoch: number; instant: Date }[]
  >`SELECT current_setting('TimeZone') as zone,extract(epoch FROM statement_timestamp())::float8 AS epoch, statement_timestamp() AS instant`;
  expect(zone).toBe("UTC");
  expect(Math.abs(+instant - epoch * 1000)).toBeLessThan(2);
  const seed = await db.slot.findFirstOrThrow({
    where: {
      resource: { branch: { business: { name: "Cobalt Sports courts" } } },
    },
    orderBy: { startsAt: "asc" },
  });
  const localHour = Number(
    new Intl.DateTimeFormat("en-GB", {
      timeZone: "Asia/Kolkata",
      hour: "2-digit",
      hourCycle: "h23",
    }).format(seed.startsAt),
  );
  expect(localHour).toBeGreaterThanOrEqual(9);
  expect(localHour).toBeLessThan(18);
});
