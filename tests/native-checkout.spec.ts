import { expect, test } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { ticketToken } from "@slotswap/domain/payments";
import { requireTestServices } from "../packages/database/tests/local-target";
import { inventory } from "../packages/domain/tests/fixture";
import { login } from "./support/login";

requireTestServices();
const db = database();
const origin = "http://127.0.0.1:3478";
test.afterAll(() => db.$disconnect());

test("native checkout uses an owned frozen quote and issues the existing single-use ticket", async ({
  page,
  request,
  browser,
}) => {
  const customer = await login(page.context());
  const f = await inventory();
  const slot = await f.slot();
  const deal = await db.deal.create({
    data: {
      slotId: slot.id,
      originalPaise: 19995,
      pricePaise: 14995,
      cutoffAt: slot.startsAt,
      status: "ACTIVE",
    },
  });
  const key = randomUUID();
  const reserve = async (expectedPricePaise: number, id = key) =>
    page.request.post("/api/bookings/reserve", {
      data: { slotId: slot.id, dealId: deal.id, expectedPricePaise },
      headers: { origin, "Idempotency-Key": id },
    });
  const conflict = await reserve(5, randomUUID());
  expect(conflict.status()).toBe(409);
  expect((await conflict.json()).code).toBe("PRICE_CHANGED");
  const first = await reserve(14995);
  expect(first.status()).toBe(200);
  const { id } = await first.json();
  expect((await (await reserve(14995)).json()).id).toBe(id);
  const path = `/api/bookings/${id}/checkout`;
  expect((await request.get(path)).status()).toBe(401);
  const stranger = await browser.newContext({ baseURL: origin });
  try {
    await login(stranger);
    expect((await stranger.request.get(path)).status()).toBe(404);
  } finally {
    await stranger.close();
  }
  const receipt = await page.request.get(path);
  expect(receipt.headers()["cache-control"]).toBe("private, no-store");
  expect(await receipt.json()).toMatchObject({
    status: "RESERVED",
    pricePaise: 14995,
    originalPaise: 19995,
    feesPaise: 0,
    ticket: null,
    simulation: true,
  });
  const start = {
    action: "start",
    id,
    method: "Test UPI · PhonePe",
    terms: true,
    scenario: "duplicate",
    simulation: true,
  };
  const pay = () =>
    page.request.post("/api/payments/checkout", {
      data: start,
      headers: { origin },
    });
  const payments = await Promise.all([pay(), pay()]);
  expect(payments.map((response) => response.status())).toEqual([200, 200]);
  expect(
    (await payments[0].json()).reference ===
      (await payments[1].json()).reference,
  ).toBe(true);
  const paid = await (await page.request.get(path)).json();
  expect(paid).toMatchObject({
    status: "CONFIRMED",
    pricePaise: 14995,
    payment: { status: "SUCCEEDED", method: "Test UPI · PhonePe" },
  });
  expect(paid.ticket === ticketToken(id)).toBe(true);
  expect(paid).not.toHaveProperty("customerId");
  expect(paid).not.toHaveProperty("checkIn");
  expect(await db.payment.count({ where: { bookingId: id } })).toBe(1);
  const owner = await browser.newContext({ baseURL: origin });
  try {
    const person = await login(owner);
    await db.user.update({ where: { id: person.id }, data: { role: "OWNER" } });
    await db.businessMembership.create({
      data: { businessId: f.business.id, userId: person.id },
    });
    const now = Date.now();
    await db.slot.update({
      where: { id: slot.id },
      data: {
        startsAt: new Date(now + 10 * 60000),
        endsAt: new Date(now + 40 * 60000),
      },
    });
    const check = () =>
      owner.request.post("/api/payments/check-in", {
        data: { businessId: f.business.id, token: paid.ticket },
        headers: { origin },
      });
    expect((await check()).status()).toBe(200);
    expect((await check()).status()).toBe(409);
    expect(await (await page.request.get(path)).json()).toMatchObject({
      ticket: null,
      status: "COMPLETED",
    });
    expect(
      await db.booking.count({ where: { id, customerId: customer.id } }),
    ).toBe(1);
  } finally {
    await owner.close();
  }
});

test("native simulation reports pending, delayed, failed, cancelled and expired states", async ({
  page,
}) => {
  await login(page.context());
  const f = await inventory();
  const reserve = async () => {
    const slot = await f.slot();
    const res = await page.request.post("/api/bookings/reserve", {
      headers: { origin, "Idempotency-Key": randomUUID() },
      data: { slotId: slot.id },
    });
    expect(res.status()).toBe(200);
    return (await res.json()).id as string;
  };
  const status = async (id: string) =>
    await (await page.request.get(`/api/bookings/${id}/checkout`)).json();
  const payment = (id: string, fields: object) =>
    page.request.post("/api/payments/checkout", {
      headers: { origin },
      data: { id, simulation: true, ...fields },
    });
  for (const scenario of ["pending", "delayed", "failure"] as const) {
    const id = await reserve();
    expect(
      (
        await payment(id, {
          action: "start",
          scenario,
          terms: true,
          method: "Test card",
        })
      ).status(),
    ).toBe(200);
    if (scenario === "failure") {
      expect(await status(id)).toMatchObject({
        status: "CANCELLED",
        payment: { status: "FAILED" },
        ticket: null,
      });
    } else {
      expect(await status(id)).toMatchObject({
        status: "PAYMENT_PENDING",
        payment: { status: "PENDING", scenario },
        ticket: null,
      });
      if (scenario === "delayed")
        await db.payment.updateMany({
          where: { bookingId: id },
          data: { dueAt: new Date(Date.now() - 1000) },
        });
      expect(
        (
          await payment(id, {
            action: scenario === "pending" ? "complete" : "refresh",
          })
        ).status(),
      ).toBe(200);
      expect(await status(id)).toMatchObject({ status: "CONFIRMED" });
    }
  }
  const cancelled = await reserve();
  expect(
    (
      await page.request.post(`/api/bookings/${cancelled}/cancel`, {
        headers: { origin, "Idempotency-Key": randomUUID() },
        data: {},
      })
    ).status(),
  ).toBe(200);
  expect(await status(cancelled)).toMatchObject({
    status: "CANCELLED",
    ticket: null,
  });
  const expired = await reserve();
  await db.booking.update({
    where: { id: expired },
    data: { expiresAt: new Date(Date.now() - 1000) },
  });
  expect(await status(expired)).toMatchObject({
    status: "EXPIRED",
    ticket: null,
  });
  expect(
    (
      await payment(expired, {
        action: "start",
        terms: true,
        method: "Test card",
      })
    ).status(),
  ).toBe(409);
});
