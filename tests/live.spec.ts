import {
  expect,
  test,
  type BrowserContext,
  type APIRequestContext,
  type Page,
} from "@playwright/test";
import { randomUUID } from "node:crypto";
import { spawn, type ChildProcess } from "node:child_process";
import {
  createServer,
  createConnection,
  type Socket,
  type AddressInfo,
} from "node:net";
import { once } from "node:events";
import { resolve } from "node:path";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { inventory } from "../packages/domain/tests/fixture";
import { publish, expireDeals } from "../packages/domain/recovery";
import { reconcileExpired } from "../packages/domain/bookings";
import {
  processEvent,
  refreshDealPrices,
} from "../packages/domain/notifications";
import { requireTestServices } from "../packages/database/tests/local-target";
import { liveEvents } from "../apps/web/src/lib/live-events";

requireTestServices();
const db = database(),
  origin = "http://127.0.0.1:3478";
async function login(context: BrowserContext) {
  const email = randomUUID() + "@example.test";
  const result = await auth().api.signUpEmail({
    asResponse: true,
    body: { email, name: "Live fixture", password: randomUUID() },
  });
  expect(result.ok).toBe(true);
  await context.addCookies(
    result.headers.getSetCookie().map((raw) => {
      const pair = raw.split(";")[0],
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
function post(api: APIRequestContext, path: string, data: object) {
  return api.post(path, {
    data,
    headers: { origin, "Idempotency-Key": randomUUID() },
  });
}
type Frame = { type: string; data: string };
declare global {
  interface Window {
    liveFrames: Frame[];
  }
}
async function observe(page: Page) {
  // Observe native EventSource frames without replacing any request, response or reconnect.
  await page.addInitScript(
    (events) => {
      window.liveFrames = [];
      const NativeSource = window.EventSource;
      window.EventSource = class extends NativeSource {
        constructor(url: string | URL, options?: EventSourceInit) {
          super(url, options);
          for (const name of events)
            this.addEventListener(name, (event) =>
              window.liveFrames.push({
                type: name,
                data: (event as MessageEvent).data,
              }),
            );
        }
      };
    },
    ["sync", "access.changed", ...liveEvents],
  );
}
const frames = (page: Page) => page.evaluate(() => window.liveFrames);
const synced = (page: Page) =>
  expect
    .poll(
      async () => (await frames(page)).filter((e) => e.type === "sync").length,
    )
    .toBeGreaterThan(0);
test.afterAll(() => db.$disconnect());

test("two customers compete for the same slot while discovery, the owner calendar and the recipient inbox update live", async ({
  page,
  browser,
}) => {
  test.setTimeout(60000);
  const f = await inventory(),
    slot = await f.slot();
  const owner = await browser.newContext({ baseURL: origin }),
    a = await browser.newContext({ baseURL: origin }),
    b = await browser.newContext({ baseURL: origin });
  try {
    const [manager, first, second] = await Promise.all([
      login(owner),
      login(a),
      login(b),
    ]);
    await db.user.update({
      where: { id: manager.id },
      data: {
        role: "OWNER",
        memberships: { create: { businessId: f.business.id } },
      },
    });
    const [desk, listing, inbox] = await Promise.all([
      owner.newPage(),
      b.newPage(),
      a.newPage(),
    ]);
    for (const tab of [desk, listing, inbox, page]) await observe(tab);
    const day = new Date(+slot.startsAt + 19800000).toISOString().slice(0, 10);
    await Promise.all([
      desk.goto("/workspace/owner/" + f.business.id + "?day=" + day),
      listing.goto(
        "/marketplace/" +
          f.business.id +
          "?branch=" +
          f.branch.id +
          "&slot=" +
          slot.id,
      ),
      page.goto("/marketplace?q=" + encodeURIComponent(f.business.name)),
      inbox.goto("/workspace/customer?section=notifications"),
    ]);
    await Promise.all([desk, listing, page, inbox].map(synced));
    const row = desk.locator("#inventory .desk-row"),
      card = page.locator('[data-slot-id="' + slot.id + '"]'),
      selection = listing.getByRole("region", { name: "Selected appointment" });
    await expect(card.locator("strong")).toHaveText("₹199.95");
    const manage = "/api/businesses/" + f.business.id + "/manage";
    const publish = () =>
      post(owner.request, manage, {
        action: "deal.publish",
        slotId: slot.id,
        fixed: 12500,
        cutoffBefore: 0,
      });
    const pub = await publish();
    expect(pub.ok()).toBe(true);
    await expect(card.locator("strong")).toHaveText("₹125");
    await expect(selection.locator("strong")).toHaveText("₹125");
    expect(
      (
        await post(owner.request, manage, {
          action: "deal.withdraw",
          dealId: (await pub.json()).id,
        })
      ).ok(),
    ).toBe(true);
    await expect(card.locator("strong")).toHaveText("₹199.95");
    const result = await Promise.all(
      [a, b].map((c) =>
        post(c.request, "/api/bookings/reserve", { slotId: slot.id }),
      ),
    );
    expect(result.map((r) => r.status()).sort()).toEqual([200, 409]);
    const winner = result[0].ok() ? 0 : 1,
      client = [a, b][winner];
    const hold = await result[winner].json();
    await expect(card).toHaveCount(0);
    await expect(
      listing.getByText("That slot is no longer available.", { exact: false }),
    ).toBeVisible();
    await expect(row).toContainText("held");
    expect(
      (
        await post(client.request, "/api/payments/checkout", {
          id: hold.id,
          action: "start",
          method: "Test card",
          terms: true,
        })
      ).ok(),
    ).toBe(true);
    await expect(row).toContainText("booked");
    const confirmed = await db.outboxEvent.findFirstOrThrow({
      where: {
        kind: "booking.confirmed",
        payload: { path: ["bookingId"], equals: hold.id },
      },
    });
    await processEvent(confirmed.id);
    const receiver = winner === 0 ? inbox : listing,
      stranger = winner === 0 ? listing : inbox;
    await expect(
      receiver
        .getByRole("status", { name: "" })
        .filter({ hasText: "New notification" }),
    ).toBeVisible();
    if (winner === 0)
      await expect(inbox.locator("#notifications")).toContainText(
        "Booking confirmed",
      );
    expect(
      (await frames(stranger)).some((e) => e.type === "notification.created"),
    ).toBe(false);
    expect(
      (
        await post(client.request, "/api/bookings/" + hold.id + "/cancel", {})
      ).ok(),
    ).toBe(true);
    await expect(card).toBeVisible();
    await expect(row).toContainText("available");
    const again = await post(a.request, "/api/bookings/reserve", {
      slotId: slot.id,
    });
    expect(again.ok()).toBe(true);
    await expect(row).toContainText("held");
    await expect(card).toHaveCount(0);
    await db.booking.update({
      where: { id: (await again.json()).id },
      data: { expiresAt: new Date(Date.now() - 1000) },
    });
    await reconcileExpired();
    await expect(card).toBeVisible();
    await expect(row).toContainText("available");
    const publicFrames = await frames(page);
    expect(publicFrames.some((e) => e.type === "availability.changed")).toBe(
      true,
    );
    expect(publicFrames.some((e) => e.type === "deal.updated")).toBe(true);
    for (const event of publicFrames) {
      expect([
        "sync",
        "availability.changed",
        "deal.updated",
        "marketplace.updated",
      ]).toContain(event.type);
      expect(JSON.parse(event.data)).toEqual(
        event.type === "sync" ? {} : { view: "marketplace" },
      );
    }
    // A rolled-back personal outbox row must never reach a browser.
    const before = (await frames(stranger)).length;
    await expect(
      db.$transaction(async (tx) => {
        await tx.outboxEvent.create({
          data: {
            kind: "notification.created",
            payload: { userId: [second, first][winner].id },
          },
        });
        throw Error("rollback fixture");
      }),
    ).rejects.toThrow("rollback fixture");
    // Same-recipient commit forms a delivery barrier after the rolled-back transaction.
    await db.outboxEvent.create({
      data: {
        kind: "notification.read",
        payload: { userId: [second, first][winner].id },
      },
    });
    await expect
      .poll(async () =>
        (await frames(stranger))
          .slice(before)
          .some((e) => e.type === "notification.read"),
      )
      .toBe(true);
    expect(
      (await frames(stranger))
        .slice(before)
        .some((e) => e.type === "notification.created"),
    ).toBe(false);
  } finally {
    await Promise.all([owner.close(), a.close(), b.close()]);
  }
});

test("private stream authorization applies on connection and after owner membership revocation", async ({
  page,
  request,
}) => {
  const f = await inventory(),
    other = await inventory();
  const endpoint = "/api/events?scope=business&businessId=" + f.business.id;
  expect((await request.get(endpoint)).status()).toBe(401);
  expect((await request.head(endpoint)).status()).toBe(401);
  expect((await request.head("/api/events?scope=marketplace")).status()).toBe(
    204,
  );
  expect(
    (
      await request.get("/api/events?scope=marketplace&userId=" + randomUUID())
    ).status(),
  ).toBe(400);
  expect(
    (
      await request.get("/api/events?scope=marketplace", {
        headers: { origin: "https://example.test" },
      })
    ).status(),
  ).toBe(403);
  const user = await login(page.context());
  expect((await page.request.get(endpoint)).status()).toBe(403);
  await db.user.update({
    where: { id: user.id },
    data: {
      role: "OWNER",
      memberships: { create: { businessId: f.business.id } },
    },
  });
  expect(
    (
      await page.request.get(
        "/api/events?scope=business&businessId=" + other.business.id,
      )
    ).status(),
  ).toBe(404);
  await observe(page);
  await page.goto("/api/health");
  await page.evaluate((url) => {
    new EventSource(url);
  }, endpoint);
  await synced(page);
  await db.businessMembership.deleteMany({
    where: { businessId: f.business.id, userId: user.id },
  });
  await db.outboxEvent.create({
    data: { kind: "catalog.updated", payload: { businessId: f.business.id } },
  });
  await expect
    .poll(async () =>
      (await frames(page)).some((e) => e.type === "access.changed"),
    )
    .toBe(true);
  expect((await frames(page)).some((e) => e.type === "calendar.updated")).toBe(
    false,
  );
  expect((await page.request.get(endpoint)).status()).toBe(404);
});

test("a marketplace browser reconnects after losing the replica listener and catches up on a missed price change", async ({
  page,
}) => {
  test.setTimeout(60000);
  const f = await inventory(),
    s = await f.slot(),
    replicaOrigin = "http://127.0.0.1:3482";
  // Isolate the LISTEN session of this replica. Normal HTTP/database reads stay available.
  const upstream = new URL(process.env.DATABASE_URL!);
  const connections = new Set<Socket>();
  let online = true;
  const proxy = createServer((client) => {
    if (!online) {
      client.destroy();
      return;
    }
    const target = createConnection({
      host: upstream.hostname,
      port: Number(upstream.port),
    });
    connections.add(client);
    client.pipe(target).pipe(client);
    target.on("error", () => client.destroy());
    client.on("error", () => target.destroy());
    target.on("close", () => client.destroy());
    client.on("close", () => {
      connections.delete(client);
      target.destroy();
    });
  });
  proxy.listen(0, "127.0.0.1");
  await once(proxy, "listening");
  const direct = new URL(upstream);
  direct.port = String((proxy.address() as AddressInfo).port);
  let child: ChildProcess | undefined;
  async function start() {
    child = spawn(
      process.execPath,
      [
        resolve("node_modules/next/dist/bin/next"),
        "start",
        "--hostname",
        "127.0.0.1",
        "--port",
        "3482",
      ],
      {
        cwd: resolve("apps/web"),
        env: {
          ...process.env,
          BETTER_AUTH_URL: replicaOrigin,
          DIRECT_DATABASE_URL: direct.toString(),
        },
        stdio: ["ignore", "pipe", "ignore"],
      },
    );
    await new Promise<void>((done, fail) => {
      const timer = setTimeout(
        () => fail(new Error("Replica startup timed out")),
        15000,
      );
      child!.once("exit", () => {
        clearTimeout(timer);
        fail(new Error("Replica exited"));
      });
      child!.stdout!.on("data", (chunk) => {
        if (String(chunk).includes("Ready")) {
          clearTimeout(timer);
          done();
        }
      });
    });
  }
  async function stop() {
    if (child && child.exitCode === null && child.signalCode === null) {
      const end = once(child, "exit");
      child.kill("SIGKILL");
      await end;
    }
  }
  try {
    await start();
    await observe(page);
    const initialRead = page.waitForResponse((response) => {
      const url = new URL(response.url());
      return (
        response.request().headers().rsc === "1" &&
        url.pathname === "/marketplace" &&
        url.searchParams.get("q") === f.business.name
      );
    });
    await page.goto(
      replicaOrigin + "/marketplace?q=" + encodeURIComponent(f.business.name),
    );
    await synced(page);
    expect(await (await initialRead).finished()).toBeNull();
    const card = page.locator('[data-slot-id="' + s.id + '"]');
    await expect(card.locator("strong")).toHaveText("₹199.95");
    online = false;
    for (const connection of connections) connection.destroy();
    await expect.poll(() => connections.size).toBe(0);
    await db.$transaction((tx) =>
      publish(
        tx,
        f.business.id,
        { slotId: s.id, fixed: 11000, cutoffBefore: 0 },
        new Date(),
      ),
    );
    await expect(card.locator("strong")).toHaveText("₹199.95");
    online = true;
    await expect(card.locator("strong")).toHaveText("₹110", { timeout: 15000 });
    expect(
      (await frames(page)).filter((e) => e.type === "sync").length,
    ).toBeGreaterThan(1);
  } finally {
    await stop();
    proxy.close();
  }
});

test("an open marketplace reprices a managed offer in both directions and removes its discount on expiry", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  const f = await inventory(),
    slot = await f.slot();
  await db.business.update({
    where: { id: f.business.id },
    data: { dynamicPricing: false, defaultDiscountBps: 0 },
  });
  const d = await db.$transaction((tx) =>
    publish(
      tx,
      f.business.id,
      { slotId: slot.id, fixed: null, cutoffBefore: 0 },
      new Date(),
    ),
  );
  await observe(page);
  await page.goto("/marketplace?q=" + encodeURIComponent(f.business.name));
  await synced(page);
  const card = page.locator('[data-slot-id="' + slot.id + '"]');
  for (const [discount, expected] of [
    [3000, "₹139.97"],
    [1000, "₹179.96"],
  ] as const) {
    await db.business.update({
      where: { id: f.business.id },
      data: { defaultDiscountBps: discount },
    });
    await refreshDealPrices();
    await expect(card.locator("strong")).toHaveText(expected);
    await expect(card.locator(".quoted-price")).toHaveCSS(
      "animation-name",
      "none",
    );
  }
  await db.deal.update({
    where: { id: d!.id },
    data: { cutoffAt: new Date(0) },
  });
  await expireDeals(db, slot.id);
  await expect(card.locator("strong")).toHaveText("₹199.95");
  await expect(card.locator("s")).toHaveCount(0);
});

test("read state synchronizes across a recipient's tabs and session revocation stops private delivery", async ({
  page,
  context,
}) => {
  const actor = await login(context);
  const notice = await db.notification.create({
    data: {
      userId: actor.id,
      dedupeKey: randomUUID(),
      kind: "waitlist.match",
      message: "Waitlist match for read-state test",
    },
  });
  const second = await context.newPage();
  await Promise.all(
    [page, second].map(async (tab) => {
      await observe(tab);
      await tab.goto("/workspace/customer?section=notifications");
      await synced(tab);
    }),
  );
  await expect(second.getByText("1 unread", { exact: true })).toBeVisible();
  await page.getByRole("button", { name: "Mark as read" }).click();
  await expect(second.getByText("0 unread", { exact: true })).toBeVisible();
  expect(
    (await db.notification.findUniqueOrThrow({ where: { id: notice.id } }))
      .readAt,
  ).not.toBeNull();
  await db.session.deleteMany({ where: { userId: actor.id } });
  await db.outboxEvent.create({
    data: {
      kind: "notification.created",
      payload: { userId: actor.id, notificationId: notice.id },
    },
  });
  await expect(second).toHaveURL(/sign-in/);
  expect(
    (await context.request.get("/api/events?scope=personal")).status(),
  ).toBe(401);
});
