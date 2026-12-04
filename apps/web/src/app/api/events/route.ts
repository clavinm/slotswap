import { z } from "zod";
import { viewer } from "@/server/auth";
import { database } from "@slotswap/database";
import { ownerScope } from "@/server/businesses";
import { subscribe } from "@/server/live-events";
import { liveViews, type LiveEvent, type LivePayload } from "@/lib/live-events";
export const runtime = "nodejs";
export const dynamic = "force-dynamic";
const parameters = z.discriminatedUnion("scope", [
  z.strictObject({ scope: z.literal("business"), businessId: z.uuid() }),
  z.strictObject({ scope: z.enum(["marketplace", "feed", "personal"]) }),
]);
const headers = {
  "Content-Type": "text/event-stream; charset=utf-8",
  "Cache-Control": "private, no-store, no-transform",
  "X-Accel-Buffering": "no",
  Vary: "Cookie, Origin",
};
const encoder = new TextEncoder();
const failure = (status: number) =>
  new Response(null, { status, headers: { "Cache-Control": "no-store" } });
// Returning a valid, closed SSE stream lets native EventSource retry temporary outages.
const retry = () => new Response("retry: 1500\n\n", { headers });
async function stream(request: Request) {
  const origin = request.headers.get("origin");
  if (
    (origin && origin !== process.env.BETTER_AUTH_URL) ||
    request.headers.get("sec-fetch-site") === "cross-site"
  )
    return failure(403);
  const params = new URL(request.url).searchParams;
  const query = parameters.safeParse(Object.fromEntries(params));
  if (!query.success || params.size !== Object.keys(query.data).length)
    return failure(400);
  const { scope } = query.data;
  const businessId =
    query.data.scope === "business" ? query.data.businessId : null;
  const topics = new Set<string>();
  if (scope === "marketplace" || scope === "feed") topics.add("marketplace");
  let userId: string | undefined;
  async function access() {
    if (scope === "marketplace") return 200;
    const actor = await viewer(request.headers);
    if (!actor || (userId && actor.id !== userId)) return 401;
    if (businessId) {
      if (actor.role !== "OWNER") return 403;
      if (
        !(await database().business.findFirst({
          where: { id: businessId, ...ownerScope(actor.id) },
          select: { id: true },
        }))
      )
        return 404;
    }
    userId = actor.id;
    return 200;
  }
  try {
    const status = await access();
    if (status !== 200) return failure(status);
  } catch {
    return request.method === "HEAD" ? failure(503) : retry();
  }
  if (request.method === "HEAD") return failure(204);
  if (userId) topics.add("user/" + userId);
  if (businessId) topics.add("business/" + businessId);

  let dispose = () => {};
  const body = new ReadableStream<Uint8Array>(
    {
      start(controller) {
        let closed = false,
          checking = false,
          unsubscribe: (() => void) | undefined;
        let heartbeat: ReturnType<typeof setInterval> | undefined,
          timer: ReturnType<typeof setTimeout> | undefined;
        const pending = new Set<LiveEvent>();
        function close() {
          if (closed) return;
          closed = true;
          unsubscribe?.();
          clearTimeout(timer);
          clearInterval(heartbeat);
          request.signal.removeEventListener("abort", close);
          try {
            controller.close();
          } catch {
            /* The request may already have cancelled its stream. */
          }
        }
        dispose = close;
        function write(frame: string) {
          if (closed) return;
          if ((controller.desiredSize ?? 0) <= 0) {
            close();
            return;
          }
          controller.enqueue(encoder.encode(frame));
        }
        async function flush() {
          if (closed || checking) return;
          checking = true;
          try {
            if ((await access()) !== 200) {
              write("event: access.changed\ndata: {}\n\n");
              close();
              return;
            }
            // One chunk even when a transaction changes several views.
            const frames = Array.from(
              pending,
              (event) =>
                "event: " +
                event +
                "\ndata: " +
                JSON.stringify({
                  view: liveViews[event],
                } satisfies LivePayload) +
                "\n\n",
            ).join("");
            pending.clear();
            write(frames || ": heartbeat\n\n");
          } catch {
            close();
          } finally {
            checking = false;
          }
        }
        if (request.signal.aborted) {
          close();
          return;
        }
        request.signal.addEventListener("abort", close, { once: true });
        write("retry: 1500\n\n");
        void subscribe({
          topics,
          disconnect: close,
          signal(event) {
            pending.add(event);
            if (!timer)
              timer = setTimeout(() => {
                timer = undefined;
                void flush();
              }, 75);
          },
        })
          .then((stop) => {
            if (closed) {
              stop();
              return;
            }
            unsubscribe = stop;
            write("event: sync\ndata: {}\n\n");
            heartbeat = setInterval(() => void flush(), 15000);
          })
          .catch(close);
      },
      cancel() {
        dispose();
      },
    },
    { highWaterMark: 16 },
  );
  return new Response(body, { headers });
}

export { stream as GET, stream as HEAD };
