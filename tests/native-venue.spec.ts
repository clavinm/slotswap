import { test, expect } from "@playwright/test";
import { database } from "@slotswap/database";
import { inventory } from "../packages/domain/tests/fixture";
import { requireTestServices } from "../packages/database/tests/local-target";

requireTestServices();
const db = database();
const dateKey = (date: Date) =>
  new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Kolkata",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(date);
const endpoint = (id: string) => `/api/marketplace/venues/${id}`;
test.afterAll(() => db.$disconnect());

test("public venue routes scope branch, catalogue, reviews and slots to a published venue", async ({
  request,
}) => {
  const venue = await inventory();
  const foreign = await inventory();
  const available = await venue.slot();
  const held = await venue.slot();
  const booked = await venue.slot();
  const blocked = await venue.slot();
  const retired = await venue.slot();
  await Promise.all([
    db.slot.update({ where: { id: held.id }, data: { status: "HELD" } }),
    db.slot.update({ where: { id: booked.id }, data: { status: "BOOKED" } }),
    db.slot.update({ where: { id: blocked.id }, data: { status: "BLOCKED" } }),
    db.slot.update({
      where: { id: retired.id },
      data: { status: "BLOCKED", retiredAt: new Date() },
    }),
    db.deal.create({
      data: {
        slotId: available.id,
        status: "ACTIVE",
        originalPaise: 19995,
        pricePaise: 14995,
        cutoffAt: available.startsAt,
      },
    }),
  ]);
  const day = dateKey(available.startsAt);
  const path = endpoint(venue.business.id);
  const result = await request.get(path, {
    params: { branch: venue.branch.id, slot: available.id },
  });
  expect(result.status()).toBe(200);
  expect(result.headers()["cache-control"]).toBe("no-store");
  expect(await result.json()).toMatchObject({
    name: venue.business.name,
    preferredDate: day,
    branch: { id: venue.branch.id, timezone: "Asia/Kolkata" },
    services: [{ id: venue.service.id }],
    resources: [{ id: venue.resource.id }],
    rating: null,
    reviews: [],
  });
  const query = { branch: venue.branch.id, date: day };
  const availability = await request.get(path + "/availability", {
    params: query,
  });
  expect(availability.status()).toBe(200);
  expect(availability.headers()["cache-control"]).toBe("no-store");
  const page = await availability.json();
  expect(page.date).toBe(day);
  const offer = page.items.find(
    (slot: { id: string }) => slot.id === available.id,
  );
  expect(offer).toMatchObject({
    status: "AVAILABLE",
    quote: { price: 14995, original: 19995, discount: 25 },
  });
  const marketplace = await request.get("/api/marketplace", {
    params: { q: venue.business.name },
  });
  expect((await marketplace.json()).items).toContainEqual(
    expect.objectContaining({
      id: available.id,
      price: offer.quote.price,
      dealId: offer.quote.dealId,
    }),
  );
  for (const slot of [held, booked, blocked].filter(
    (slot) => dateKey(slot.startsAt) === day,
  )) {
    expect(page.items).toContainEqual(
      expect.objectContaining({ id: slot.id, quote: null }),
    );
  }
  expect(JSON.stringify(page)).not.toMatch(
    /customerId|bookingId|expiresAt|sourceBookingId/,
  );
  expect(page.items).not.toContainEqual(
    expect.objectContaining({ id: retired.id }),
  );
  expect(
    (
      await request.get(path, { params: { branch: foreign.branch.id } })
    ).status(),
  ).toBe(404);
  expect(
    (
      await request.get(path + "/availability", {
        params: { ...query, branch: foreign.branch.id },
      })
    ).status(),
  ).toBe(404);
  const empty = await request.get(path + "/availability", {
    params: { ...query, resource: foreign.resource.id },
  });
  expect((await empty.json()).items).toEqual([]);
  for (const bad of [
    { ...query, date: "2026-02-30" },
    { ...query, date: "2000-01-01" },
    { ...query, page: "101" },
  ]) {
    expect(
      (await request.get(path + "/availability", { params: bad })).status(),
    ).toBe(400);
  }
  await db.business.update({
    where: { id: venue.business.id },
    data: { status: "PENDING" },
  });
  expect((await request.get(path)).status()).toBe(404);
  expect(
    (await request.get(path + "/availability", { params: query })).status(),
  ).toBe(404);
});

test("one branch-local day is bounded and paged with stable ordering", async ({
  request,
}) => {
  const venue = await inventory();
  const start = new Date(
    dateKey(new Date(Date.now() + 2 * 86400000)) + "T00:00:00+05:30",
  );
  const at = (minute: number) => new Date(+start + minute * 60000);
  const rows = Array.from({ length: 54 }, (_, index) => index * 15 - 15);
  rows.push(1440);
  await db.slot.createMany({
    data: rows.map((minute) => ({
      branchId: venue.branch.id,
      resourceId: venue.resource.id,
      serviceId: venue.service.id,
      startsAt: at(minute),
      endsAt: at(minute + 15),
    })),
  });
  const path = endpoint(venue.business.id) + "/availability";
  const params = {
    branch: venue.branch.id,
    date: dateKey(start),
    service: venue.service.id,
  };
  const first = await (await request.get(path, { params })).json();
  const second = await (
    await request.get(path, { params: { ...params, page: 2 } })
  ).json();
  expect(first.items).toHaveLength(48);
  expect(first.nextPage).toBe(2);
  expect(second.items).toHaveLength(5);
  expect(second.nextPage).toBeNull();
  const times = [...first.items, ...second.items].map((item) => item.startsAt);
  expect(times).toEqual(
    rows.slice(1, -1).map((time) => at(time).toISOString()),
  );
});
