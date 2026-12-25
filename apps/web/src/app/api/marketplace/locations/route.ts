import { Prisma } from "@prisma/client";
import { database } from "@slotswap/database";
import { z } from "zod";

const params = z
  .object({
    q: z.string().trim().max(100).default(""),
    lat: z.coerce.number().finite().min(-90).max(90).optional(),
    lng: z.coerce.number().finite().min(-180).max(180).optional(),
  })
  .refine(({ lat, lng }) => (lat === undefined) === (lng === undefined));

export async function GET(req: Request) {
  const input = params.safeParse(
    Object.fromEntries(new URL(req.url).searchParams),
  );
  if (!input.success)
    return Response.json(
      { error: "Invalid location search." },
      { status: 400 },
    );
  const { q, lat, lng } = input.data;
  const distance =
    lat === undefined
      ? Prisma.sql`NULL::float8`
      : Prisma.sql`
    12742 * asin(sqrt(least(1.0, power(sin(radians(br.latitude - ${lat}::float8)/2),2)
      + cos(radians(${lat}::float8))*cos(radians(br.latitude))
      * power(sin(radians(br.longitude - ${lng}::float8)/2),2))))`;
  const terms = q
    .split(/\s+/)
    .filter(Boolean)
    .map(
      (word) => Prisma.sql`
    strpos(lower(concat_ws(' ', business, branch, locality, categories, services, resources)),lower(${word}::text)) > 0`,
    );
  try {
    const items = await database().$queryRaw`WITH branches AS (
      SELECT br.id, b.id AS "businessId", br.name AS branch, b.name AS business, br.locality, br.latitude, br.longitude,
        string_agg(DISTINCT s.name, ' ') AS services,
        (SELECT string_agg(r.name,' ') FROM "Resource" r WHERE r."branchId"=br.id AND r."archivedAt" IS NULL) AS resources,
        string_agg(DISTINCT c.name, ', ' ORDER BY c.name) AS categories, ${distance} AS distance
      FROM "BusinessBranch" br JOIN "Business" b ON b.id=br."businessId"
      JOIN "Service" s ON s."branchId"=br.id AND s."archivedAt" IS NULL
      JOIN "Category" c ON c.id=s."categoryId"
      WHERE b.status='APPROVED' AND b."archivedAt" IS NULL GROUP BY br.id, b.id)
      SELECT id, "businessId", branch, business, locality, latitude, longitude, categories, distance FROM branches WHERE ${terms.length ? Prisma.join(terms, " AND ") : Prisma.sql`true`}
      ${!q && lat !== undefined ? Prisma.sql`AND distance <= 15` : Prisma.empty}
      ORDER BY distance NULLS LAST, business, branch, id LIMIT 40`;
    return Response.json(
      { items },
      { headers: { "Cache-Control": "no-store" } },
    );
  } catch {
    return Response.json(
      { error: "Venue locations temporarily unavailable." },
      { status: 503 },
    );
  }
}
