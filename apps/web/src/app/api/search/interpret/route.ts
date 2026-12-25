import { beginAttribution } from "@slotswap/domain/search/attribution";
import { viewer } from "@/server/auth";
import { confirmed, metric } from "@/server/search/activity";
import {
  candidates,
  complexQuery,
  interpret,
} from "@slotswap/domain/search/provider";
import { permitted } from "@/server/search/limits";
export async function POST(req: Request) {
  const q = new URL(req.url).searchParams.get("q")?.trim();
  if (!q || q.length > 100)
    return Response.json(
      { error: "Enter a search of up to 100 characters." },
      { status: 400 },
    );
  if (!(await permitted(req, "interpret", 20)))
    return Response.json(
      { error: "Please try again shortly." },
      { status: 429 },
    );
  const actor = await viewer(req.headers);
  await Promise.all([
    confirmed(q, actor?.id).catch(() => {}),
    metric("confirmed"),
  ]);
  const searchId = actor
    ? await beginAttribution(
        actor.id,
        new URL(req.url).searchParams.get("source") === "voice"
          ? "voice"
          : "text",
      ).catch(() => undefined)
    : undefined;
  const intent = await interpret(q, true);
  if (intent.keywords && process.env.OPENSEARCH_URL && complexQuery(q))
    await candidates(intent.keywords, true);
  return Response.json(
    { intent, searchId },
    { headers: { "Cache-Control": "no-store" } },
  );
}
