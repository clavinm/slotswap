import { spokenQuery } from "@slotswap/domain/search/intent";
import { OpenAIRealtimeWebSocket } from "openai/realtime/websocket";
import { randomUUID } from "node:crypto";
import { redis } from "@slotswap/domain/redis";
import { allowance } from "@slotswap/domain/search/budget";
import { ai } from "@slotswap/domain/search/provider";
import { regionalVoiceHints, voiceConfig } from "@/server/search/voice-config";
import { boundedBytes } from "@/server/search/audio";
import { permitted } from "@/server/search/limits";

export const runtime = "nodejs";
export const maxDuration = 90;
const bytesPerSecond = 48000; // 24 kHz, mono, signed PCM16.
const channel = (id: string) => "slotswap:search:live:" + id;
const headers = {
  "Cache-Control": "no-store",
  "X-Content-Type-Options": "nosniff",
};

export async function POST(request: Request) {
  const config = await voiceConfig();
  if (!config.live) return new Response(null, { status: 503, headers });
  if (!(await permitted(request, "live-voice", 3)))
    return new Response(null, { status: 429, headers });
  const language = new URL(request.url).searchParams.get("language");
  if (language && !["kn", "hi", "en"].includes(language))
    return new Response(null, { status: 400, headers });
  const settle = await allowance("voice", {
    liveSeconds: config.maxSeconds,
  }).catch(() => null);
  if (!settle) return new Response(null, { status: 429, headers });
  const topic = channel(randomUUID());
  const sub = redis().duplicate({ lazyConnect: true });
  const encoder = new TextEncoder();
  let close = () => {};
  const body = new ReadableStream<Uint8Array>({
    async start(controller) {
      let socket: OpenAIRealtimeWebSocket | undefined;
      let ended = false,
        committed = false,
        bytes = 0;
      const send = (message: object) => {
        if (!ended)
          controller.enqueue(encoder.encode(JSON.stringify(message) + "\n"));
      };
      const timeout = setTimeout(
        () => close(),
        (config.maxSeconds + 10) * 1000,
      );
      close = () => {
        if (ended) return;
        ended = true;
        clearTimeout(timeout);
        request.signal.removeEventListener("abort", close);
        sub.disconnect();
        try {
          socket?.close();
        } catch {}
        try {
          controller.close();
        } catch {
          /* Response already cancelled. */
        }
      };
      request.signal.addEventListener("abort", close, { once: true });
      if (request.signal.aborted) {
        close();
        return;
      }
      try {
        sub.on("error", close);
        await sub.subscribe(topic);
        if (ended) return;
        socket = new OpenAIRealtimeWebSocket({ intent: "transcription" }, ai());
        const ws = socket;
        const model =
          process.env.OPENAI_REALTIME_TRANSCRIPTION_MODEL ||
          "gpt-live-transcribe";
        ws.on("error", close);
        ws.socket.addEventListener("close", close);
        ws.socket.addEventListener("open", () =>
          ws.send({
            type: "session.update",
            session: {
              type: "transcription",
              audio: {
                input: {
                  format: { type: "audio/pcm", rate: 24000 },
                  transcription: {
                    model,
                    ...regionalVoiceHints(model),
                    ...(language ? { languages: [language] } : {}),
                  },
                  turn_detection: null,
                },
              },
            },
          }),
        );
        ws.on("session.updated", () =>
          send({ session: topic.slice(topic.lastIndexOf(":") + 1) }),
        );
        ws.on("conversation.item.input_audio_transcription.delta", (e) =>
          send({ delta: e.delta }),
        );
        ws.on("conversation.item.input_audio_transcription.completed", (e) => {
          send({
            transcript: e.transcript,
            searchQuery: spokenQuery(e.transcript),
          });
          void settle({ liveSeconds: bytes / bytesPerSecond }).catch(() => {});
          close();
        });
        sub.on("message", (_topic, message) => {
          if (ended) return;
          if (message === "cancel") {
            close();
            return;
          }
          if (committed) return;
          if (message === "finish") {
            committed = true;
            if (bytes < 4800) {
              close();
              return;
            }
            ws.send({ type: "input_audio_buffer.commit" });
            return;
          }
          const size = Buffer.byteLength(message, "base64");
          if (bytes + size > config.maxSeconds * bytesPerSecond) {
            close();
            return;
          }
          bytes += size;
          ws.send({ type: "input_audio_buffer.append", audio: message });
        });
      } catch {
        close();
      }
    },
    cancel() {
      close();
    },
  });
  return new Response(body, {
    headers: {
      ...headers,
      "Content-Type": "application/x-ndjson",
      "X-Accel-Buffering": "no",
    },
  });
}

// A random capability is communicated only over the initiating private stream.
// Redis pub/sub forwards bounded audio in memory across web replicas.
export async function PATCH(request: Request) {
  if (request.headers.get("sec-fetch-site") === "cross-site")
    return new Response(null, { status: 403, headers });
  const token = request.headers.get("x-voice-session") || "";
  if (!/^[a-f\d]{8}-(?:[a-f\d]{4}-){3}[a-f\d]{12}$/i.test(token))
    return new Response(null, { status: 400, headers });
  const action = new URL(request.url).searchParams.get("action");
  let message: string;
  if (action === "finish" || action === "cancel") message = action;
  else {
    if (
      action ||
      request.headers.get("content-type") !== "application/octet-stream"
    )
      return new Response(null, { status: 415, headers });
    try {
      const chunk = await boundedBytes(request, 48000);
      if (!chunk.length || chunk.length % 2)
        return new Response(null, { status: 400, headers });
      message = chunk.toString("base64");
    } catch {
      return new Response(null, { status: 413, headers });
    }
  }
  const delivered = await redis()
    .publish(channel(token), message)
    .catch(() => 0);
  return new Response(null, { status: delivered ? 204 : 410, headers });
}
