import { database } from "@slotswap/database";
import { settings } from "./settings";
import { Prisma } from "@prisma/client";
import {
  digest,
  dimensions,
  embeddingModel,
  enabled,
  indexAlias,
  indexClient,
  vectors,
} from "./provider";

type Doc = {
  id: string;
  branchId: string;
  business: string;
  branch: string;
  category: string;
  service: string;
  resource: string;
  locality: string;
  city: string | null;
  lat: number;
  lon: number;
  capacity: number;
  price: number;
  available: number;
  earliest: Date;
  discount: number;
};
const documentQuery = (
  branches: string[],
) => Prisma.sql`SELECT concat(r.id,':',v.id) AS id,br.id::text AS "branchId",b.name business,br.name branch,br.locality,br.city,br.latitude lat,br.longitude lon,v.name service,r.name resource,c.name category,r.capacity,coalesce(r."pricePaise",v."pricePaise") price,count(DISTINCT s.id)::int available,min(s."startsAt") earliest, coalesce(max(floor(10000.0*(d."originalPaise"-d."pricePaise")/nullif(d."originalPaise",0))),0)::int discount
FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId" JOIN "Resource" r ON r.id=s."resourceId" JOIN "Service" v ON v.id=s."serviceId" JOIN "Category" c ON c.id=v."categoryId" LEFT JOIN "Deal" d ON d."slotId"=s.id AND d.status='ACTIVE' AND d."cutoffAt">now()
WHERE ${branches.length ? Prisma.sql`br.id IN (${Prisma.join(branches.map((id) => Prisma.sql`${id}::uuid`))}) AND` : Prisma.empty} s.status='AVAILABLE' AND s."startsAt">now() AND s."retiredAt" IS NULL AND b.status='APPROVED' AND b."archivedAt" IS NULL AND v."archivedAt" IS NULL AND r."archivedAt" IS NULL GROUP BY r.id,v.id,b.id,br.id,c.id`;
export async function syncIndex(rebuild = false) {
  const os = indexClient();
  if (!os) throw new Error("Set OPENSEARCH_URL.");
  // Serialize snapshot writers across workers and admin rebuilds. A failed build keeps the previous alias.
  return database().$transaction(
    async (tx) => {
      const [lock] = await tx.$queryRaw<
        { acquired: boolean }[]
      >`SELECT pg_try_advisory_xact_lock(782324901) acquired`;
      if (!lock.acquired) return;
      const exists = (await os.indices.existsAlias({ name: indexAlias })).body;
      const [control] = await tx.$queryRaw<
        { rebuildRequested: boolean; lastSyncAt: Date | null }[]
      >`SELECT "rebuildRequested","lastSyncAt" FROM "SearchControl" WHERE id=1`;
      const semantic =
        enabled("AI_SEMANTIC_SEARCH_ENABLED") &&
        (await settings()).features.semantic;
      const version =
        "branch-v2|" +
        (semantic ? embeddingModel() + ":" + dimensions() : "lexical");
      const mapping = exists
        ? (await os.indices.getMapping({ index: indexAlias })).body
        : undefined;
      const oldVersion = mapping
        ? Object.values(mapping)[0]?.mappings?._meta?.version
        : null;
      const create =
        rebuild ||
        control.rebuildRequested ||
        !exists ||
        oldVersion !== version;
      const index = create ? indexAlias + "-v1-" + Date.now() : indexAlias;
      if (create)
        await os.indices.create({
          index,
          body: {
            settings: {
              ...(semantic ? { "index.knn": true } : {}),
              number_of_shards: 1,
              number_of_replicas: Number(process.env.OPENSEARCH_REPLICAS ?? 0),
              analysis: {
                filter: {
                  prefix: { type: "edge_ngram", min_gram: 2, max_gram: 16 },
                  aliases: {
                    type: "synonym",
                    synonyms: [
                      "shuttle, badminton",
                      "mangalore, mangaluru",
                      "gym, workout, fitness",
                    ],
                  },
                },
                analyzer: {
                  catalog: {
                    type: "custom",
                    tokenizer: "standard",
                    filter: ["lowercase", "asciifolding", "aliases"],
                  },
                  prefix: {
                    type: "custom",
                    tokenizer: "standard",
                    filter: ["lowercase", "asciifolding", "prefix"],
                  },
                },
              },
            },
            mappings: {
              _meta: { version },
              properties: {
                branchId: { type: "keyword" },
                text: {
                  type: "text",
                  analyzer: "catalog",
                  fields: {
                    prefix: {
                      type: "text",
                      analyzer: "prefix",
                      search_analyzer: "standard",
                    },
                  },
                },
                location: { type: "geo_point" },
                model: { type: "keyword" },
                hash: { type: "keyword" },
                price: { type: "integer" },
                capacity: { type: "integer" },
                discount: { type: "integer" },
                earliest: { type: "date" },
                available: { type: "integer" },
                ...(semantic
                  ? {
                      vector: {
                        type: "knn_vector" as const,
                        dimension: dimensions(),
                        method: {
                          name: "hnsw",
                          engine: "lucene",
                          space_type: "cosinesimil",
                        },
                      },
                    }
                  : {}),
              },
            },
          },
        });
      const changes = await tx.$queryRaw<
        { scope: string }[]
      >`SELECT DISTINCT scope FROM "SearchChange"`;
      // Reconcile time-driven changes even when the catalogue has had no writes.
      const full =
        create ||
        !control.lastSyncAt ||
        Date.now() - control.lastSyncAt.getTime() > 60000 ||
        changes.some((x) => x.scope === "*");
      if (!full && !changes.length) return;
      const branches = full ? [] : changes.map((x) => x.scope);
      const docs = await tx.$queryRaw<Doc[]>(documentQuery(branches));
      const epoch = Date.now();
      for (let i = 0; i < docs.length; i += 64) {
        const batch = docs.slice(i, i + 64);
        const texts = batch.map((d) =>
          [
            d.business,
            d.branch,
            d.locality,
            d.city,
            d.service,
            d.resource,
            d.category,
          ]
            .filter(Boolean)
            .join(" · "),
        );
        const old = await os.mget({
          index,
          body: { ids: batch.map((d) => d.id) },
          _source_includes: ["hash", "model"],
        });
        const model = semantic
          ? embeddingModel() + ":" + dimensions()
          : "lexical";
        const updates = batch
          .map((doc, j) => ({
            doc,
            text: texts[j],
            hash: digest(JSON.stringify(doc) + model),
            old: old.body.docs[j],
          }))
          .filter(
            (x) =>
              !("_source" in x.old) ||
              x.old._source?.hash !== x.hash ||
              x.old._source?.model !== model,
          );
        const vec =
          updates.length && model !== "lexical"
            ? await vectors(updates.map((x) => x.text)).catch(() => [])
            : [];
        if (updates.length) {
          const res = await os.bulk({
            body: updates.flatMap(({ doc, text, hash }, j) => [
              { index: { _index: index, _id: doc.id } },
              {
                ...doc,
                text,
                hash,
                model: vec[j] ? model : "lexical",
                location: { lat: doc.lat, lon: doc.lon },
                ...(vec[j] ? { vector: vec[j] } : {}),
              },
            ]),
          });
          if (res.body.errors)
            throw new Error("Catalogue bulk indexing failed.");
        }
      }
      // Remove retired pairs using a bounded scroll, including the all-empty catalogue.
      const active = new Set(docs.map((d) => d.id));
      let page = (
        await os.search({
          index,
          scroll: "1m",
          body: {
            size: 500,
            _source: false,
            sort: ["_doc"],
            ...(branches.length
              ? { query: { terms: { branchId: branches } } }
              : {}),
          },
        })
      ).body;
      try {
        while (page.hits.hits.length) {
          const stale = page.hits.hits.flatMap((h) =>
            h._id && !active.has(h._id)
              ? [{ delete: { _index: index, _id: h._id } }]
              : [],
          );
          if (stale.length && (await os.bulk({ body: stale })).body.errors)
            throw new Error("Catalogue reconciliation failed.");
          if (!page._scroll_id) break;
          page = (await os.scroll({ scroll: "1m", scroll_id: page._scroll_id }))
            .body;
        }
      } finally {
        if (page._scroll_id)
          await os.clearScroll({ scroll_id: page._scroll_id });
      }
      await os.indices.refresh({ index });
      if (create)
        await os.indices.updateAliases({
          body: {
            actions: [
              ...(exists
                ? [{ remove: { index: indexAlias + "-*", alias: indexAlias } }]
                : []),
              { add: { index, alias: indexAlias } },
            ],
          },
        });
      await tx.$executeRaw`DELETE FROM "SearchChange"`;
      const indexed = (await os.count({ index })).body.count;
      await tx.$executeRaw`UPDATE "SearchControl" SET "lastSyncAt"=CASE WHEN ${full} THEN now() ELSE "lastSyncAt" END,"indexedCount"=${indexed},"trackChanges"=true,"rebuildRequested"=false WHERE id=1`;
      return { indexed: docs.length, startedAt: epoch };
    },
    { timeout: 180000, isolationLevel: "RepeatableRead" },
  );
}
