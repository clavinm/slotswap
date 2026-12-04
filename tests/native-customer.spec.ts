import { expect, test } from "@playwright/test";
import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { processEvent } from "@slotswap/domain/notifications";
import { requireTestServices } from "../packages/database/tests/local-target";
import { inventory } from "../packages/domain/tests/fixture";
import { login } from "./support/login";

requireTestServices();
const db = database();
const origin = "http://127.0.0.1:3478";
const headers = (key = randomUUID()) => ({ origin, "Idempotency-Key": key });
test.afterAll(() => db.$disconnect());

test("native history and saved venue reads are private, paged and current", async ({
  page,
  request,
  browser,
}) => {
  const actor = await login(page.context());
  const other = await browser.newContext({ baseURL: origin });
  try {
    const stranger = await login(other);
    const f = await inventory();
    const first = await f.slot();
    const reserved = await page.request.post("/api/bookings/reserve", {
      headers: headers(),
      data: { slotId: first.id, expectedPricePaise: 19995 },
    });
    expect(reserved.status()).toBe(200);
    const { id } = await reserved.json();
    const get = (path: string) => page.request.get(path);
    for (const path of [
      "/api/bookings",
      "/api/favourites",
      "/api/notifications",
      "/api/waitlists",
    ]) {
      expect((await request.get(path)).status()).toBe(401);
      const answer = await other.request.get(path);
      expect(answer.headers()["cache-control"]).toBe("private, no-store");
      expect((await answer.json()).items).toEqual([]);
    }
    expect((await get("/api/bookings?page=-1")).status()).toBe(400);
    expect(await (await get("/api/bookings")).json()).toMatchObject({
      items: [
        {
          id,
          businessId: f.business.id,
          branchId: f.branch.id,
          status: "RESERVED",
          pricePaise: 19995,
        },
      ],
      nextPage: null,
    });
    expect(
      (
        await page.request.post(`/api/bookings/${id}/cancel`, {
          headers: headers(),
          data: {},
        })
      ).status(),
    ).toBe(200);
    expect((await (await get("/api/bookings")).json()).items).toEqual([]);
    expect(
      (await (await get("/api/bookings?history=cancelled")).json()).items,
    ).toMatchObject([
      {
        id,
        status: "CANCELLED",
        timeline: expect.arrayContaining([
          expect.objectContaining({
            status: "RESERVED",
            at: expect.any(String),
          }),
          expect.objectContaining({
            status: "CANCELLED",
            at: expect.any(String),
          }),
        ]),
      },
    ]);
    const held = await f.slot();
    const second = await page.request.post("/api/bookings/reserve", {
      headers: headers(),
      data: { slotId: held.id, expectedPricePaise: 19995 },
    });
    expect(second.status()).toBe(200);
    const { id: expired } = await second.json();
    await db.booking.update({
      where: { id: expired },
      data: { expiresAt: new Date(Date.now() - 1000) },
    });
    expect((await (await get("/api/bookings")).json()).items).toEqual([]);
    expect(
      (await (await get("/api/bookings?history=cancelled")).json()).items,
    ).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ id: expired, status: "EXPIRED" }),
      ]),
    );

    const slots = [];
    for (let n = 0; n < 13; n++) slots.push(await f.slot());
    const ended = new Date(Date.now() - 45 * 60000);
    for (const [n, slot] of slots.entries()) {
      const start = new Date(+ended - n * 3600000);
      await db.slot.update({
        where: { id: slot.id },
        data: {
          startsAt: start,
          endsAt: new Date(+start + 30 * 60000),
          status: "BOOKED",
        },
      });
    }
    await db.booking.createMany({
      data: slots.map((slot, n) => ({
        customerId: actor.id,
        slotId: slot.id,
        status: n === 0 ? "CONFIRMED" : "COMPLETED",
        pricePaise: 50000,
        commissionPaise: 5000,
        commissionBps: 1000,
      })),
    });
    const completed = await (
      await get("/api/bookings?history=completed")
    ).json();
    const last = await (
      await get("/api/bookings?history=completed&page=2")
    ).json();
    expect(completed.items).toHaveLength(12);
    expect(completed.nextPage).toBe(2);
    expect(last.items).toHaveLength(1);
    expect(last.nextPage).toBeNull();
    expect(
      new Set([...completed.items, ...last.items].map((item) => item.id)).size,
    ).toBe(13);

    const saved = await page.request.post("/api/favourites", {
      headers: headers(),
      data: { businessId: f.business.id, saved: true },
    });
    expect(saved.status()).toBe(200);
    expect((await (await get("/api/favourites")).json()).items).toMatchObject([
      {
        id: f.business.id,
        name: f.business.name,
        branchId: f.branch.id,
      },
    ]);
    expect(
      await (await get(`/api/favourites?ids=${f.business.id}`)).json(),
    ).toEqual({ ids: [f.business.id] });
    expect(
      await (
        await other.request.get(`/api/favourites?ids=${f.business.id}`)
      ).json(),
    ).toEqual({ ids: [] });
    await db.user.update({
      where: { id: stranger.id },
      data: { role: "ADMIN" },
    });
    expect((await other.request.get("/api/bookings")).status()).toBe(403);

    expect(
      (
        await page.request.post("/api/favourites", {
          headers: headers(),
          data: { businessId: f.business.id, saved: false },
        })
      ).status(),
    ).toBe(200);
    expect((await (await get("/api/favourites")).json()).items).toEqual([]);
    expect(
      (
        await page.request.post("/api/account", {
          headers: headers(),
          data: { name: "Updated customer" },
        })
      ).status(),
    ).toBe(200);
    expect(await (await get("/api/auth/get-session")).json()).toMatchObject({
      user: { name: "Updated customer" },
    });
  } finally {
    await other.close();
  }
});

