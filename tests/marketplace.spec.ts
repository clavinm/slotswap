import { chooseOption } from "./support/picker";
import { test, expect, type BrowserContext } from "@playwright/test";
import { processEvent } from "@slotswap/domain/notifications";
import { database } from "@slotswap/database";
import { randomUUID } from "node:crypto";
import { auth } from "../apps/web/src/server/auth";
import { inventory } from "../packages/domain/tests/fixture";
import { requireTestServices } from "../packages/database/tests/local-target";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { setTimeout as delay } from "node:timers/promises";
import { resolve } from "node:path";
requireTestServices();
const origin = "http://127.0.0.1:3478",
  db = database();
let fixture: Awaited<ReturnType<typeof inventory>>,
  slotId: string,
  category: string,
  date: string;
const gallery = "https://example.test/facilities/court.webp";
async function signIn(ctx: BrowserContext) {
  const email = randomUUID() + "@example.test";
  const response = await auth().api.signUpEmail({
    asResponse: true,
    body: { email, name: "Market customer", password: randomUUID() },
  });
  expect(response.ok).toBe(true);
  await ctx.addCookies(
    response.headers.getSetCookie().map((header) => {
      const pair = header.split(";")[0],
        i = pair.indexOf("=");
      return {
        url: origin,
        name: pair.slice(0, i),
        value: pair.slice(i + 1),
        httpOnly: true,
      };
    }),
  );
  return db.user.findUniqueOrThrow({ where: { email } });
}
test.beforeAll(async () => {
  fixture = await inventory();
  category = (
    await db.category.findUniqueOrThrow({
      where: { id: fixture.service.categoryId },
    })
  ).name;
  await db.resource.update({
    where: { id: fixture.resource.id },
    data: { imageUrls: [gallery] },
  });
  const now = new Date();
  now.setUTCDate(now.getUTCDate() + 10);
  now.setUTCHours(19, 0, 0, 0);
  date = new Date(+now + 19800000).toISOString().slice(0, 10);
  for (let i = 0; i < 13; i++) {
    const startsAt = new Date(+now + i * 3600000),
      s = await db.slot.create({
        data: {
          resourceId: fixture.resource.id,
          serviceId: fixture.service.id,
          branchId: fixture.branch.id,
          startsAt,
          endsAt: new Date(+startsAt + 1800000),
        },
      });
    if (i === 0) {
      slotId = s.id;
      await db.deal.create({
        data: {
          slotId,
          cutoffAt: startsAt,
          pricePaise: 12500,
          originalPaise: 25000,
          status: "ACTIVE",
        },
      });
    }
    if (i === 1)
      await db.deal.create({
        data: {
          slotId: s.id,
          cutoffAt: new Date(0),
          pricePaise: 100,
          originalPaise: 25000,
          status: "ACTIVE",
        },
      });
  }
});
test.afterAll(() => db.$disconnect());
test("finds an opening by locality and venue words in either order", async ({
  request,
}) => {
  for (const q of [
    fixture.branch.locality + " " + fixture.business.name,
    fixture.business.name + " " + fixture.branch.locality,
  ]) {
    const response = await request.get("/api/marketplace", {
      params: { q, category },
    });
    expect(response.ok()).toBe(true);
    expect(
      (await response.json()).items.some(
        (item: { id: string }) => item.id === slotId,
      ),
    ).toBe(true);
  }
});
test("publishes the category catalog and branch-local evening openings", async ({
  request,
}) => {
  const catalog = await request.get("/api/marketplace/categories");
  expect(catalog.status()).toBe(200);
  expect(catalog.headers()["cache-control"]).toBe("no-store");
  expect((await catalog.json()).items).toContainEqual({
    id: fixture.service.categoryId,
    name: category,
  });
  const startsAt = new Date(Date.now() - 86400000);
  const past = await db.slot.create({
    data: {
      branchId: fixture.branch.id,
      resourceId: fixture.resource.id,
      serviceId: fixture.service.id,
      startsAt,
      endsAt: new Date(+startsAt + 1800000),
      status: "BOOKED",
    },
  });
  const reviewer = await db.user.create({
    data: { name: "Public rating test", email: randomUUID() + "@example.test" },
  });
  await db.booking.create({
    data: {
      slotId: past.id,
      customerId: reviewer.id,
      status: "COMPLETED",
      pricePaise: 20000,
      commissionPaise: 2000,
      commissionBps: 1000,
      review: { create: { rating: 4, body: "Synthetic completed review" } },
    },
  });
  const rated = await request.get(
    "/api/marketplace?q=" + encodeURIComponent(fixture.business.name),
  );
  const [publicOffer] = (await rated.json()).items;
  expect(publicOffer.rating).toBe(4);
  expect(publicOffer).not.toHaveProperty("review");
  const evening = await inventory();
  const now = new Date();
  const offset = 14 - now.getUTCHours();
  const timezone = `Etc/GMT${offset > 0 ? "-" : "+"}${Math.abs(offset)}`;
  now.setUTCMinutes(0, 0, 0);
  await db.businessBranch.update({
    where: { id: evening.branch.id },
    data: { timezone },
  });
  const slots = await Promise.all(
    [3, 5, 29].map((hours) => {
      const startsAt = new Date(+now + hours * 3600000);
      return db.slot.create({
        data: {
          resourceId: evening.resource.id,
          serviceId: evening.service.id,
          branchId: evening.branch.id,
          startsAt,
          endsAt: new Date(+startsAt + 1800000),
        },
      });
    }),
  );
  const q = new URLSearchParams({
    q: evening.business.name,
    collection: "tonight",
  });
  const res = await request.get("/api/marketplace?" + q);
  expect(res.status()).toBe(200);
  expect(
    (await res.json()).items.map((slot: { id: string }) => slot.id),
  ).toEqual([slots[1].id]);
});

