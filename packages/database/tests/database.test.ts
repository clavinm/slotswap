import { beforeAll, afterAll, test, expect } from "vitest";
import { randomUUID } from "node:crypto";
import { database } from "../index";
import { seed } from "../seed";
import { requireTestServices } from "./local-target";
import { auth } from "../../../apps/web/src/server/auth";
import { redis } from "../../../apps/web/src/server/redis";
requireTestServices();
const db = database();
const now = new Date();
const count = async () =>
  Promise.all([
    db.business.count(),
    db.businessBranch.count(),
    db.slot.count({ where: { startsAt: { gt: now }, status: "AVAILABLE" } }),
    db.deal.count({ where: { status: "ACTIVE", cutoffAt: { gt: now } } }),
    db.booking.count({ where: { slot: { endsAt: { lt: now } } } }),
  ]);
beforeAll(async () => {
  await seed(now);
}, 90000);
afterAll(async () => {
  await db.$disconnect();
  redis().disconnect();
});

test("repeatable relative-date fixtures meet all inventory and history thresholds", async () => {
  const first = await count();
  await seed(now);
  expect(await count()).toEqual(first);
  [20, 40, 150, 40, 50].forEach((minimum, i) =>
    expect(first[i]).toBeGreaterThanOrEqual(minimum),
  );
  expect(await db.category.count()).toBeGreaterThanOrEqual(3);
  for (const status of ["EXPIRED", "CANCELLED", "COMPLETED"] as const)
    expect(await db.booking.count({ where: { status } })).toBeGreaterThan(0);
  for (const n of await Promise.all([
    db.payment.count(),
    db.review.count(),
    db.commission.count(),
    db.waitlist.count(),
    db.notification.count(),
  ]))
    expect(n).toBeGreaterThan(0);
  expect(await redis().ping()).toBe("PONG");
}, 90000);

test("database rejects orphan and duplicate memberships", async () => {
  const member = await db.businessMembership.findFirstOrThrow();
  const fields = { businessId: member.businessId, userId: member.userId };
  await expect(
    db.businessMembership.create({ data: fields }),
  ).rejects.toMatchObject({ code: "P2002" });
  await expect(
    db.businessMembership.create({ data: { ...fields, userId: randomUUID() } }),
  ).rejects.toMatchObject({ code: "P2003" });
});

test("database enforces positive, non-overlapping intervals and same-branch service references", async () => {
  const slot = await db.slot.findFirstOrThrow({ where: { retiredAt: null } });
  const base = {
    branchId: slot.branchId,
    resourceId: slot.resourceId,
    serviceId: slot.serviceId,
    startsAt: new Date(+slot.startsAt + 60000),
    endsAt: slot.endsAt,
  };
  await expect(db.slot.create({ data: base })).rejects.toThrow(
    /exclusion|23P01/i,
  );
  await expect(
    db.slot.create({ data: { ...base, endsAt: slot.startsAt } }),
  ).rejects.toThrow();
  const service = await db.service.findFirstOrThrow({
    where: { branchId: { not: slot.branchId } },
  });
  await expect(
    db.slot.create({
      data: {
        ...base,
        serviceId: service.id,
        startsAt: new Date("2040-01-04T10:00Z"),
        endsAt: new Date("2040-01-04T11:00Z"),
      },
    }),
  ).rejects.toMatchObject({ code: "P2003" });
});

test("adjacent resource intervals are accepted, duplicate active holds rejected", async () => {
  const existing = await db.slot.findFirstOrThrow();
  const base = {
    branchId: existing.branchId,
    serviceId: existing.serviceId,
    resourceId: existing.resourceId,
  };
  const customer = await db.user.findUniqueOrThrow({
    where: { email: "customer@demo.slotswap.test" },
  });
  await expect(
    db.$transaction(async (tx) => {
      const slot = await tx.slot.create({
        data: {
          ...base,
          startsAt: new Date("2040-01-01T10:00Z"),
          endsAt: new Date("2040-01-01T11:00Z"),
        },
      });
      await tx.slot.create({
        data: {
          ...base,
          startsAt: slot.endsAt,
          endsAt: new Date("2040-01-01T12:00Z"),
        },
      });
      const fields = {
        slotId: slot.id,
        customerId: customer.id,
        status: "RESERVED" as const,
        expiresAt: new Date(Date.now() + 300000),
        pricePaise: 100,
        commissionPaise: 10,
        commissionBps: 1000,
      };
      await tx.booking.create({ data: fields });
      await tx.booking.create({ data: fields });
    }),
  ).rejects.toMatchObject({ code: "P2002" });
});

test.each(["customer", "owner", "admin"])(
  "development %s account authenticates with assigned role",
  async (role) => {
    const email = role + "@demo.slotswap.test";
    const result = await auth().api.signInEmail({
      body: { email, password: process.env.DEMO_PASSWORD! },
    });
    expect(result.user.role).toBe(role.toUpperCase());
    const account = await db.account.findFirstOrThrow({
      where: { userId: result.user.id },
    });
    expect(
      Boolean(
        account.password && account.password !== process.env.DEMO_PASSWORD,
      ),
    ).toBe(true);
  },
);
