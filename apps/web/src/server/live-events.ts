import { Client } from "pg";
import { liveEvents, type LiveEvent } from "@/lib/live-events";

type Subscriber = {
  topics: Set<string>;
  signal: (event: LiveEvent) => void;
  disconnect: () => void;
};
type Listener = {
  client: Client;
  ready: Promise<unknown>;
  subscribers: Set<Subscriber>;
};
let current: Listener | undefined;

// Each web process listens on a single dedicated PostgreSQL session. The command pool
// can use transaction pooling independently. A lost listener invalidates every stream.
function listen() {
  const url = process.env.DIRECT_DATABASE_URL || process.env.DATABASE_URL;
  if (!url) throw new Error("Live updates require a database connection.");
  const client = new Client({
    connectionString: url,
    connectionTimeoutMillis: 3000,
    keepAlive: true,
  });
  const subscribers = new Set<Subscriber>();
  function lost() {
    if (current?.client === client) current = undefined;
    for (const subscriber of subscribers) subscriber.disconnect();
    subscribers.clear();
  }
  client.on("error", lost);
  client.on("end", lost);
  client.on("notification", ({ payload }) => {
    if (!payload) return;
    try {
      const frame: unknown = JSON.parse(payload);
      if (!Array.isArray(frame) || frame.length !== 2) return;
      const [topic, event] = frame;
      if (typeof topic !== "string" || !liveEvents.includes(event)) return;
      for (const subscriber of subscribers)
        if (subscriber.topics.has(topic)) subscriber.signal(event);
    } catch {
      /* Ignore unrecognized messages on the internal channel. */
    }
  });
  const ready = client
    .connect()
    .then(() => client.query("LISTEN slotswap_live"))
    .catch(async () => {
      lost();
      await client.end().catch(() => {});
      throw new Error("Live updates unavailable.");
    });
  current = { client, ready, subscribers };
  return current;
}
export async function subscribe(subscriber: Subscriber) {
  const listener = current ?? listen();
  await listener.ready;
  if (current !== listener) throw new Error("Live connection interrupted.");
  listener.subscribers.add(subscriber);
  return () => {
    listener.subscribers.delete(subscriber);
    if (current === listener && listener.subscribers.size === 0) {
      current = undefined;
      void listener.client.end().catch(() => {});
    }
  };
}
