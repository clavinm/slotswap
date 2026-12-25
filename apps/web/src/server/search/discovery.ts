import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
import { publicSlot, eligibleDeal } from "../marketplace/public-inventory";
import { settings } from "@slotswap/domain/search/settings";

export async function discoveryGroups(
  lat: number | null,
  lng: number | null,
  viewed: string[],
) {
  const threshold = (await settings()).trendThreshold;
  const near =
    lat === null || lng === null
      ? Prisma.sql`false`
      : Prisma.sql`12742*asin(sqrt(least(1.0,power(sin(radians(br.latitude-${lat}::float8)/2),2)+cos(radians(${lat}::float8))*cos(radians(br.latitude))*power(sin(radians(br.longitude-${lng}::float8)/2),2))))<=5`;
  const recent = viewed.length
    ? Prisma.sql`array_position(ARRAY[${Prisma.join(viewed)}]::text[],b.id::text)`
    : Prisma.sql`NULL::int`;
  const rows = await database().$queryRaw<{ title: string; label: string }[]>`
    WITH live AS (SELECT DISTINCT br.id branch, v.id service,b.name business,c.name category,v.name label,
      ${near} near, ${recent} viewed,
      bool_or((s."startsAt" AT TIME ZONE br.timezone)::date=(now() AT TIME ZONE br.timezone)::date) today,
      bool_or(extract(isodow from s."startsAt" AT TIME ZONE br.timezone)>=6 AND
        (s."startsAt" AT TIME ZONE br.timezone)<date_trunc('week',now() AT TIME ZONE br.timezone)+interval '7 days') weekend,
      bool_or(d.id IS NOT NULL AND d."pricePaise"<d."originalPaise" AND s."startsAt" <= now()+interval '2 hours') deal
      FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
      JOIN "Resource" r ON r.id=s."resourceId" JOIN "Service" v ON v.id=s."serviceId" JOIN "Category" c ON c.id=v."categoryId"
      ${eligibleDeal()} WHERE s.status='AVAILABLE' AND ${publicSlot}
      AND NOT EXISTS(SELECT 1 FROM "BusinessHoliday" h WHERE h."branchId"=br.id AND h.date=(s."startsAt" AT TIME ZONE br.timezone)::date)
      GROUP BY br.id,v.id,b.id,c.id),
    activity AS (SELECT l.*,bk."customerId" customer FROM live l JOIN "Slot" booked ON booked."branchId"=l.branch AND booked."serviceId"=l.service
      JOIN "Booking" bk ON bk."slotId"=booked.id AND bk.status IN ('CONFIRMED','COMPLETED') AND bk."createdAt">now()-interval '30 days'),
    counts AS (SELECT g.title,g.label,count(DISTINCT customer) score FROM activity
      CROSS JOIN LATERAL (VALUES ('Frequently booked categories',category),('Popular businesses',business),('Recommended services',label),
        ('Popular near you',CASE WHEN near THEN business END),('Popular this weekend',CASE WHEN weekend THEN business END)) g(title,label)
      WHERE g.label IS NOT NULL GROUP BY g.title,g.label HAVING count(DISTINCT customer)>=${threshold}
      UNION ALL SELECT 'Available today',label, count(*) FROM live WHERE today GROUP BY label
      UNION ALL SELECT 'Last-minute deals',label,count(*) FROM live WHERE deal GROUP BY label
      UNION ALL SELECT 'Recently viewed businesses',business,-min(viewed) FROM live WHERE viewed IS NOT NULL GROUP BY business)
    SELECT title,label FROM (SELECT counts.*,row_number() OVER (PARTITION BY title ORDER BY score DESC,label) place FROM counts) ranked
    WHERE place<=5 ORDER BY title,place`;
  const groups = new Map<string, string[]>();
  for (const row of rows) {
    const labels = groups.get(row.title) ?? [];
    labels.push(row.label);
    groups.set(row.title, labels);
  }
  return [...groups].map(([title, labels]) => ({ title, labels }));
}
