import { MARKETPLACE_PAGE_SIZE, parseFilters } from "@/features/marketplace/query";
import { venueGuide } from "../marketplace/venue-guide";
import { cardDetails } from "../marketplace/card-details";
import { search } from "../marketplace/search";
import { normalize } from "@slotswap/domain/search/intent";
import { viewer } from "../auth";
import { profileEnabled } from "./activity";

export async function resultResponse(req: Request, discovery: boolean) {
  const params = new URL(req.url).searchParams,
    headers = { "Cache-Control": "no-store" };
  const input = parseFilters(
    Object.fromEntries(
      [...new Set(params.keys())].map((k) => [
        k,
        params.getAll(k).length === 1 ? params.get(k)! : params.getAll(k),
      ]),
    ),
  );
  if (!input.success)
    return Response.json(
      { error: "Check the marketplace filters." },
      { status: 400, headers },
    );
  try {
    const start = performance.now(),
      f = input.data;
    const actor = discovery && f.q ? await viewer(req.headers) : null;
    if (discovery && f.q && !params.has("sort")) f.sort = "relevance";
    const personalId =
      actor && (await profileEnabled(actor.id).catch(() => false))
        ? actor.id
        : undefined;
    const result = await search(f, {}, MARKETPLACE_PAGE_SIZE, {
      grouped: discovery && params.get("grouped") === "true",
      personalId,
    });
    const details = await cardDetails(result.items, actor);
    const items = result.items.map((item) => ({
      ...item,
      rating: details.get(item.businessId)?.rating,
      reviewCount: details.get(item.businessId)?.reviewCount ?? 0,
    }));
    const guide = venueGuide(f, result.intent);
    if (!discovery)
      return Response.json(
        {
          items,
          guide,
          total: result.total,
          page: result.page,
          pages: result.pages,
        },
        { headers },
      );
    const normalizedQuery = normalize(f.q);
    return Response.json(
      {
        ...result,
        guide,
        items,
        originalQuery: f.q,
        normalizedQuery,
        appliedFilters: f,
        businesses: [
          ...new Map(
            items.map((i) => [
              i.businessId,
              { id: i.businessId, name: i.business },
            ]),
          ).values(),
        ],
        services: [...new Set(items.map((i) => i.service))],
        categories: [...new Set(items.map((i) => i.category))],
        relatedSearches: [
          ...new Set(
            items
              .flatMap((i) => [i.service, i.category, i.locality])
              .filter((label) => normalize(label) !== normalizedQuery),
          ),
        ].slice(0, 6),
        requestId: crypto.randomUUID(),
        executionMs: Math.round(performance.now() - start),
      },
      { headers },
    );
  } catch {
    return Response.json(
      { error: "Marketplace temporarily unavailable." },
      { status: 503, headers },
    );
  }
}
