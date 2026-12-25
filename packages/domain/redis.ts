import Redis from "ioredis";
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

export function disconnectRedis() {
  client?.disconnect();
  client = undefined;
}
