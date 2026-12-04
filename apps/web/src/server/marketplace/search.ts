import { Prisma } from "@prisma/client";
import { database } from "@slotswap/database";
import { centre, type Filters } from "@/features/marketplace/query";
type Row = {
  id: string;
  branchId: string;
  businessId: string;
  business: string;
  branch: string;
  locality: string;
  timezone: string;
  latitude: number;
  longitude: number;
  distance: number;
  service: string;
  resource: string;
  category: string;
  capacity: number;
  duration: number;
  startsAt: Date;
  dealId: string | null;
  cutoffAt: Date | null;
  nextPriceAt: Date | null;
  price: number;
  original: number;
  discount: number;
  image: string | null;
};
export type Offer = Omit<Row, "startsAt" | "cutoffAt" | "nextPriceAt"> & {
  startsAt: string;
  cutoffAt: string | null;
  nextPriceAt: string | null;
};
const orders = {
  soonest: Prisma.sql`"startsAt"`,
  price: Prisma.sql`price, "startsAt"`,
  discount: Prisma.sql`discount DESC, "startsAt"`,
  distance: Prisma.sql`distance,"startsAt"`,
};
export async function search(
  f: Filters,
  scope: { branchId?: string; slotId?: string; resourceId?: string } = {},
  size = 9,
) {
  const [lat, lng] = centre(f);
  const where = [
    Prisma.sql`s.status='AVAILABLE' AND s."retiredAt" IS NULL AND s."startsAt">CURRENT_TIMESTAMP
    AND b.status='APPROVED' AND b."archivedAt" IS NULL AND r."archivedAt" IS NULL AND v."archivedAt" IS NULL`,
  ];
  if (scope.branchId) where.push(Prisma.sql`br.id=${scope.branchId}::uuid`);
  if (scope.resourceId) where.push(Prisma.sql`r.id=${scope.resourceId}::uuid`);
  if (scope.slotId) where.push(Prisma.sql`s.id=${scope.slotId}::uuid`);
  if (f.category) where.push(Prisma.sql`c.name=${f.category}`);
  if (f.q)
    where.push(
      Prisma.sql`strpos(lower(concat_ws(' ',b.name,br.name,br.locality,c.name,v.name,r.name)),lower(${f.q}::text))>0`,
    );
  if (f.date)
    where.push(
      Prisma.sql`(s."startsAt" AT TIME ZONE br.timezone)::date=${f.date}::date`,
    );
  if (f.collection === "tonight")
    where.push(Prisma.sql`
      (s."startsAt" AT TIME ZONE br.timezone)::date=(CURRENT_TIMESTAMP AT TIME ZONE br.timezone)::date
      AND (s."startsAt" AT TIME ZONE br.timezone)::time>=TIME '18:00'
    `);
  const recovered =
    f.collection === "recovered"
      ? Prisma.sql`AND EXISTS (
          SELECT 1 FROM "BookingStatusHistory" h
          WHERE h."bookingId"=deal."sourceBookingId" AND h.status='CANCELLED'
          AND h.at>=CURRENT_TIMESTAMP-INTERVAL '48 hours'
        )`
      : Prisma.empty;
  const gates = [Prisma.sql`discount>=${f.discount}`];
  if (f.min !== undefined)
    gates.push(Prisma.sql`price>=${Math.round(f.min * 100)}`);
  if (f.max !== undefined)
    gates.push(Prisma.sql`price<=${Math.round(f.max * 100)}`);
  if (f.radius !== undefined) gates.push(Prisma.sql`distance<=${f.radius}`);
  if (f.collection === "recovered")
    gates.push(Prisma.sql`"dealId" IS NOT NULL`);
  const query = Prisma.sql`WITH offers AS (
    SELECT s.id,s."startsAt",b.id AS "businessId",br.id AS "branchId",b.name AS business,br.name AS branch,
      br.locality,br.timezone,br.latitude,br.longitude,v.name AS service,r.name AS resource,r.capacity,
      c.name AS category,v."durationMinutes" AS duration,r."imageUrls"[1] AS image,d.id AS "dealId",d."cutoffAt",
      CASE WHEN d.managed AND d."fixedPricePaise" IS NULL AND b."dynamicPricing" THEN
        (SELECT min(s."startsAt"-make_interval(mins=>p."minutesBefore")) FROM "PricingRule" p
        WHERE p."businessId"=b.id AND s."startsAt"-make_interval(mins=>p."minutesBefore")>CURRENT_TIMESTAMP
        AND s."startsAt"-make_interval(mins=>p."minutesBefore")<d."cutoffAt") END AS "nextPriceAt",
      COALESCE(d."pricePaise",r."pricePaise",v."pricePaise") AS price,
      COALESCE(d."originalPaise",r."pricePaise",v."pricePaise") AS original,
      COALESCE(floor(100.0*(d."originalPaise"-d."pricePaise")/NULLIF(d."originalPaise",0)),0)::int AS discount,
      12742*asin(sqrt(least(1.0,power(sin(radians(br.latitude-${lat}::float8)/2),2)
        +cos(radians(${lat}::float8))*cos(radians(br.latitude))*power(sin(radians(br.longitude-${lng}::float8)/2),2)))) AS distance
    FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
    JOIN "Service" v ON v.id=s."serviceId" JOIN "Resource" r ON r.id=s."resourceId" JOIN "Category" c ON c.id=v."categoryId"
    LEFT JOIN LATERAL (SELECT * FROM (SELECT deal.id,deal.managed,deal."fixedPricePaise",deal."cutoffAt",
      CASE WHEN deal.managed THEN slotswap_quote(b.id,base.original,deal."fixedPricePaise",s."startsAt",CURRENT_TIMESTAMP) ELSE deal."pricePaise" END AS "pricePaise",
      base.original AS "originalPaise"
      FROM "Deal" deal CROSS JOIN LATERAL (SELECT CASE WHEN deal.managed THEN least(deal."originalPaise",coalesce(r."pricePaise",v."pricePaise")) ELSE deal."originalPaise" END AS original) base
      WHERE deal."slotId"=s.id AND deal.status='ACTIVE' AND deal."cutoffAt">CURRENT_TIMESTAMP ${recovered} ) priced WHERE priced."pricePaise" IS NOT NULL AND (priced."fixedPricePaise" IS NULL OR priced."fixedPricePaise"=priced."pricePaise") ORDER BY priced."pricePaise",priced.id LIMIT 1) d ON TRUE
    WHERE ${Prisma.join(where, " AND ")}
  ) SELECT * FROM offers WHERE ${Prisma.join(gates, " AND ")}`;
  const db = database();
  return db.$transaction(
    async (tx) => {
      const [{ total }] = await tx.$queryRaw<
        { total: number }[]
      >`SELECT count(*)::int AS total FROM (${query}) matches`;
      const pages = Math.max(1, Math.ceil(total / size)),
        page = Math.min(f.page, pages);
      const rows = await tx.$queryRaw<
        Row[]
      >`${query} ORDER BY ${orders[f.sort]},id LIMIT ${size} OFFSET ${(page - 1) * size}`;
      const items: Offer[] = rows.map((row) => ({
        ...row,
        startsAt: row.startsAt.toISOString(),
        nextPriceAt: row.nextPriceAt?.toISOString() ?? null,
        cutoffAt: row.cutoffAt?.toISOString() ?? null,
      }));
      return { items, total, page, pages };
    },
    { isolationLevel: "RepeatableRead" },
  );
}
