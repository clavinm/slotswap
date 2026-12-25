import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
let capability: Promise<boolean> | undefined;
function supportsTrigrams() {
  return (capability ??= database().$queryRaw<
    { installed: boolean }[]
  >`SELECT EXISTS(SELECT 1 FROM pg_extension WHERE extname='pg_trgm') installed`
    .then((r) => r[0].installed)
    .catch(() => {
      capability = undefined;
      return false;
    }));
}
// Indexable branches of the union limit fuzzy expansion to previously defined
// public names. Do not turn a prefix of a long sentence into an entire venue.
export async function matchingNames(q: string) {
  if (q.length < 4 || q.length > 80 || /[0-9]/.test(q)) return [];
  const trigram = await supportsTrigrams();
  const lookup = (name: Prisma.Sql) =>
    Prisma.sql`(to_tsvector('simple',${name}) @@ plainto_tsquery('simple',${q}) ${trigram ? Prisma.sql`OR (lower(${name}) % ${q} AND similarity(lower(${name}),${q})>=0.48)` : Prisma.empty})`;
  return database().$queryRaw<{ label: string }[]>`SELECT DISTINCT label FROM (
 SELECT name AS label FROM "Business" WHERE status='APPROVED' AND "archivedAt" IS NULL AND ${lookup(Prisma.sql`name`)}
 UNION ALL SELECT v.name FROM "Service" v JOIN "BusinessBranch" br ON br.id=v."branchId" JOIN "Business" b ON b.id=br."businessId" WHERE b.status='APPROVED' AND b."archivedAt" IS NULL AND v."archivedAt" IS NULL AND ${lookup(Prisma.sql`v.name`)}
 UNION ALL SELECT br.locality FROM "BusinessBranch" br JOIN "Business" b ON b.id=br."businessId" WHERE b.status='APPROVED' AND b."archivedAt" IS NULL AND ${lookup(Prisma.sql`br.locality`)}
 ) names ORDER BY label LIMIT 50`;
}

// A named neighbourhood or city remains a constraint even when vector retrieval
// finds a semantically similar service elsewhere.
export async function namedPlaces(query: string) {
  if (!query.trim()) return [];
  return database().$queryRaw<{ label: string; kind: "city" | "locality" }[]>`
   SELECT DISTINCT lower(place.label) AS label, place.kind
   FROM "BusinessBranch" br JOIN "Business" b ON b.id=br."businessId",
     LATERAL (VALUES (br.locality,'locality'),(br.city,'city')) place(label,kind)
   WHERE b.status='APPROVED' AND b."archivedAt" IS NULL AND length(trim(place.label))>1
     AND strpos(' ' || lower(${query}) || ' ', ' ' || lower(place.label) || ' ')>0`;
}
