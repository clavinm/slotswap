import { test, expect } from "@playwright/test";
import {
  createConnection,
  createServer,
  type AddressInfo,
  type Socket,
} from "node:net";
import { spawn, type ChildProcess } from "node:child_process";
import { once } from "node:events";
import { setTimeout as delay } from "node:timers/promises";
import { randomUUID } from "node:crypto";
import { resolve } from "node:path";
import { database } from "@slotswap/database";
import { auth } from "../apps/web/src/server/auth";
import { redis } from "../packages/domain/redis";
import { inventory } from "../packages/domain/tests/fixture";
import { requireTestServices } from "../packages/database/tests/local-target";
requireTestServices();
const origin = "http://127.0.0.1:3478",
  second = "http://127.0.0.1:3479";
const db = database();
let replica: ChildProcess;
let fixture: Awaited<ReturnType<typeof inventory>>;
const sessions: string[] = [];
test.describe.configure({ mode: "serial", timeout: 120000 });
async function session() {
  const signup = await auth().api.signUpEmail({
    asResponse: true,
    body: {
      email: randomUUID() + "@example.test",
      password: randomUUID(),
      name: "Contention fixture",
    },
  });
  expect(signup.ok).toBe(true);
  return signup.headers
    .getSetCookie()
    .map((h) => h.split(";")[0])
    .join("; ");
}
// Only the replica uses this loopback connection, so the outage leaves every other test and service running.
const upstream = new URL(process.env.REDIS_URL!);
const connections = new Set<Socket>();
let offline = false;
const proxy = createServer((socket) => {
  if (offline) {
    socket.destroy();
    return;
  }
  const target = createConnection({
    host: upstream.hostname,
    port: Number(upstream.port) || 6379,
  });
  connections.add(socket);
  socket.pipe(target).pipe(socket);
  socket.on("error", () => target.destroy());
  target.on("error", () => socket.destroy());
  socket.on("close", () => {
    connections.delete(socket);
    target.destroy();
  });
  target.on("close", () => socket.destroy());
});
test.beforeAll(async () => {
  proxy.listen(0, "127.0.0.1");
  await once(proxy, "listening");
  const replicaRedis = new URL(upstream);
  replicaRedis.port = String((proxy.address() as AddressInfo).port);
  // Wait for readiness of this process, never silently reuse an unrelated listener.
  replica = spawn(
    process.execPath,
    [
      resolve("node_modules/next/dist/bin/next"),
      "start",
      "--hostname",
      "127.0.0.1",
      "--port",
      "3479",
    ],
    {
      cwd: resolve("apps/web"),
      env: { ...process.env, REDIS_URL: replicaRedis.toString() },
      stdio: ["ignore", "pipe", "pipe"],
    },
  );
  await new Promise<void>((done, fail) => {
    const timer = setTimeout(
      () => fail(new Error("Second web process did not start.")),
      20000,
    );
    replica.stdout!.on("data", (chunk) => {
      if (String(chunk).includes("Ready")) {
        clearTimeout(timer);
        done();
      }
    });
    replica.once("exit", () => {
      clearTimeout(timer);
      fail(new Error("Second web process exited."));
    });
    replica.once("error", fail);
  });
  fixture = await inventory();
  for (let i = 0; i < 100; i += 4)
    sessions.push(...(await Promise.all(Array.from({ length: 4 }, session))));
});
test.afterAll(async () => {
  if (replica && replica.exitCode === null && replica.signalCode === null) {
    const stopped = once(replica, "exit");
    replica.kill();
    await stopped;
  }
  proxy.close();
  redis().disconnect();
  await db.$disconnect();
});
function submit(slotId: string, index: number, key: string = randomUUID()) {
  return fetch((index % 2 ? second : origin) + "/api/bookings/reserve", {
    method: "POST",
    headers: {
      origin,
      cookie: sessions[index],
      "content-type": "application/json",
      "Idempotency-Key": key,
    },
    body: JSON.stringify({ slotId }),
  }).then(async (response) => ({
    status: response.status,
    body: await response.json(),
  }));
}
for (const expireLease of [false, true]) {
  test(
    expireLease
      ? "100 customers across two web processes after a live lease expires"
      : "100 customers across two web processes competing for one slot",
    async () => {
      const slot = await fixture.slot();
      const attempts: ReturnType<typeof submit>[] = [];
      if (expireLease) {
        // Keep the first request inside its transaction, force its real lease to expire,
        // and observe the other server acquire the replacement before releasing the row.
        const lock = "slotswap:reserve:" + slot.id;
        await db.$transaction(
          async (tx) => {
            await tx.$queryRaw`SELECT id FROM "Slot" WHERE id=${slot.id}::uuid FOR UPDATE`;
            attempts.push(submit(slot.id, 0));
            await expect.poll(() => redis().get(lock)).not.toBeNull();
            const original = await redis().get(lock);
            await redis().pexpire(lock, 10);
            await delay(30);
            attempts.push(submit(slot.id, 1));
            await expect
              .poll(async () => {
                const token = await redis().get(lock);
                return !!token && token !== original;
              })
              .toBe(true);
            for (let i = 2; i < 100; i++) attempts.push(submit(slot.id, i));
          },
          { timeout: 15000 },
        );
      } else {
        for (let i = 0; i < 100; i++) attempts.push(submit(slot.id, i));
      }
      const results = await Promise.all(attempts);
      const wins = results.filter((r) => r.status === 200);
      const conflicts = results.filter(
        (r) => r.status === 409 && r.body.code === "SLOT_UNAVAILABLE",
      );
      expect(wins).toHaveLength(1);
      expect(conflicts).toHaveLength(99);
      const rows = await db.booking.findMany({ where: { slotId: slot.id } });
      expect(rows).toHaveLength(1);
      expect(rows[0]).toMatchObject({
        id: wins[0].body.id,
        status: "RESERVED",
      });
      expect(
        (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
      ).toBe("HELD");
      expect(
        await db.bookingStatusHistory.count({
          where: { bookingId: rows[0].id, status: "RESERVED" },
        }),
      ).toBe(1);
      expect(
        await db.outboxEvent.count({
          where: {
            kind: "booking.reserved",
            payload: { path: ["slotId"], equals: slot.id },
          },
        }),
      ).toBe(1);
      console.log(
        "100 reservations: 1 HTTP 200, 99 HTTP 409, 1 persisted hold.",
      );
    },
  );
}

test("losing the Redis TCP connection returns HTTP 503 and reconnecting permits the same request", async () => {
  const slot = await fixture.slot(),
    key = randomUUID();
  offline = true;
  for (const socket of connections) socket.destroy();
  try {
    expect((await submit(slot.id, 1, key)).status).toBe(503);
    expect(await db.booking.count({ where: { slotId: slot.id } })).toBe(0);
    expect(
      (await db.slot.findUniqueOrThrow({ where: { id: slot.id } })).status,
    ).toBe("AVAILABLE");
  } finally {
    offline = false;
  }
  await expect
    .poll(async () => (await submit(slot.id, 1, key)).status)
    .toBe(200);
  expect(
    await db.booking.count({ where: { slotId: slot.id, status: "RESERVED" } }),
  ).toBe(1);
});
