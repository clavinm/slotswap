-- Phase 2/3 wrote UTC wall times through an adapter using the connection's default zone.
-- Stable demo slot UUIDs encode the intended UTC epoch, allowing identification without a
-- guessed offset. Empty and UTC installations have no data to convert.
BEGIN;
CREATE FUNCTION pg_temp.demo_slot_key(resource_id uuid, instant timestamptz) RETURNS uuid
LANGUAGE SQL IMMUTABLE AS $$
  SELECT (substr(h,1,8)||'-'||substr(h,9,4)||'-5'||substr(h,14,3)||'-a'||substr(h,18,3)||'-'||substr(h,21,12))::uuid
  FROM (SELECT encode(sha256(convert_to('slotswap-demo/slot/'||resource_id::text||'/'||
    (extract(epoch FROM instant)*1000)::bigint::text,'UTF8')),'hex') AS h) hashed
$$;
CREATE FUNCTION pg_temp.legacy_time(timestamptz) RETURNS timestamptz LANGUAGE SQL STABLE AS $$
  SELECT ($1 AT TIME ZONE current_setting('TimeZone')) AT TIME ZONE 'UTC'
$$;
DO $$
DECLARE legacy_zone text;
BEGIN
  SELECT zone INTO legacy_zone FROM (
    SELECT current_setting('TimeZone') AS zone UNION SELECT reset_val FROM pg_settings WHERE name='TimeZone'
    UNION SELECT 'Asia/Kolkata'
  ) zones WHERE EXISTS (
    SELECT 1 FROM "Slot" s WHERE substr(s.id::text,15,1)='5'
      AND s.id<>pg_temp.demo_slot_key(s."resourceId",s."startsAt")
      AND s.id=pg_temp.demo_slot_key(s."resourceId",(s."startsAt" AT TIME ZONE zone) AT TIME ZONE 'UTC')
  ) LIMIT 1;
  IF legacy_zone IS NULL THEN RETURN; END IF;
  PERFORM set_config('TimeZone',legacy_zone,true);

  -- Avoid inferring an offset for mixed imports or installations that changed their session zone.
  IF EXISTS (SELECT 1 FROM "Slot" WHERE substr(id::text,15,1)='5'
      AND id<>pg_temp.demo_slot_key("resourceId",pg_temp.legacy_time("startsAt"))) THEN
    RAISE EXCEPTION 'Mixed legacy inventory time zones. Verify source appointment times before migrating.';
  END IF;
  -- All Phase 2/3 appointment writes used the same application pool. Preserve their displayed
  -- wall times, identifiers, relationships and historical prices. Revalidate interval constraints.
  ALTER TABLE "Slot" DROP CONSTRAINT "Slot_resource_interval_excl";
  DROP INDEX "Slot_current_start_key";
  UPDATE "Slot" SET "startsAt"=pg_temp.legacy_time("startsAt"), "endsAt"=pg_temp.legacy_time("endsAt");
  UPDATE "Deal" SET "cutoffAt"=pg_temp.legacy_time("cutoffAt");
  UPDATE "Waitlist" SET "startsAt"=pg_temp.legacy_time("startsAt"), "endsAt"=pg_temp.legacy_time("endsAt");
  -- The historical demo explicitly supplied these times. Leave server-generated audit times alone.
  UPDATE "Booking" b SET "createdAt"=pg_temp.legacy_time(b."createdAt"), "expiresAt"=pg_temp.legacy_time(b."expiresAt")
    FROM "Slot" s WHERE b."slotId"=s.id AND substr(s.id::text,15,1)='5';
  UPDATE "BookingStatusHistory" h SET at=pg_temp.legacy_time(h.at) FROM "Booking" b JOIN "Slot" s ON s.id=b."slotId"
    WHERE h."bookingId"=b.id AND substr(s.id::text,15,1)='5';
  UPDATE "Payment" p SET "createdAt"=pg_temp.legacy_time(p."createdAt") WHERE p.reference='sim-'||p."bookingId"::text;
  UPDATE "Refund" r SET "createdAt"=pg_temp.legacy_time(r."createdAt") FROM "Payment" p
    WHERE p.id=r."paymentId" AND r.reference='sim-refund-'||p."bookingId"::text;
  CREATE UNIQUE INDEX "Slot_current_start_key" ON "Slot" ("resourceId","startsAt") WHERE "retiredAt" IS NULL;
  ALTER TABLE "Slot" ADD CONSTRAINT "Slot_resource_interval_excl" EXCLUDE USING gist
    ("resourceId" WITH =, tstzrange("startsAt","endsAt",'[)') WITH &&) WHERE ("retiredAt" IS NULL);
END $$;
COMMIT;
