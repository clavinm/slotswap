CREATE TABLE "SearchControl" (
  id integer PRIMARY KEY DEFAULT 1 CHECK (id=1),
  settings jsonb NOT NULL DEFAULT '{}',
  "rebuildRequested" boolean NOT NULL DEFAULT false,
  "lastSyncAt" timestamptz(3),
  "indexedCount" integer NOT NULL DEFAULT 0
);
INSERT INTO "SearchControl"(id) VALUES (1);
CREATE INDEX search_business_simple ON "Business" USING gin(to_tsvector('simple',name)) WHERE "archivedAt" IS NULL;
CREATE INDEX search_service_simple ON "Service" USING gin(to_tsvector('simple',name)) WHERE "archivedAt" IS NULL;
-- Some managed roles cannot install extensions. Core retrieval also works without it.
DO $$
BEGIN
 IF EXISTS (SELECT 1 FROM pg_available_extensions WHERE name='pg_trgm') THEN
   CREATE EXTENSION IF NOT EXISTS pg_trgm;
   CREATE INDEX search_business_trgm ON "Business" USING gin(lower(name) gin_trgm_ops) WHERE "archivedAt" IS NULL;
   CREATE INDEX search_locality_trgm ON "BusinessBranch" USING gin(lower(locality) gin_trgm_ops);
   CREATE INDEX search_service_trgm ON "Service" USING gin(lower(name) gin_trgm_ops) WHERE "archivedAt" IS NULL;
 END IF;
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'Skipping optional trigram indexes';
END $$;