test("Slot Alerts update atomically and show matching live quotes and scoped inbox actions", async ({
  page,
  browser,
}) => {
  const actor = await login(page.context());
  const other = await browser.newContext({ baseURL: origin });
  try {
    const stranger = await login(other);
    const f = await inventory();
    const slot = await f.slot();
    await db.deal.create({
      data: {
        slotId: slot.id,
        originalPaise: 19995,
        pricePaise: 14995,
        cutoffAt: slot.startsAt,
        status: "ACTIVE",
      },
    });
    const criteria = {
      categoryId: f.service.categoryId,
      businessId: f.business.id,
      resourceId: f.resource.id,
      locality: "kadri",
      startsAt: slot.startsAt.toISOString(),
      endsAt: slot.endsAt.toISOString(),
      maxPricePaise: 14994,
      channels: ["in_app"],
    };
    const venues = await page.request.get("/api/waitlists", {
      params: {
        view: "venues",
        categoryId: criteria.categoryId,
        locality: "Kadri",
        q: f.business.name,
      },
    });
    expect((await venues.json()).items).toEqual([
      { id: f.business.id, name: f.business.name },
    ]);
    const post = (
      data: object,
      key?: `${string}-${string}-${string}-${string}-${string}`,
    ) => page.request.post("/api/waitlists", { data, headers: headers(key) });
    const matches = async () =>
      (await (await page.request.get("/api/waitlists?view=matches")).json())
        .items;
    const join = await post({ action: "join", ...criteria });
    expect(join.status()).toBe(200);
    const { id } = await join.json();
    expect(await matches()).toEqual([]);
    const edit = { ...criteria, maxPricePaise: 14995, id, action: "edit" };
    expect(
      (
        await other.request.post("/api/waitlists", {
          data: edit,
          headers: headers(),
        })
      ).status(),
    ).toBe(404);
    const key = randomUUID();
    expect((await post(edit, key)).status()).toBe(200);
    expect((await post(edit, key)).status()).toBe(200);
    expect(await db.waitlist.count({ where: { userId: actor.id } })).toBe(1);
    expect(await matches()).toMatchObject([{ id: slot.id, pricePaise: 14995 }]);
    expect(
      (await (await other.request.get("/api/waitlists?view=matches")).json())
        .items,
    ).toEqual([]);
    const joinEvents = await db.outboxEvent.findMany({
      where: {
        kind: "waitlist.joined",
        payload: { path: ["waitlistId"], equals: id },
      },
    });
    expect(joinEvents).toHaveLength(2);
    for (const event of joinEvents) await processEvent(event.id);
    const inbox = await (await page.request.get("/api/notifications")).json();
    expect(inbox.items).toMatchObject([
      {
        kind: "waitlist.match",
        readAt: null,
        href: `/marketplace/${f.business.id}?branch=${f.branch.id}&slot=${slot.id}`,
      },
    ]);
    expect(inbox).toMatchObject({ unreadCount: 1, channels: ["in_app"] });
    expect(inbox.items[0]).not.toHaveProperty("dedupeKey");
    const unrelated = await db.notification.create({
      data: {
        userId: stranger.id,
        kind: "appointment.reminder",
        message: "Private appointment",
        dedupeKey: randomUUID(),
        inApp: true,
      },
    });
    const deliveryOnly = await db.notification.create({
      data: {
        userId: actor.id,
        kind: "appointment.reminder",
        message: "Simulated channel only",
        dedupeKey: randomUUID(),
        inApp: false,
      },
    });
    expect(
      (
        await page.request.post("/api/notifications", {
          data: { action: "read", id: unrelated.id },
          headers: headers(),
        })
      ).status(),
    ).toBe(404);
    expect(
      (
        await page.request.post("/api/notifications", {
          data: { action: "readAll" },
          headers: headers(),
        })
      ).status(),
    ).toBe(200);
    expect(
      (await (await page.request.get("/api/notifications")).json()).unreadCount,
    ).toBe(0);
    expect(
      (
        await db.notification.findUniqueOrThrow({
          where: { id: deliveryOnly.id },
        })
      ).readAt,
    ).toBeNull();
    expect(
      (await (await other.request.get("/api/notifications")).json())
        .unreadCount,
    ).toBe(1);
    expect(
      (
        await page.request.post("/api/notifications", {
          data: { action: "preferences", channels: ["in_app", "email"] },
          headers: headers(),
        })
      ).status(),
    ).toBe(200);
    expect(
      (await (await page.request.get("/api/notifications")).json()).channels,
    ).toEqual(["in_app", "email"]);
    await db.slot.update({
      where: { id: slot.id },
      data: { status: "BLOCKED" },
    });
    expect(await matches()).toEqual([]);
    expect((await post({ action: "leave", id })).status()).toBe(200);
    expect(
      (await (await page.request.get("/api/waitlists")).json()).items,
    ).toEqual([]);
  } finally {
    await other.close();
  }
});
