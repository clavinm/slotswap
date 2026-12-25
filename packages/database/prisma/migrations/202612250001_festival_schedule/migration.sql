CREATE TABLE "FestivalSchedule" (
  "id" INTEGER PRIMARY KEY CHECK ("id" = 1),
  "revision" INTEGER NOT NULL DEFAULT 0,
  "overrides" JSONB NOT NULL DEFAULT '{}'
);
INSERT INTO "FestivalSchedule" ("id") VALUES (1);
