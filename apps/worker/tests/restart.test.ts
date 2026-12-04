import { randomUUID } from "node:crypto";
import { spawn, type ChildProcess } from "node:child_process";
import { once } from "node:events";
import { setTimeout as delay } from "node:timers/promises";
import { test, expect, afterAll } from "vitest";
import { database } from "@slotswap/database";
import { reserve } from "@slotswap/domain";
import { redis } from "@slotswap/domain/redis";
import { inventory } from "../../../packages/domain/tests/fixture";
import { requireTestServices } from "../../../packages/database/tests/local-target";
requireTestServices();
const db = database();
let worker: ChildProcess | undefined;
function start() {
  worker = spawn(process.execPath, ["--import", "tsx", "apps/worker/main.ts"], {
    env: { ...process.env, NODE_ENV: "test" },
    stdio: "ignore",
  });
}
async function stop(signal: NodeJS.Signals) {
  if (worker && worker.exitCode === null && worker.signalCode === null) {
    const done = once(worker, "exit");
    worker.kill(signal);
    await done;
  }
  worker = undefined;
}
async function until(check: () => Promise<unknown>, description: string) {
  const limit = Date.now() + 45000;
  do {
    if (await check()) return;
    await delay(100);
  } while (Date.now() < limit);
  throw new Error("Timed out waiting for " + description);
}
afterAll(async () => {
  await stop("SIGKILL");
  await db.$disconnect();
  redis().disconnect();
});
test("a killed delivery and active hold recover on restart; a transient fault backs off and a permanent fault stays visible", async () => {
  const f = await inventory(),
    s = await f.slot(),
    holdSlot = await f.slot(),
    stale = await f.slot();
  const u = await db.user.create({
    data: {
      name: "Worker restart",
      email: randomUUID() + "@example.test",
      alertChannels: ["in_app", "whatsapp"],
    },
  });
  const deal = await db.deal.create({
    data: {
      slotId: s.id,
      cutoffAt: s.startsAt,
      status: "ACTIVE",
      originalPaise: 19995,
      pricePaise: 10000,
    },
  });
  const w = await db.waitlist.create({
    data: {
      categoryId: f.service.categoryId,
      startsAt: s.startsAt,
      endsAt: s.endsAt,
      maxPricePaise: 10000,
      locality: f.branch.locality,
      resourceId: f.resource.id,
      userId: u.id,
    },
  });
  const hold = await reserve(u.id, randomUUID(), { slotId: holdSlot.id });
  const expired = await db.deal.create({
    data: {
      slotId: stale.id,
      cutoffAt: stale.startsAt,
      status: "ACTIVE",
      originalPaise: 19995,
      pricePaise: 10000,
    },
  });
  const event = await db.outboxEvent.create({
    data: {
      kind: "deal.published",
      payload: { dealId: deal.id },
      dispatchAfter: new Date(0),
    },
  });
  // Keep the worker inside its transaction until the OS stops it. Confirm PostgreSQL actually observed the blocked write.
  await db.$transaction(
    async (tx) => {
      // Only this recipient's foreign-key check should wait. Other pending
      // deliveries must be free to finish on a reused test database.
      const [lock] = await tx.$queryRaw<
        { pid: number }[]
      >`SELECT pg_backend_pid() AS pid FROM "User" WHERE id=${u.id}::uuid FOR UPDATE`;
      start();
      await until(async () => {
        const [r] = await db.$queryRaw<
          { blocked: boolean }[]
        >`SELECT EXISTS(SELECT FROM pg_stat_activity WHERE ${lock.pid}::int = ANY(pg_blocking_pids(pid)) AND query ILIKE '%INSERT%"Notification"%') AS blocked`;
        return (
          r.blocked &&
          (await redis().hget(
            "bull:slotswap-background:event-" + event.id,
            "processedOn",
          ))
        );
      }, "active event and interrupted notification insert");
      await stop("SIGKILL");
    },
    { timeout: 60000 },
  );
  const key = "match/" + deal.id + "/" + w.id;
  expect(await db.notification.count({ where: { dedupeKey: key } })).toBe(0);
  await db.booking.update({
    where: { id: hold.id },
    data: { expiresAt: new Date(Date.now() - 1000) },
  });
  await db.deal.update({
    where: { id: expired.id },
    data: { cutoffAt: new Date(0) },
  });
  const malformed = () =>
    db.outboxEvent.create({
      data: { kind: "deal.published", payload: {}, dispatchAfter: new Date(0) },
    });
  const transient = await malformed(),
    permanent = await malformed();
  start();
  const read = (id: string) =>
    db.outboxEvent.findUniqueOrThrow({ where: { id } });
  await until(
    async () => (await read(transient.id)).attempts >= 1,
    "transient failure",
  );
  await db.outboxEvent.update({
    where: { id: transient.id },
    data: { payload: { dealId: deal.id } },
  });
  await until(
    async () => (await read(transient.id)).deliveredAt,
    "successful retry",
  );
  await until(
    async () => (await read(permanent.id)).failedAt,
    "terminal failure",
  );
  const dead = await read(permanent.id);
  expect(dead.attempts).toBe(4);
  expect(dead.deliveredAt).toBeNull();
  expect(+dead.failedAt! - +dead.createdAt).toBeGreaterThanOrEqual(6900);
  await until(
    async () => (await read(event.id)).deliveredAt,
    "stalled job replay",
  );
  const notice = await db.notification.findUniqueOrThrow({
    where: { dedupeKey: key },
    include: { deliveries: true },
  });
  expect(notice.deliveries.map((v) => v.channel)).toEqual(["whatsapp"]);
  expect(
    (await db.booking.findUniqueOrThrow({ where: { id: hold.id } })).status,
  ).toBe("EXPIRED");
  expect(
    (await db.slot.findUniqueOrThrow({ where: { id: holdSlot.id } })).status,
  ).toBe("AVAILABLE");
  expect(
    (await db.deal.findUniqueOrThrow({ where: { id: expired.id } })).status,
  ).toBe("EXPIRED");
  await until(
    async () =>
      (
        await db.workerStatus.findUnique({
          where: { id: "slotswap-background" },
        })
      )?.failed,
    "failed queue monitoring",
  );
}, 120000);
