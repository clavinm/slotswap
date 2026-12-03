import Redis from "ioredis";
import { createHash } from "node:crypto";
let client: Redis | undefined;
export function redis() {
  if (!process.env.REDIS_URL) throw new Error("Configure REDIS_URL.");
  if (!client) {
    client = new Redis(process.env.REDIS_URL, {
      lazyConnect: true,
      maxRetriesPerRequest: 1,
      connectTimeout: 2000,
      commandTimeout: 3000,
    });
    client.on("error", () => {
      /* Callers handle command failure without logging the endpoint. */
    });
  }
  return client;
}
export async function consume(
  key: string,
  { window, max }: { window: number; max: number },
) {
  const hashed = createHash("sha256").update(key).digest("hex");
  const [count, ttl] = (await redis().eval(
    "local n=redis.call('INCR',KEYS[1]); if n==1 then redis.call('EXPIRE',KEYS[1],ARGV[1]) end; return {n,redis.call('TTL',KEYS[1])}",
    1,
    "slotswap:auth:limit:" + hashed,
    window,
  )) as [number, number];
  return { allowed: count <= max, retryAfter: count <= max ? null : ttl };
}