test("search combines public availability, price, discount, local date and radius with stable pagination", async ({
  request,
}) => {
  const path = "/api/marketplace?",
    q = new URLSearchParams({
      q: fixture.business.name,
      category,
      date,
      min: "125",
      max: "125",
      discount: "50",
      location: "Custom",
      lat: "12.87",
      lng: "74.84",
      radius: "0.01",
      sort: "price",
    });
  const res = await request.get(path + q);
  expect(res.status()).toBe(200);
  const body = await res.json();
  expect(body.total).toBe(1);
  expect(body.items[0]).toMatchObject({
    id: slotId,
    business: fixture.business.name,
    price: 12500,
    discount: 50,
  });
  const publicKeys = Object.keys(body.items[0]);
  expect(publicKeys).not.toContain("customerId");
  expect(publicKeys).not.toContain("sourceBookingId");
  q.set("lat", "13");
  expect((await (await request.get(path + q)).json()).total).toBe(0);
  const all = new URLSearchParams({ q: fixture.business.name, sort: "price" });
  const first = await (await request.get(path + all)).json();
  expect(first.total).toBe(13);
  expect(first.items).toHaveLength(12);
  expect(first.items[0].id).toBe(slotId);
  expect(first.items[1].price).toBe(19995);
  all.set("page", "2");
  const next = await (await request.get(path + all)).json();
  expect(next.items).toHaveLength(1);
  expect(new Set([...first.items, ...next.items].map((s) => s.id)).size).toBe(
    13,
  );
  for (const invalid of [
    "min=50&max=1",
    "location=Custom&lat=91",
    "date=2027-02-30",
    "sort=invalid",
    "collection=invalid",
    "q=a&q=b",
  ])
    expect((await request.get(path + invalid)).status()).toBe(400);
});
test("map matches the filtered list, handles missing tiles and uses location only on request", async ({
  page,
  context,
}) => {
  await page.setViewportSize({ width: 360, height: 850 });
  await page.route("https://tile.openstreetmap.org/**", (r) => r.abort());
  await context.grantPermissions(["geolocation"]);
  await context.setGeolocation({ latitude: 12.87, longitude: 74.84 });
  await page.goto(
    "/marketplace?q=" + encodeURIComponent(fixture.business.name),
  );
  await page.getByRole("button", { name: "Filters", exact: true }).click();
  await page.getByText("Price, discount and location", { exact: true }).click();
  await page.route("https://photon.komoot.io/**", (r) =>
    r.fulfill({ json: { features: [] } }),
  );
  await page.getByLabel("Radius (km)").fill("0.1");
  await page.getByRole("button", { name: "Search from", exact: true }).click();
  const locationSheet = page.getByRole("dialog", { name: "Select a location" });
  await locationSheet.getByRole("searchbox").fill("12.87, 74.84");
  await locationSheet.getByRole("button", { name: /Pinned location/ }).click();
  await locationSheet
    .getByRole("button", { name: "Home", exact: true })
    .click();
  await locationSheet
    .getByLabel("Address details (optional)")
    .fill("Near the court");
  await page.setViewportSize({ width: 360, height: 550 });
  const scrollArea = locationSheet.locator(".area-scroll");
  await scrollArea.evaluate((el) => {
    el.scrollTop = 0;
  });
  await locationSheet.locator(".area-map").hover();
  const backgroundY = await page.evaluate(() => scrollY);
  await page.mouse.wheel(0, 1200);
  await expect(
    locationSheet.getByRole("button", { name: "Save and use location" }),
  ).toBeInViewport({ ratio: 1 });
  expect(await scrollArea.evaluate((el) => el.scrollTop)).toBeGreaterThan(0);
  expect(await page.evaluate(() => scrollY)).toBe(backgroundY);
  await locationSheet
    .getByRole("button", { name: "Save and use location" })
    .click();
  await expect(page).toHaveURL(/radius=0.1/);
  await expect(
    page.getByRole("heading", { name: "13 openings" }),
  ).toBeVisible();
  const ids = await page
    .locator(".offer-card")
    .evaluateAll((rows) =>
      rows.map((r) => r.getAttribute("data-slot-id")).sort(),
    );
  await page
    .getByRole("navigation", { name: "Results view" })
    .getByRole("link", { name: "Map" })
    .click();
  const pins = page.locator("[data-slot-ids]");
  await expect(pins.first()).toBeVisible();
  expect(
    await pins.evaluateAll((rows) =>
      rows.flatMap((r) => r.getAttribute("data-slot-ids")!.split(" ")).sort(),
    ),
  ).toEqual(ids);
  await expect(
    page.getByRole("link", { name: "OpenStreetMap contributors" }),
  ).toBeVisible();
  await expect(page.getByText(/Some map tiles could not load/)).toBeVisible();
  await pins.first().click();
  await expect(
    page.locator(".leaflet-popup-content a").first(),
  ).toHaveAttribute("href", /\/marketplace\/.+slot=/);
  await page.getByRole("button", { name: "Filters", exact: true }).click();
  await page.getByRole("button", { name: /Search from/ }).click();
  await expect(
    locationSheet.getByRole("heading", { name: "Saved addresses" }),
  ).toBeVisible();
  await locationSheet
    .getByRole("button", { name: /Use current location/ })
    .click();
  await expect(page.locator("header .area-trigger")).toHaveText(
    "Current location",
  );
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth,
    ),
  ).toBe(true);
});
test("listing selection, saved businesses, scoped history and cancellation persist across reloads", async ({
  page,
  browser,
}) => {
  const user = await signIn(page.context());
  const path =
    "/marketplace/" +
    fixture.business.id +
    "?branch=" +
    fixture.branch.id +
    "&slot=" +
    slotId;
  await page.route(gallery, (r) => r.abort());
  await page.goto(path);
  await expect(
    page.getByRole("heading", { name: fixture.business.name, level: 1 }),
  ).toBeVisible();
  await expect(
    page.getByRole("region", { name: "Selected appointment" }),
  ).toContainText("50% off");
  await expect(page.getByAltText(/facility photo/)).toHaveAttribute(
    "src",
    gallery,
  );
  for (const width of [1440, 360]) {
    await page.setViewportSize({ width, height: 800 });
    const toggle = page.locator(".venue-save-toggle");
    const heading = page.locator(".market-title h1");
    const tabs = page.getByRole("navigation", { name: "Listing branches" });
    const before = await Promise.all([
      heading.boundingBox(),
      toggle.boundingBox(),
      tabs.boundingBox(),
    ]);
    await toggle.click();
    await expect(toggle).toHaveAttribute("aria-pressed", "true");
    expect(
      await Promise.all([
        heading.boundingBox(),
        toggle.boundingBox(),
        tabs.boundingBox(),
      ]),
    ).toEqual(before);
    if (width === 1440) {
      await toggle.click();
      await expect(toggle).toHaveAttribute("aria-pressed", "false");
    }
  }
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.reload();
  await expect(
    page.getByRole("button", { name: "Remove from saved" }),
  ).toBeVisible();
  expect(
    await db.favourite.count({
      where: { userId: user.id, businessId: fixture.business.id },
    }),
  ).toBe(1);
  const other = await browser.newContext({ baseURL: origin });
  try {
    expect(
      (
        await other.request.post("/api/favourites", {
          headers: { origin },
          data: { businessId: fixture.business.id, saved: false },
        })
      ).status(),
    ).toBe(401);
    await signIn(other);
    const otherPage = await other.newPage();
    await otherPage.goto("/workspace/customer?section=saved");
    await expect(otherPage.locator("#saved")).not.toContainText(
      fixture.business.name,
    );
    const same = { businessId: fixture.business.id, saved: false };
    expect(
      (
        await other.request.post("/api/favourites", {
          headers: {
            origin: "https://example.test",
            "Idempotency-Key": randomUUID(),
          },
          data: same,
        })
      ).status(),
    ).toBe(403);
    expect(
      (
        await other.request.post("/api/favourites", {
          headers: { origin, "Idempotency-Key": randomUUID() },
          data: same,
        })
      ).ok(),
    ).toBe(true);
  } finally {
    await other.close();
  }
  await page.getByRole("button", { name: "Reserve this appointment" }).click();
  await expect(page).toHaveURL(/checkout\/[0-9a-f-]+$/);
  await page.goto("/workspace/customer");
  const account = page.getByRole("navigation", { name: "Account sections" });
  await account.getByRole("link", { name: "Saved" }).click();
  await expect(page.locator("#saved")).toContainText(fixture.business.name);
  await account.getByRole("link", { name: "Bookings" }).click();
  await page
    .getByRole("navigation", { name: "Booking history filters" })
    .getByText("Upcoming")
    .click();
  await expect(
    page.getByRole("button", { name: "Cancel reservation" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "Cancel reservation" }).click();
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "Confirm action" })
    .click();
  await expect(
    page.getByRole("button", { name: "Cancel reservation" }),
  ).toHaveCount(0);
  await page
    .getByRole("navigation", { name: "Booking history filters" })
    .getByText("Cancelled")
    .click();
  await expect(
    page.locator(".booking-card").filter({ hasText: fixture.business.name }),
  ).toContainText("Cancelled");
  await expect(
    page.locator(".booking-card").filter({ hasText: fixture.business.name }),
  ).toContainText("₹125");
  await account.getByRole("link", { name: "Saved" }).click();
  await page
    .locator("#saved")
    .getByRole("button", { name: "Remove from saved" })
    .click();
  await page.reload();
  await expect(page.locator("#saved")).not.toContainText(fixture.business.name);
  await page
    .getByRole("navigation", { name: "Account sections" })
    .getByRole("link", { name: "Profile" })
    .click();
  await page.getByLabel("Display name").fill("Local visitor");
  await page.getByRole("button", { name: "Save name" }).click();
  await expect(page.getByLabel("Display name")).toHaveValue("Local visitor");
  await page.reload();
  await expect(page.getByLabel("Display name")).toHaveValue("Local visitor");
});
test("unpublished businesses, held inventory, empty matches and invalid links are handled", async ({
  request,
  page,
}) => {
  const isolated = await inventory(),
    slot = await isolated.slot(),
    q = "/api/marketplace?q=" + encodeURIComponent(isolated.business.name);
  await db.slot.update({ where: { id: slot.id }, data: { status: "HELD" } });
  expect((await (await request.get(q)).json()).total).toBe(0);
  await db.business.update({
    where: { id: isolated.business.id },
    data: { status: "SUSPENDED" },
  });
  await db.slot.update({
    where: { id: slot.id },
    data: { status: "AVAILABLE" },
  });
  expect((await (await request.get(q)).json()).total).toBe(0);
  await page.goto("/marketplace/" + isolated.business.id);
  await expect(page.getByText("This page could not be found.")).toBeVisible();
  await page.goto("/marketplace?q=" + randomUUID());
  await expect(page.getByText("No openings match these filters")).toBeVisible();
  await page.goto("/marketplace?radius=-1");
  await expect(
    page.getByRole("alert").filter({ hasText: "valid date" }),
  ).toBeVisible();
});
test("public discovery returns a sanitized retryable error when PostgreSQL is unavailable", async ({
  request,
  page,
}) => {
  const target = "http://127.0.0.1:3481";
  const replica = (databaseUrl: string) =>
    spawn(
      process.execPath,
      [
        resolve("node_modules/next/dist/bin/next"),
        "start",
        "--hostname",
        "127.0.0.1",
        "--port",
        "3481",
      ],
      {
        cwd: resolve("apps/web"),
        env: {
          ...process.env,
          DATABASE_URL: databaseUrl,
        },
        stdio: ["ignore", "pipe", "pipe"],
      },
    );
  let child = replica("postgresql://local@127.0.0.1:1/unavailable");
  async function stopReplica() {
    if (child.exitCode === null && child.signalCode === null) {
      const stopped = once(child, "exit");
      child.kill();
      await stopped;
    }
  }
  try {
    await expect
      .poll(
        async () => {
          if (child.exitCode !== null) throw new Error("Test replica exited.");
          return (
            await request
              .get(target + "/api/marketplace", { timeout: 1500 })
              .catch(() => null)
          )?.status();
        },
        { timeout: 15000 },
      )
      .toBe(503);
    const error = await request.get(target + "/api/marketplace");
    expect(await error.json()).toEqual({
      error: "Marketplace temporarily unavailable.",
    });
    await page.goto(target + "/marketplace", { waitUntil: "commit" });
    await expect(
      page.getByRole("status").filter({ hasText: "Loading appointments" }),
    ).toBeVisible();
    const retry = page.getByRole("button", { name: "Try again" });
    await expect(retry).toBeVisible();
    await stopReplica();
    child = replica(process.env.DATABASE_URL!);
    await expect
      .poll(async () =>
        (await request.get(target + "/api/health").catch(() => null))?.status(),
      )
      .toBe(200);
    await retry.click();
    await expect(
      page.getByRole("heading", { name: "Explore appointments" }),
    ).toBeVisible();
  } finally {
    // Release the live marketplace stream before waiting for graceful shutdown.
    await page.close();
    await stopReplica();
  }
});

