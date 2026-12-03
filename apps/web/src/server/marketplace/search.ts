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
  price: number;
  original: number;
  discount: number;
  image: string | null;
};
export type Offer = Omit<Row, "startsAt" | "cutoffAt"> & {
  startsAt: string;
  cutoffAt: string | null;
};
const orders = {
  soonest: Prisma.sql`"startsAt"`,
  price: Prisma.sql`price, "startsAt"`,
  discount: Prisma.sql`discount DESC, "startsAt"`,
  distance: Prisma.sql`distance,"startsAt"`,
};
export async function search(
  f: Filters,
  scope: { branchId?: string; slotId?: string } = {},
  size = 9,
) {
  const [lat, lng] = centre(f);
  const where = [
    Prisma.sql`s.status='AVAILABLE' AND s."retiredAt" IS NULL AND s."startsAt">CURRENT_TIMESTAMP
    AND b.status='APPROVED' AND b."archivedAt" IS NULL AND r."archivedAt" IS NULL AND v."archivedAt" IS NULL`,
  ];
  if (scope.branchId) where.push(Prisma.sql`br.id=${scope.branchId}::uuid`);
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
  const gates = [Prisma.sql`discount>=${f.discount}`];
  if (f.min !== undefined)
    gates.push(Prisma.sql`price>=${Math.round(f.min * 100)}`);
  if (f.max !== undefined)
    gates.push(Prisma.sql`price<=${Math.round(f.max * 100)}`);
  if (f.radius !== undefined) gates.push(Prisma.sql`distance<=${f.radius}`);
  const query = Prisma.sql`WITH offers AS (
    SELECT s.id,s."startsAt",b.id AS "businessId",br.id AS "branchId",b.name AS business,br.name AS branch,
      br.locality,br.timezone,br.latitude,br.longitude,v.name AS service,r.name AS resource,r.capacity,
      c.name AS category,v."durationMinutes" AS duration,r."imageUrls"[1] AS image,d.id AS "dealId",d."cutoffAt",
      COALESCE(d."pricePaise",r."pricePaise",v."pricePaise") AS price,
      COALESCE(d."originalPaise",r."pricePaise",v."pricePaise") AS original,
      COALESCE(floor(100.0*(d."originalPaise"-d."pricePaise")/NULLIF(d."originalPaise",0)),0)::int AS discount,
      12742*asin(sqrt(least(1.0,power(sin(radians(br.latitude-${lat}::float8)/2),2)
        +cos(radians(${lat}::float8))*cos(radians(br.latitude))*power(sin(radians(br.longitude-${lng}::float8)/2),2)))) AS distance
    FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
    JOIN "Service" v ON v.id=s."serviceId" JOIN "Resource" r ON r.id=s."resourceId" JOIN "Category" c ON c.id=v."categoryId"
    LEFT JOIN LATERAL (SELECT id,"pricePaise","originalPaise","cutoffAt" FROM "Deal"
      WHERE "slotId"=s.id AND status='ACTIVE' AND "cutoffAt">CURRENT_TIMESTAMP ORDER BY "pricePaise",id LIMIT 1) d ON TRUE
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
        cutoffAt: row.cutoffAt?.toISOString() ?? null,
      }));
      return { items, total, page, pages };
    },
    { isolationLevel: "RepeatableRead" },
  );
}
