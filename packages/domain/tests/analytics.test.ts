import { afterAll, expect, test } from "vitest";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { inventory } from "./fixture";
import { requireTestServices } from "../../database/tests/local-target";
import {
  reportRange,
  analytics,
} from "../../../apps/web/src/server/reports/analytics";
import { reserve } from "../bookings";
import { redis } from "../redis";
import type { BookingStatus, SlotStatus } from "@prisma/client";
requireTestServices();
const db = database();
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});
test("financial statements reconcile per tenant, category and local appointment day without multiplying refunds or occupancy", async () => {
  const f = await inventory(),
    other = await inventory(),
    from = "2041-05-03",
    to = "2041-05-04";
  const owner = await db.user.create({
    data: {
      email: randomUUID() + "@example.test",
      name: "Analyst",
      role: "OWNER",
      memberships: { create: { businessId: f.business.id } },
    },
  });
  const admin = { id: randomUUID(), role: "ADMIN" as const };
  const platformBefore = await analytics(admin, null, { from, to });
  async function slot(
    fixture: typeof f,
    at: string,
    status: SlotStatus,
    retired = false,
  ) {
    return db.slot.create({
      data: {
        branchId: fixture.branch.id,
        resourceId: fixture.resource.id,
        serviceId: fixture.service.id,
        startsAt: new Date(at),
        endsAt: new Date(Date.parse(at) + 30 * 60000),
        status,
        retiredAt: retired ? new Date() : null,
      },
    });
  }
  async function booking(
    slotId: string,
    status: BookingStatus,
    amount: number,
    dealId?: string,
  ) {
    return db.booking.create({
      data: {
        customerId: owner.id,
        slotId,
        status,
        dealId,
        pricePaise: amount,
        commissionBps: 1000,
        commissionPaise: amount / 10,
      },
    });
  }
  async function paid(
    id: string,
    amount: number,
    status: "SUCCEEDED" | "PARTIALLY_REFUNDED",
  ) {
    await db.commission.create({
      data: { bookingId: id, rateBps: 1000, amountPaise: amount / 10 },
    });
    return db.payment.create({
      data: {
        bookingId: id,
        amountPaise: amount,
        status,
        reference: randomUUID(),
      },
    });
  }
  const first = await slot(f, "2041-05-03T18:29:00Z", "BOOKED");
  const source = await booking(first.id, "CANCELLED", 95000);
  const deal = await db.deal.create({
    data: {
      slotId: first.id,
      sourceBookingId: source.id,
      originalPaise: 95000,
      pricePaise: 90000,
      status: "SOLD",
      cutoffAt: first.startsAt,
    },
  });
  const complete = await booking(first.id, "COMPLETED", 90000, deal.id);
  await paid(complete.id, 90000, "SUCCEEDED");
  const one = await analytics(owner, f.business.id, { from, to: from });
  expect(one.total).toMatchObject({
    gmv: 90000,
    commission: 9000,
    earnings: 81000,
    recovered: 90000,
    completed: 90000,
    confirmed: 0,
    completedBookings: 1,
    refunds: 0,
    average: 90000,
    cancellations: 1,
    slots: 1,
    occupied: 1,
    occupancy: 100,
    conversion: 100,
  });
  const next = await slot(f, "2041-05-03T19:00:00Z", "AVAILABLE"),
    partial = await booking(next.id, "REFUNDED", 100000);
  await db.bookingStatusHistory.create({
    data: { bookingId: partial.id, status: "CANCELLED" },
  });
  const pay = await paid(partial.id, 100000, "PARTIALLY_REFUNDED");
  await db.refund.createMany({
    data: [
      { status: "SUCCEEDED", amountPaise: 25000 },
      { status: "FAILED", amountPaise: 1000 },
    ].map((r) => ({ ...r, reference: randomUUID(), paymentId: pay.id })),
  });
  const reserved = await slot(f, "2041-05-04T05:00:00Z", "BOOKED"),
    confirmed = await booking(reserved.id, "CONFIRMED", 20000);
  await paid(confirmed.id, 20000, "SUCCEEDED");
  const free = await slot(f, "2041-05-04T06:00:00Z", "AVAILABLE"),
    expired = await booking(free.id, "EXPIRED", 30000);
  await db.payment.create({
    data: {
      bookingId: expired.id,
      amountPaise: 30000,
      status: "FAILED",
      reference: randomUUID(),
    },
  });
  await slot(f, "2041-05-04T07:00:00Z", "BLOCKED");
  await slot(f, "2041-05-04T09:00:00Z", "BLOCKED", true);
  const foreign = await slot(other, "2041-05-04T10:00:00Z", "BOOKED");
  await paid(
    (await booking(foreign.id, "COMPLETED", 40000)).id,
    40000,
    "SUCCEEDED",
  );
  const report = await analytics(owner, f.business.id, { from, to });
  expect(report.total).toMatchObject({
    gmv: 210000,
    refunds: 25000,
    commission: 18500,
    earnings: 166500,
    recovered: 90000,
    average: 70000,
    cancellations: 2,
    slots: 4,
    occupied: 2,
    occupancy: 50,
    expiredBookings: 1,
    failedPayments: 1,
    confirmed: 20000,
    completed: 90000,
  });
  expect(report.daily[1]).toMatchObject({ day: to, occupancy: 33.3 });
  expect(report.categories).toHaveLength(1);
  expect(report.categories[0].earnings).toBe(report.total.earnings);
  const platform = await analytics(admin, null, { from, to });
  expect(platform.total.gmv - platformBefore.total.gmv).toBe(250000);
  await expect(
    analytics(owner, other.business.id, { from, to }),
  ).rejects.toMatchObject({ status: 404 });
  await expect(analytics(owner, null, { from, to })).rejects.toMatchObject({
    status: 403,
  });
  expect(() => reportRange(to, from)).toThrow();
  expect(() => reportRange("2040-01-01", to)).toThrow();
});
test("commission edits affect future holds and preserve a zero rate and prior snapshots", async () => {
  const previous = await db.platformSettings.findUnique({ where: { id: 1 } });
  const f = await inventory();
  const customer = await db.user.create({
    data: { name: "Fees", email: randomUUID() + "@example.test" },
  });
  const rate = (commissionBps: number) =>
    db.platformSettings.upsert({
      where: { id: 1 },
      update: { commissionBps },
      create: { id: 1, commissionBps },
    });
  try {
    await rate(1000);
    const first = await reserve(customer.id, randomUUID(), {
      slotId: (await f.slot()).id,
    });
    await rate(0);
    const second = await reserve(customer.id, randomUUID(), {
      slotId: (await f.slot()).id,
    });
    expect(second.commissionPaise).toBe(0);
    expect(
      (await db.booking.findUniqueOrThrow({ where: { id: first.id } }))
        .commissionBps,
    ).toBe(1000);
  } finally {
    if (previous) await rate(previous.commissionBps);
    else await db.platformSettings.deleteMany({ where: { id: 1 } });
  }
});
