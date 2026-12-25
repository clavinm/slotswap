import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
import {
  normalize,
  parseIntent,
  termsFor,
} from "@slotswap/domain/search/intent";
import { prefixMatches } from "@slotswap/domain/search/provider";
import { metric } from "./activity";
import { publicSlot } from "../marketplace/public-inventory";

type Labels = { group: string; label: string; category: string | null }[];
const cache = new Map<
  string,
  { version: string; until: number; labels: Labels }
>();
export async function suggestions(
  query: string,
  group?: string,
): Promise<Labels> {
  const q = normalize(query);
  const key = (group ?? "all") + "|" + q;
  // Only reuse public labels while the transactional outbox is empty. xmin changes
  // when the worker acknowledges updates, including a write between two reads.
  const [state] = await database().$queryRaw<
    { version: string | null; boundary: Date | null }[]
  >`
    SELECT CASE WHEN "trackChanges" AND NOT EXISTS(SELECT 1 FROM "SearchChange") THEN xmin::text END AS version,
      (SELECT min("startsAt") FROM "Slot" WHERE status='AVAILABLE' AND "startsAt">now()) AS boundary FROM "SearchControl" WHERE id=1`;
  const found = cache.get(key);
  if (found && found.version === state?.version && found.until > Date.now()) {
    void metric("suggestionCacheHit").catch(() => {});
    return found.labels;
  }
  void metric("suggestionCacheMiss").catch(() => {});
  const labels = await liveSuggestions(q, group);
  if (state?.version) {
    if (cache.size >= 256) cache.delete(cache.keys().next().value!);
    cache.set(key, {
      version: state.version,
      until: Math.min(Date.now() + 5000, state.boundary?.getTime() ?? Infinity),
      labels,
    });
  }
  return labels;
}
async function liveSuggestions(query: string, group?: string) {
  const q = normalize(query),
    words = termsFor(parseIntent(q).keywords || q);
  const preferred = await prefixMatches(q);
  const indexed = preferred.length
    ? Prisma.sql`concat(r.id,':',v.id) IN (${Prisma.join(preferred)})`
    : Prisma.sql`false`;
  const condition = words.map((w) => Prisma.sql`strpos(lower(x.label),${w})>0`);
  const rows = await database().$queryRaw<
    { group: string; label: string; category: string | null }[]
  >`
    WITH catalogue AS (SELECT DISTINCT ${indexed} indexed,b.name business,br.name branch,c.name category,v.name service,r.name facility,br.locality,br.city
      FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
      JOIN "Service" v ON v.id=s."serviceId" JOIN "Category" c ON c.id=v."categoryId" JOIN "Resource" r ON r.id=s."resourceId"
      WHERE s.status='AVAILABLE' AND ${publicSlot}),
    labels AS (SELECT x.kind AS "group",x.label,CASE WHEN count(DISTINCT category)=1 THEN min(category) END AS category,CASE WHEN lower(x.label)=${q} THEN 0 WHEN starts_with(lower(x.label),${q}) THEN 1 ELSE 2 END rank, bool_or(indexed) AS preferred
      FROM catalogue,LATERAL (VALUES ('Businesses',business),('Branches',branch),('Services',service),('Facilities',facility),('Categories',category),('Locations',locality),('Locations',city)) x(kind,label)
      WHERE x.label IS NOT NULL AND (${Prisma.join(condition, " OR ")}) ${group ? Prisma.sql`AND x.kind=${group}` : Prisma.empty} GROUP BY x.kind,x.label)
    SELECT "group",label,category FROM labels ORDER BY rank,preferred DESC,length(label),label,"group" LIMIT 20`;
  return rows;
}
