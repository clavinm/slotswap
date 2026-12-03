BEGIN;
-- Preserve deal/booking references when changed hours or service durations replace inventory.
ALTER TABLE "Slot" ADD COLUMN "retiredAt" TIMESTAMPTZ(3);
ALTER TABLE "Slot" ADD CONSTRAINT "Slot_retired_is_blocked" CHECK ("retiredAt" IS NULL OR status = 'BLOCKED');
ALTER TABLE "Slot" DROP CONSTRAINT "Slot_resource_interval_excl";
DROP INDEX "Slot_resourceId_startsAt_key";
CREATE UNIQUE INDEX "Slot_current_start_key" ON "Slot" ("resourceId","startsAt") WHERE "retiredAt" IS NULL;
ALTER TABLE "Slot" ADD CONSTRAINT "Slot_resource_interval_excl" EXCLUDE USING gist
 ("resourceId" WITH =, tstzrange("startsAt","endsAt",'[)') WITH &&) WHERE ("retiredAt" IS NULL);
COMMIT;
