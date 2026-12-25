import { suggestions } from "@/server/search/catalogue";
import { viewer } from "@/server/auth";
import { metric, recent, trending } from "@/server/search/activity";
import { normalize } from "@slotswap/domain/search/intent";
export async function GET(req: Request) {
  const q = new URL(req.url).searchParams.get("q")?.trim() ?? "";
  if (q.length > 100)
    return Response.json({ error: "Search is too long." }, { status: 400 });
  try {
    const [catalogue, history, popular] = await Promise.all([
      suggestions(q),
      req.headers.has("cookie")
        ? viewer(req.headers)
            .then((actor) => (actor ? recent(actor.id) : []))
            .catch(() => [])
        : [],
      !q ? trending().catch(() => []) : [],
      metric("suggestionRequests").catch(() => {}),
    ]);
    const matches = history
      .filter((label) => normalize(label).startsWith(normalize(q)))
      .slice(0, 2);
    const topic =
      q &&
      catalogue.find((x) => x.group === "Services" || x.group === "Categories");
    const related = topic
      ? [
          { group: "Related", label: topic.label + " near me" },
          { group: "Related", label: topic.label + " today" },
        ]
      : [];
    return Response.json(
      {
        suggestions: [
          ...matches.map((label) => ({ group: "Recent", label })),
          ...popular.slice(0, 3).map((label) => ({ group: "Trending", label })),
          ...catalogue.slice(0, 5),
          ...related,
          ...catalogue.slice(5),
        ],
        requestId: crypto.randomUUID(),
      },
      { headers: { "Cache-Control": "private, no-store" } },
    );
  } catch {
    return Response.json(
      { error: "Suggestions temporarily unavailable." },
      { status: 503 },
    );
  }
}
