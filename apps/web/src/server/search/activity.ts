import { resetAttribution } from "@slotswap/domain/search/attribution";
import { redis } from "@slotswap/domain/redis";
import { digest } from "@slotswap/domain/search/provider";
import { settings } from "@slotswap/domain/search/settings";
import { database } from "@slotswap/database";

const day = (offset = 0) =>
  new Date(Date.now() - offset * 86400000).toISOString().slice(0, 10);
const prefix = "slotswap:search:";
const profile = (id: string) => prefix + "profile:" + digest(id);
const history = (id: string) => prefix + "history:" + digest(id);
export async function profileEnabled(id: string) {
  return (await redis().get(profile(id))) === "1";
}
export async function preferences(id: string, enabled: boolean) {
  await redis().set(profile(id), enabled ? "1" : "0", "EX", 90 * 86400);
  if (!enabled) await clearHistory(id);
}
export async function recent(id: string) {
  const key = history(id);
  await redis().zremrangebyscore(
    key,
    0,
    Date.now() - (await settings()).historyDays * 86400000,
  );
  return redis().zrevrange(key, 0, 9);
}
export async function clearHistory(id: string) {
  await Promise.all([redis().del(history(id)), resetAttribution(id)]);
}
export async function confirmed(q: string, userId: string | undefined) {
  const cfg = await settings();
  if (!userId) return;
  const client = redis(),
    label = q.trim().slice(0, 100);
  if (await profileEnabled(userId)) {
    await client
      .multi()
      .zadd(history(userId), Date.now(), label)
      .zremrangebyrank(history(userId), 0, -11)
      .expire(history(userId), cfg.historyDays * 86400)
      .exec();
  }
  // Only named, currently public categories can become public trends. One vote per account/day.
  const category = await database().category.findFirst({
    where: {
      name: { equals: label, mode: "insensitive" },
      services: {
        some: {
          archivedAt: null,
          branch: { business: { status: "APPROVED", archivedAt: null } },
        },
      },
    },
    select: { name: true },
  });
  if (!category) return;
  const key = prefix + "trend:" + day();
  await client.eval(
    "if redis.call('SET',KEYS[1],1,'EX',86400,'NX') then redis.call('ZINCRBY',KEYS[2],1,ARGV[1]);redis.call('EXPIRE',KEYS[2],691200) end",
    2,
    key + ":" + digest(userId + "|" + category.name),
    key,
    category.name,
  );
}
export async function trending() {
  const { trendThreshold } = await settings();
  const scores = new Map<string, number>();
  for (const [i, rows] of (
    await Promise.all(
      [0, 1, 2].map((i) =>
        redis().zrangebyscore(
          prefix + "trend:" + day(i),
          trendThreshold,
          "+inf",
          "WITHSCORES",
        ),
      ),
    )
  ).entries())
    for (let j = 0; j < rows.length; j += 2)
      scores.set(
        rows[j],
        (scores.get(rows[j]) ?? 0) + Number(rows[j + 1]) * 0.5 ** i,
      );
  return [...scores]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 8)
    .map(([label]) => label);
}
export async function metric(name: string, ms?: number) {
  if (!process.env.REDIS_URL) return;
  const key = prefix + "metrics:" + day(),
    pipe = redis()
      .multi()
      .hincrby(key, name, 1)
      .expire(key, 14 * 86400);
  if (ms !== undefined)
    pipe
      .lpush(key + ":" + name, Math.round(ms))
      .ltrim(key + ":" + name, 0, 999)
      .expire(key + ":" + name, 14 * 86400);
  await pipe.exec().catch(() => {});
}
// Dimension names are fixed internally. Query text and coordinates do not enter these counters.
export async function countFilters(names: string[]) {
  if (!names.length || !process.env.REDIS_URL) return;
  const key = prefix + "filters:" + day();
  const pipe = redis().multi();
  for (const name of names) pipe.hincrby(key, name, 1);
  await pipe
    .expire(key, 14 * 86400)
    .exec()
    .catch(() => {});
}
export async function metrics() {
  const key = prefix + "metrics:" + day();
  const counts = await redis().hgetall(key);
  const times = (await redis().lrange(key + ":results", 0, 999))
    .map(Number)
    .sort((a, b) => a - b);
  const transcriptionTimes = (
    await redis().lrange(key + ":transcribed", 0, 999)
  )
    .map(Number)
    .sort((a, b) => a - b);
  const month = day().slice(0, 7);
  const meter = await redis().hgetall(prefix + "meter:" + month);
  const reserved = Number((await redis().get(prefix + "budget:" + month)) ?? 0);
  return {
    filters: await redis().hgetall(prefix + "filters:" + day()),
    accounts: await redis().pfcount(key + ":accounts"),
    counts,
    meter,
    reserved,
    p95Ms: times.length ? times[Math.ceil(times.length * 0.95) - 1] : null,
    meanMs: times.length
      ? Math.round(times.reduce((sum, ms) => sum + ms, 0) / times.length)
      : null,
    transcriptionP95: transcriptionTimes.length
      ? transcriptionTimes[Math.ceil(transcriptionTimes.length * 0.95) - 1]
      : null,
    samples: times.length,
  };
}
