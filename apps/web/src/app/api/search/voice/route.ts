import { spokenQuery } from "@slotswap/domain/search/intent";
import { allowance } from "@slotswap/domain/search/budget";
import { regionalVoiceHints, voiceConfig } from "@/server/search/voice-config";
import { metric } from "@/server/search/activity";
import { toFile } from "openai";
import { ai } from "@slotswap/domain/search/provider";
import { boundedBytes, inspectAudio } from "@/server/search/audio";
import { permitted } from "@/server/search/limits";
export async function GET() {
  const { available, maxSeconds, live } = await voiceConfig();
  return Response.json(
    { available, maxSeconds, live },
    { headers: { "Cache-Control": "no-store" } },
  );
}
export async function POST(req: Request) {
  const requestId = crypto.randomUUID();
  const result = (body: object, status: number) =>
    Response.json(
      { ...body, requestId },
      {
        status,
        headers: { "Cache-Control": "no-store", "X-Request-Id": requestId },
      },
    );
  const config = await voiceConfig();
  if (!config.available)
    return result(
      { error: "Voice search is unavailable. You can still type your search." },
      503,
    );
  if (!(await permitted(req, "voice", 4)))
    return result(
      { error: "Voice search is busy. Try again in a minute." },
      429,
    );
  const language = new URL(req.url).searchParams.get("language");
  if (language && !["en", "kn", "hi"].includes(language))
    return result(
      { error: "Choose a supported language or automatic detection." },
      400,
    );
  const type = req.headers.get("content-type") ?? "";
  if (!/^multipart\/form-data;/i.test(type))
    return result({ error: "Upload a recording as multipart audio." }, 415);
  const limit = config.maxBytes;
  let seconds = 0;
  let file: Awaited<ReturnType<typeof toFile>>;
  try {
    const body = await boundedBytes(req, limit + 16384);
    const form = await new Response(new Uint8Array(body), {
      headers: { "content-type": type },
    }).formData();
    const audio = form.get("audio");
    if (
      !(audio instanceof File) ||
      [...form.keys()].length !== 1 ||
      !audio.size
    )
      return result({ error: "Choose one audio recording." }, 400);
    if (audio.size > limit) throw new RangeError();
    const bytes = new Uint8Array(await audio.arrayBuffer());
    const [ext, mime, duration] = await inspectAudio(bytes, config.maxSeconds);
    seconds = duration;
    file = await toFile(bytes, "search." + ext, { type: mime });
  } catch (err) {
    return result(
      { error: "Use a short WebM, WAV, MP3 or M4A audio recording." },
      err instanceof RangeError ? 413 : 422,
    );
  }
  try {
    const meter = await allowance("voice", { audioSeconds: seconds });
    if (!meter)
      return result(
        { error: "Today's transcription limit has been reached." },
        429,
      );
    const start = performance.now();
    await metric("voiceUploads");
    const res = await ai(15000).audio.transcriptions.create(
      {
        file,
        model: config.model,
        ...regionalVoiceHints(config.model),
        ...(language ? { language } : {}),
        response_format: "json",
      },
      { signal: req.signal },
    );
    await meter({ audioSeconds: seconds });
    const transcript = res.text.trim();
    if (!transcript)
      return result({ error: "Couldn't hear you clearly. Try again." }, 422);
    await metric("transcribed", performance.now() - start);
    return result(
      {
        transcript,
        searchQuery: spokenQuery(transcript),
        detectedLanguage:
          "language" in res && typeof res.language === "string"
            ? res.language
            : null,
      },
      200,
    );
  } catch {
    return result(
      {
        error:
          "Transcription is temporarily unavailable. You can retry or type your search.",
      },
      503,
    );
  }
}
