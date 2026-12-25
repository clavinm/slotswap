import { randomUUID, createHash } from "node:crypto";
import { redis } from "../redis";
import { database } from "@slotswap/database";
const prefix = "slotswap:search:";
const hash = (s: string) => createHash("sha256").update(s).digest("hex");
const user = (id: string) => hash(id);
const consent = (id: string) => prefix + "profile:" + user(id);
const epoch = (id: string) => prefix + "attribution-generation:" + user(id);
const counters = (day: string) => prefix + "metrics:" + day;
export async function resetAttribution(id: string) {
  await redis()
    .multi()
    .set(epoch(id), randomUUID(), "EX", 86400)
    .del(prefix + "viewed:" + user(id))
    .exec();
}
export async function beginAttribution(id: string, source: "voice" | "text") {
  if ((await redis().get(consent(id))) !== "1") return;
  const generation = (await redis().get(epoch(id))) ?? "initial";
  const day = new Date().toISOString().slice(0, 10),
    token = randomUUID();
  const cohort = JSON.stringify({ generation, key: token, day, source });
  await redis()
    .multi()
    .eval(
      "if not redis.call('GET',KEYS[1]) then redis.call('HINCRBY',KEYS[2],'sessions',1) end; redis.call('SET',KEYS[1],1,'EX',1800)",
      2,
      prefix + "active:" + user(id),
      counters(day),
    )
    .set(prefix + "visit:" + user(id) + ":" + token, cohort, "EX", 1800)
    .hincrby(counters(day), source + "Searches", 1)
    .expire(counters(day), 14 * 86400)
    .pfadd(counters(day) + ":accounts", user(id))
    .expire(counters(day) + ":accounts", 14 * 86400)
    .exec();
  return token;
}
export async function recentlyViewed(id: string) {
  if ((await redis().get(consent(id))) !== "1") return [];
  return redis().zrevrange(prefix + "viewed:" + user(id), 0, 9);
}
export async function resultClick(id: string, token: string, slot: string) {
  const [visit, enabled, generation] = await redis().mget(
    prefix + "visit:" + user(id) + ":" + token,
    consent(id),
    epoch(id),
  );
  if (!visit || enabled !== "1") return;
  const cohort = JSON.parse(visit);
  if (cohort.generation !== (generation ?? "initial")) return;
  const result = await database().slot.findUnique({
    where: { id: slot },
    select: {
      service: { select: { branch: { select: { businessId: true } } } },
    },
  });
  await redis().eval(
    `
 if redis.call('GET',KEYS[5])~='1' or (redis.call('GET',KEYS[6]) or 'initial')~=ARGV[5] then return end
 if ARGV[3]~='' then redis.call('ZADD',KEYS[4],ARGV[4],ARGV[3]);redis.call('ZREMRANGEBYRANK',KEYS[4],0,-11);redis.call('EXPIRE',KEYS[4],86400) end
 redis.call('SET',KEYS[1],ARGV[1],'EX',1800)
 if redis.call('SET',KEYS[2],1,'EX',1800,'NX') then redis.call('HINCRBY',KEYS[3],ARGV[2],1) end`,
    6,
    prefix + "click:" + hash(id + "|" + slot),
    prefix + "clicked:" + token,
    counters(cohort.day),
    prefix + "viewed:" + user(id),
    consent(id),
    epoch(id),
    JSON.stringify({ ...cohort, at: Date.now() }),
    cohort.source + "Clicked",
    result?.service.branch.businessId ?? "",
    Date.now(),
    cohort.generation,
  );
}
// Observe a delivered confirmation. Booking and notification success are independent of analytics.
export async function observeConfirmation(eventId: string) {
  const event = await database().outboxEvent.findFirst({
    where: { id: eventId, kind: "booking.confirmed" },
    select: { payload: true },
  });
  const payload = event?.payload;
  if (
    !payload ||
    typeof payload !== "object" ||
    Array.isArray(payload) ||
    typeof payload.bookingId !== "string"
  )
    return;
  const booking = await database().booking.findUnique({
    where: { id: payload.bookingId },
    select: { customerId: true, slotId: true, createdAt: true },
  });
  if (!booking) return;
  const id = booking.customerId;
  const [visit, enabled, generation] = await redis().mget(
    prefix + "click:" + hash(id + "|" + booking.slotId),
    consent(id),
    epoch(id),
  );
  if (!visit || enabled !== "1") return;
  const click = JSON.parse(visit);
  if (
    click.generation !== (generation ?? "initial") ||
    booking.createdAt.getTime() < click.at
  )
    return;
  await redis().eval(
    "if redis.call('SET',KEYS[1],1,'EX',1209600,'NX') then redis.call('HINCRBY',KEYS[2],ARGV[1],1) end",
    2,
    prefix + "converted:" + click.key,
    counters(click.day),
    click.source + "Converted",
  );
}