test("guest sign-in returns to the selected appointment", async ({ page }) => {
  const email = randomUUID() + "@example.test",
    password = randomUUID();
  await auth().api.signUpEmail({
    body: { email, password, name: "Returning guest" },
  });
  const path =
    "/marketplace/" +
    fixture.business.id +
    "?branch=" +
    fixture.branch.id +
    "&slot=" +
    slotId;
  await page.goto(path);
  await page.getByRole("link", { name: "Sign in to reserve" }).click();
  await page.getByLabel("Email", { exact: true }).fill(email);
  await page.getByLabel("Password", { exact: true }).fill(password);
  const submit = async () => {
    const response = page.waitForResponse(
      (r) =>
        r.url() === origin + "/api/auth/sign-in/email" &&
        r.request().method() === "POST",
    );
    await page.getByRole("button", { name: "Sign in", exact: true }).click();
    return response;
  };
  let response = await submit();
  if (response.status() === 429) {
    // The production auth tests share the loopback sign-in quota. Respect the server's reset time.
    const retryAfter = Number(await response.headerValue("Retry-After"));
    expect(retryAfter).toBeGreaterThanOrEqual(0);
    expect(retryAfter).toBeLessThanOrEqual(10);
    await delay((retryAfter + 1) * 1000);
    response = await submit();
  }
  expect(response.ok()).toBe(true);
  await expect(page).toHaveURL(origin + path);
  await expect(
    page.getByRole("button", { name: "Reserve this appointment" }),
  ).toBeVisible();
});

