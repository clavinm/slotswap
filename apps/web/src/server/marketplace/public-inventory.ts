import { Prisma } from "@prisma/client";

// Both marketplace and native availability use the same eligible quote.
export function eligibleDeal(extra = Prisma.empty) {
  return Prisma.sql`LEFT JOIN LATERAL (
    SELECT * FROM (
      SELECT deal.id,deal.managed,deal."fixedPricePaise",deal."cutoffAt",
        CASE WHEN deal.managed THEN slotswap_quote(b.id,base.original,deal."fixedPricePaise",s."startsAt",CURRENT_TIMESTAMP)
          ELSE deal."pricePaise" END AS "pricePaise",
        base.original AS "originalPaise"
      FROM "Deal" deal CROSS JOIN LATERAL (
        SELECT CASE WHEN deal.managed THEN least(deal."originalPaise",coalesce(r."pricePaise",v."pricePaise"))
          ELSE deal."originalPaise" END AS original
      ) base
      WHERE s.status='AVAILABLE' AND deal."slotId"=s.id AND deal.status='ACTIVE'
        AND deal."cutoffAt">CURRENT_TIMESTAMP ${extra}
    ) priced WHERE priced."pricePaise" IS NOT NULL
      AND (priced."fixedPricePaise" IS NULL OR priced."fixedPricePaise"=priced."pricePaise")
    ORDER BY priced."pricePaise",priced.id LIMIT 1
  ) d ON TRUE`;
}

export const publicSlot = Prisma.sql`s."retiredAt" IS NULL AND s."startsAt">CURRENT_TIMESTAMP
  AND b.status='APPROVED' AND b."archivedAt" IS NULL AND r."archivedAt" IS NULL AND v."archivedAt" IS NULL`;

export const quoteColumns = Prisma.sql`
  d.id AS "dealId",d."cutoffAt",
  CASE WHEN d.managed AND d."fixedPricePaise" IS NULL AND b."dynamicPricing" THEN
    (SELECT min(s."startsAt"-make_interval(mins=>p."minutesBefore")) FROM "PricingRule" p
     WHERE p."businessId"=b.id AND s."startsAt"-make_interval(mins=>p."minutesBefore")>CURRENT_TIMESTAMP
     AND s."startsAt"-make_interval(mins=>p."minutesBefore")<d."cutoffAt") END AS "nextPriceAt",
  COALESCE(d."pricePaise",r."pricePaise",v."pricePaise") AS price,
  COALESCE(d."originalPaise",r."pricePaise",v."pricePaise") AS original,
  COALESCE(floor(100.0*(d."originalPaise"-d."pricePaise")/NULLIF(d."originalPaise",0)),0)::int AS discount`;
