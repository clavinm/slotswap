import { trending } from "@/server/search/activity";
import { suggestions } from "@/server/search/catalogue";
import { discoveryGroups } from "@/server/search/discovery";
import { recentlyViewed } from "@slotswap/domain/search/attribution";
import { viewer } from "@/server/auth";
export async function GET(req: Request) {
  const params = new URL(req.url).searchParams;
  const coordinate = (key: string, bound: number) => {
    const v = params.get(key);
    return v !== null &&
      v.trim() !== "" &&
      Number.isFinite(+v) &&
      Math.abs(+v) <= bound
      ? +v
      : null;
  };
  const user = req.headers.has("cookie") ? await viewer(req.headers) : null;
  const viewed = user ? await recentlyViewed(user.id).catch(() => []) : [];
  const [labels, groups] = await Promise.all([
    trending().catch(() => []),
    discoveryGroups(coordinate("lat", 90), coordinate("lng", 180), viewed),
  ]);
  return Response.json(
    {
      source: labels.length ? "trending" : "catalogue",
      items: labels.length
        ? labels
        : (await suggestions("", "Categories")).map((s) => s.label),
      groups,
    },
    { headers: { "Cache-Control": "private, no-store" } },
  );
}