test("customers join and leave scoped waitlists, choose channels and keep read status across reloads", async ({
  page,
  context,
  browser,
}) => {
  const user = await signIn(context);
  await page.goto("/workspace/customer?section=notifications");
  const account = page.getByRole("navigation", { name: "Account sections" });
  await page.getByText("Notification preferences", { exact: true }).click();
  await page.getByLabel("Email (simulated)", { exact: true }).last().check();
  await page
    .getByRole("button", { name: "Save notification preferences" })
    .click();
  await expect(page.getByText("Notification preferences saved.")).toBeVisible();
  await account.getByRole("link", { name: "Waitlists" }).click();
  await page.getByText("Create a waitlist", { exact: true }).click();
  await chooseOption(page, page, "Category", category);
  await chooseOption(page, page, "Preferred business", fixture.business.name);
  await chooseOption(
    page,
    page,
    "Preferred resource",
    [fixture.business.name, fixture.branch.name, fixture.resource.name].join(
      " · ",
    ),
  );
  await page
    .getByLabel("Locality", { exact: true })
    .fill(fixture.branch.locality);
  await page.getByLabel("Earliest start (IST)").fill(date + "T00:00");
  await page.getByLabel("Latest finish (IST)").fill(date + "T23:59");
  await page.getByLabel("Maximum price (₹)").fill("125");
  await page.getByRole("button", { name: "Join waitlist" }).click();
  await expect(page.getByText("Waitlist created.")).toBeVisible();
  const waitlist = await db.waitlist.findFirstOrThrow({
    where: { userId: user.id },
  });
  const joined = await db.outboxEvent.findFirstOrThrow({
    where: {
      kind: "waitlist.joined",
      payload: { path: ["waitlistId"], equals: waitlist.id },
    },
  });
  await processEvent(joined.id);
  const n = await db.notification.findFirstOrThrow({
    where: { userId: user.id },
    include: { deliveries: true },
  });
  expect(n.deliveries.map((d) => d.channel)).toEqual(["email"]);
  await account.getByRole("link", { name: "Alerts" }).click();
  await expect(page).toHaveURL(/section=notifications$/);
  await page.reload();
  await expect(page.getByText("1 unread", { exact: true })).toBeVisible();
  await expect(page.getByRole("link", { name: n.message })).toHaveAttribute(
    "href",
    new RegExp(slotId),
  );
  const other = await browser.newContext({ baseURL: origin });
  try {
    const stranger = await signIn(other);
    for (const [path, data] of [
      ["/api/notifications", { action: "read", id: n.id }],
      ["/api/waitlists", { action: "leave", id: waitlist.id }],
    ] as const) {
      const res = await other.request.post(path, {
        headers: { Origin: origin, "Idempotency-Key": randomUUID() },
        data,
      });
      expect(res.status()).toBe(404);
    }
    await db.user.update({
      where: { id: stranger.id },
      data: { role: "ADMIN" },
    });
    const admin = await other.newPage();
    await admin.goto("/workspace/admin");
    await expect(
      admin.getByRole("heading", { name: "Background worker" }),
    ).toBeVisible();
    expect(
      (
        await other.request.post("/api/notifications", {
          headers: { Origin: origin, "Idempotency-Key": randomUUID() },
          data: { action: "preferences", channels: [] },
        })
      ).status(),
    ).toBe(403);
  } finally {
    await other.close();
  }
  await page.getByRole("button", { name: "Mark as read" }).click();
  await expect(page.getByText("0 unread", { exact: true })).toBeVisible();
  await page.reload();
  await expect(page.getByRole("button", { name: "Mark as read" })).toHaveCount(
    0,
  );
  await account.getByRole("link", { name: "Waitlists" }).click();
  await page.getByRole("button", { name: "Leave waitlist" }).click();
  await expect(page.getByText("No active waitlists.")).toBeVisible();
});

