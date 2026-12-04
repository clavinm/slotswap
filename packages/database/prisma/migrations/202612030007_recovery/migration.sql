ALTER TABLE "Business"
  ADD COLUMN "autoPublish" boolean NOT NULL DEFAULT false,
  ADD COLUMN "dynamicPricing" boolean NOT NULL DEFAULT true,
  ADD COLUMN "defaultDiscountBps" integer NOT NULL DEFAULT 0 CHECK ("defaultDiscountBps" BETWEEN 0 AND 10000),
  ADD COLUMN "maxDiscountBps" integer NOT NULL DEFAULT 6000 CHECK ("maxDiscountBps" BETWEEN 0 AND 10000),
  ADD COLUMN "minimumPaise" integer NOT NULL DEFAULT 0 CHECK ("minimumPaise" >= 0),
  ADD COLUMN "minLeadMinutes" integer NOT NULL DEFAULT 0 CHECK ("minLeadMinutes" >= 0),
  ADD COLUMN "maxWindowMinutes" integer NOT NULL DEFAULT 10080 CHECK ("maxWindowMinutes" > "minLeadMinutes"),
  ADD COLUMN "cancelLeadMinutes" integer CHECK ("cancelLeadMinutes" >= 0),
  ADD COLUMN "refundBps" integer NOT NULL DEFAULT 10000 CHECK ("refundBps" BETWEEN 0 AND 10000);
ALTER TABLE "Booking" ADD COLUMN "cancelLeadMinutes" integer,
  ADD COLUMN "refundBps" integer NOT NULL DEFAULT 10000 CHECK ("refundBps" BETWEEN 0 AND 10000);
ALTER TABLE "Deal" ADD COLUMN "managed" boolean NOT NULL DEFAULT false,
  ADD COLUMN "fixedPricePaise" integer CHECK ("fixedPricePaise" BETWEEN 0 AND "originalPaise");
ALTER TYPE "PaymentStatus" ADD VALUE 'PARTIALLY_REFUNDED';

CREATE FUNCTION slotswap_default_rules(biz uuid) RETURNS void LANGUAGE sql AS $$
  INSERT INTO "PricingRule" (id,"businessId","minutesBefore","discountBps","floorPaise")
  SELECT gen_random_uuid(),biz,m,d,0 FROM (VALUES(1440,1000),(720,2000),(360,3000),(120,4500),(30,6000)) defaults(m,d)
$$;
SELECT slotswap_default_rules(id) FROM "Business" b WHERE NOT EXISTS
  (SELECT FROM "PricingRule" r WHERE r."businessId"=b.id);
CREATE FUNCTION slotswap_init_business_rules() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN PERFORM slotswap_default_rules(NEW.id); RETURN NEW; END $$;
CREATE TRIGGER init_business_rules AFTER INSERT ON "Business" FOR EACH ROW EXECUTE FUNCTION slotswap_init_business_rules();

-- One authoritative calculation for search, owner previews and locked reservations.
CREATE FUNCTION slotswap_quote(biz uuid, original integer, fixed integer, starts timestamptz, observed timestamptz)
RETURNS integer LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN greatest(b."minimumPaise",coalesce(r."floorPaise",0))>original THEN NULL ELSE least(original, greatest(b."minimumPaise",coalesce(r."floorPaise",0),
    ceil(original::numeric * (10000-b."maxDiscountBps") / 10000)::int,
    coalesce(fixed,round(original::numeric*(10000-coalesce(r."discountBps",b."defaultDiscountBps"))/10000)::int))) END
  FROM "Business" b LEFT JOIN LATERAL (
    SELECT p."discountBps",p."floorPaise" FROM "PricingRule" p
    WHERE p."businessId"=biz AND b."dynamicPricing" AND fixed IS NULL
      AND starts-observed <= make_interval(mins=>p."minutesBefore")
    ORDER BY p."minutesBefore" LIMIT 1
  ) r ON true WHERE b.id=biz
$$;
