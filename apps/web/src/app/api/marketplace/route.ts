import { parseFilters } from "@/features/marketplace/query";
import { search } from "@/server/marketplace/search";
export async function GET(req: Request) {
  const params = new URL(req.url).searchParams;
  const input = parseFilters(
    Object.fromEntries(
      [...new Set(params.keys())].map((k) => [
        k,
        params.getAll(k).length === 1 ? params.get(k)! : params.getAll(k),
      ]),
    ),
  );
  const headers = { "Cache-Control": "no-store" };
  if (!input.success)
    return Response.json(
      { error: "Check the marketplace filters." },
      { status: 400, headers },
    );
  try {
    return Response.json(await search(input.data), { headers });
  } catch {
    return Response.json(
      { error: "Marketplace temporarily unavailable." },
      { status: 503, headers },
    );
  }
}
