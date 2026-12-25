import { disconnectRedis } from "@slotswap/domain/redis";
import { observeConfirmation } from "@slotswap/domain/search/attribution";
import { syncIndex } from "@slotswap/domain/search/indexer";
import { Queue, Worker } from "bullmq";
import { database, isHostedDemoDatabase } from "@slotswap/database";
import { reconcileExpired } from "@slotswap/domain";
import { reconcilePayments } from "@slotswap/domain/payments";
import { reconcileCampaigns } from "@slotswap/domain/campaigns";
import { expireDeals } from "@slotswap/domain/recovery";
import {
  processEvent,
  refreshDealPrices,
} from "@slotswap/domain/notifications";

if (
  process.argv.includes("--hosted-demo") &&
  (!isHostedDemoDatabase() ||
    process.env.PAYMENT_GATEWAY !== "local-simulation")
) {
  throw new Error(
    "The hosted demo worker requires the slotswap_demo database and simulated payments.",
  );
}
const url = process.env.REDIS_URL;
if (!url) throw new Error("Worker requires a configured Redis connection.");
const connection = { url, maxRetriesPerRequest: null };
const name = "slotswap-background";
const retry = {
  attempts: 4,
  backoff: { type: "exponential", delay: 1000 },
  removeOnComplete: { count: 500 },
  removeOnFail: false,
};
const queue = new Queue(name, { connection, defaultJobOptions: retry });
const db = database();
const test = process.env.NODE_ENV === "test";
function unavailable() {
  console.error("Background queue connection interrupted.");
}
queue.on("error", unavailable);

async function dispatch() {
  // A crashed dispatcher loses only its lease. PostgreSQL retains the original event.
  const due = await db.$queryRaw<{ id: string }[]>`WITH due AS (
    SELECT id FROM "OutboxEvent" WHERE "failedAt" IS NULL AND "deliveredAt" IS NULL AND "dispatchAfter"<=clock_timestamp()
    ORDER BY "dispatchAfter","createdAt" LIMIT 100 FOR UPDATE SKIP LOCKED)
    UPDATE "OutboxEvent" e SET "dispatchAfter"=clock_timestamp()+interval '30 seconds' FROM due WHERE e.id=due.id RETURNING e.id`;
  for (const { id } of due) {
    const job = await queue.add("deliver", { id }, { jobId: "event-" + id });
    if ((await job.getState()) === "failed") {
      const failed = await queue.getJob(job.id!);
      await db.outboxEvent.updateMany({
        where: { id, deliveredAt: null, failedAt: null },
        data: {
          failedAt: new Date(),
          attempts: failed?.attemptsMade ?? retry.attempts,
        },
      });
    }
  }
  const counts = await queue.getJobCounts(
    "waiting",
    "active",
    "delayed",
    "failed",
  );
  const status = {
    seenAt: new Date(),
    waiting: counts.waiting,
    active: counts.active,
    delayed: counts.delayed,
    failed: counts.failed,
  };
  await db.workerStatus.upsert({
    where: { id: name },
    create: { id: name, ...status },
    update: status,
  });
}
const worker = new Worker(
  name,
  async (job) => {
    if (job.name === "search-sync" || job.name === "search-rebuild")
      return syncIndex(job.name === "search-rebuild");
    if (job.name === "dispatch") return dispatch();
    if (job.name === "reconcile") {
      await reconcileExpired();
      await expireDeals();
      await reconcileCampaigns();
      await reconcilePayments();
      await refreshDealPrices();
      return;
    }
    if (job.name !== "deliver") throw new Error("Unknown background job.");
    try {
      await processEvent(job.data.id);
      await observeConfirmation(job.data.id).catch(() => {});
    } catch {
      const attempt = job.attemptsMade + 1;
      await db.outboxEvent.updateMany({
        where: { id: job.data.id, deliveredAt: null, failedAt: null },
        data: {
          attempts: attempt,
          failedAt: attempt >= retry.attempts ? new Date() : undefined,
        },
      });
      throw new Error("Event delivery failed.");
    }
  },
  {
    connection,
    concurrency: 4,
    ...(test ? { lockDuration: 2000, stalledInterval: 1000 } : {}),
  },
);
worker.on("error", unavailable);
worker.on("failed", (job) =>
  console.error(
    JSON.stringify({
      event: "job.failed",
      id: job?.id,
      name: job?.name,
      attempt: job?.attemptsMade,
    }),
  ),
);

async function start() {
  if (process.env.OPENSEARCH_URL)
    await queue.upsertJobScheduler(
      "catalogue-sync",
      { every: 5000 },
      { name: "search-sync", opts: retry },
    );
  await queue.upsertJobScheduler(
    "outbox",
    { every: test ? 500 : 2000 },
    { name: "dispatch", opts: retry },
  );
  await queue.upsertJobScheduler(
    "reconciliation",
    { every: test ? 2000 : 15000 },
    { name: "reconcile", opts: retry },
  );
  await queue.add("reconcile", {});
  await queue.add("dispatch", {});
}
async function stop() {
  await worker.close();
  await queue.close();
  disconnectRedis();
  await db.$disconnect();
}
process.once("SIGTERM", () => void stop());
process.once("SIGINT", () => void stop());
start().catch(async () => {
  console.error("Worker startup failed.");
  process.exitCode = 1;
  await stop();
});