test("mobile discovery sheet, removable filters and photo favourites use persisted inventory", async ({
  page,
}) => {
  await signIn(page.context());
  await page.setViewportSize({ width: 320, height: 844 });
  await page.goto(
    "/marketplace?q=" + encodeURIComponent(fixture.business.name),
  );
  const card = page.locator("[data-slot-id]").first();
  await expect(card).toBeVisible();
  await card
    .getByRole("button", { name: "Save " + fixture.business.name, exact: true })
    .click();
  await expect(
    card.getByRole("button", {
      name: "Save " + fixture.business.name,
      exact: true,
    }),
  ).toHaveAttribute("aria-pressed", "true");
  await page.reload();
  await expect(
    card.getByRole("button", {
      name: "Save " + fixture.business.name,
      exact: true,
    }),
  ).toHaveAttribute("aria-pressed", "true");
  const launch = page.getByRole("button", { name: "Filters", exact: true });
  await launch.click();
  const sheet = page.getByRole("dialog", { name: "Filter appointments" });
  await expect(sheet).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(launch).toBeFocused();
  await launch.click();
  await chooseOption(page, sheet, "Category", category);
  await sheet.getByRole("button", { name: "Apply filters" }).click();
  const chips = page.getByRole("navigation", { name: "Applied filters" });
  await chips
    .getByRole("link", { name: "Remove " + category, exact: true })
    .click();
  await expect(page).not.toHaveURL(/category=/);
  await expect(card).toBeVisible();
});

test("one editable review per owned confirmed or completed booking", async ({
  browser,
  request,
}) => {
  const ctx = await browser.newContext({ baseURL: origin });
  try {
    const user = await signIn(ctx);
    const f = await inventory();
    const b = await db.booking.create({
      data: {
        slotId: (await f.slot()).id,
        customerId: user.id,
        status: "RESERVED",
        expiresAt: new Date(Date.now() + 120000),
        pricePaise: 20000,
        commissionPaise: 2000,
        commissionBps: 1000,
      },
    });
    const path = "/api/bookings/" + b.id + "/review";
    const data = { rating: 5, aspects: { service: 4 }, body: "Easy to book" };
    const headers = { origin, "Idempotency-Key": randomUUID() };
    expect((await request.post(path, { data, headers })).status()).toBe(401);
    const post = (rating: number) =>
      ctx.request.post(path, {
        data: { ...data, rating },
        headers: { ...headers, "Idempotency-Key": randomUUID() },
      });
    expect((await post(5)).status()).toBe(409);
    await db.booking.update({
      where: { id: b.id },
      data: { status: "CONFIRMED", expiresAt: null },
    });
    expect((await post(6)).status()).toBe(400);
    expect((await post(5)).status()).toBe(200);
    const venue = async () =>
      (await request.get("/api/marketplace/venues/" + f.business.id)).json();
    expect(await venue()).toMatchObject({ rating: 5, reviewCount: 1 });
    const cards = await (
      await request.get("/api/marketplace", { params: { q: f.business.name } })
    ).json();
    expect(cards.items.length).toBeGreaterThan(0);
    for (const card of cards.items)
      expect(card).toMatchObject({ rating: 5, reviewCount: 1 });
    const other = await browser.newContext({ baseURL: origin });
    try {
      await signIn(other);
      expect((await other.request.post(path, { data, headers })).status()).toBe(
        404,
      );
    } finally {
      await other.close();
    }
    await db.booking.update({
      where: { id: b.id },
      data: { status: "COMPLETED" },
    });
    expect((await post(4)).status()).toBe(200);
    expect(await venue()).toMatchObject({ rating: 4, reviewCount: 1 });
    const listing = await ctx.newPage();
    await listing.goto("/marketplace/" + f.business.id);
    const reviewSection = listing.getByRole("region", {
      name: "Customer reviews",
    });
    await expect(
      reviewSection.getByRole("img", { name: "4 out of 5 stars" }),
    ).toHaveCount(2);
    await expect(
      reviewSection.getByText("1 review", { exact: true }),
    ).toBeVisible();
    await expect(reviewSection.getByText(data.body)).toBeVisible();
    await db.booking.update({
      where: { id: b.id },
      data: { status: "CANCELLED" },
    });
    expect((await post(3)).status()).toBe(409);
    expect(await venue()).toMatchObject({ rating: null, reviewCount: 0 });
    await listing.reload();
    await expect(
      reviewSection.getByRole("img", { name: "Unrated" }),
    ).toBeVisible();
    await expect(
      reviewSection.getByText("No customer reviews yet."),
    ).toBeVisible();
    await expect(reviewSection.getByText(data.body)).toHaveCount(0);
  } finally {
    await ctx.close();
  }
});
