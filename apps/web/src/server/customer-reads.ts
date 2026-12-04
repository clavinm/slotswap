import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
import { z } from "zod";
import { personal } from "./alerts";
import { viewer } from "./auth";
import { ManagementError, type Actor } from "./management/http";
import { eligibleDeal, publicSlot } from "./marketplace/public-inventory";

const headers = { "Cache-Control": "private, no-store", Vary: "Cookie" };
export const customerPage = z.coerce
  .number()
  .int()
  .min(1)
  .max(10000)
  .default(1);
export const customerPageSize = 12;
export const offset = (page: number) => (page - 1) * customerPageSize;
export function paged<T>(rows: T[], page: number) {
  return {
    items: rows.slice(0, customerPageSize),
    nextPage: rows.length > customerPageSize ? page + 1 : null,
  };
}

export async function customerRead<S extends z.ZodType>(
  req: Request,
  schema: S,
  read: (actor: Actor, params: z.output<S>) => Promise<unknown>,
) {
  try {
    const actor = await viewer(req.headers);
    if (!actor) throw new ManagementError(401, "Sign in to continue.");
    personal(actor);
    const query = schema.safeParse(
      Object.fromEntries(new URL(req.url).searchParams),
    );
    if (!query.success)
      throw new ManagementError(400, "Check the requested filters.");
    return Response.json(await read(actor, query.data), { headers });
  } catch (error) {
    const status = error instanceof ManagementError ? error.status : 503;
    return Response.json(
      {
        error:
          error instanceof ManagementError
            ? error.message
            : "Could not load this account view.",
      },
      { headers, status },
    );
  }
}

export const published = { status: "APPROVED", archivedAt: null } as const;

export async function savedVenues(userId: string, page: number) {
  const venues = await database().favourite.findMany({
    where: { userId, business: published },
    orderBy: [{ business: { name: "asc" } }, { businessId: "asc" }],
    skip: offset(page),
    take: customerPageSize + 1,
    select: {
      business: {
        select: {
          id: true,
          name: true,
          branches: {
            take: 1,
            orderBy: [{ name: "asc" }, { id: "asc" }],
            select: {
              id: true,
              locality: true,
              services: {
                where: { archivedAt: null },
                orderBy: { id: "asc" },
                take: 1,
                select: { category: { select: { name: true } } },
              },
              resources: {
                where: {
                  archivedAt: null,
                  NOT: { imageUrls: { isEmpty: true } },
                },
                orderBy: { id: "asc" },
                take: 1,
                select: { imageUrls: true },
              },
            },
          },
        },
      },
    },
  });
  return paged(
    venues.map(({ business }) => {
      const branch = business.branches[0];
      return {
        id: business.id,
        name: business.name,
        branchId: branch?.id ?? null,
        locality: branch?.locality ?? null,
        category: branch?.services[0]?.category.name ?? null,
        photo: branch?.resources[0]?.imageUrls[0] ?? null,
      };
    }),
    page,
  );
}

export async function slotAlertMatches(userId: string, page: number) {
  const matches = await database().$queryRaw<
    {
      id: string;
      branchId: string;
      businessId: string;
      venue: string;
      service: string;
      photo: string | null;
      category: string;
      pricePaise: number;
      locality: string;
      timezone: string;
      startsAt: Date;
    }[]
  >(Prisma.sql`
    SELECT s.id,br.id AS "branchId",b.id AS "businessId",b.name AS venue,
      v.name AS service,r."imageUrls"[1] AS photo,c.name AS category,d."pricePaise" AS "pricePaise",
      br.locality,br.timezone,s."startsAt"
    FROM "Slot" s
      JOIN "Resource" r ON r.id=s."resourceId"
      JOIN "Service" v ON v.id=s."serviceId"
      JOIN "Category" c ON c.id=v."categoryId"
      JOIN "BusinessBranch" br ON br.id=v."branchId"
      JOIN "Business" b ON b.id=br."businessId"
      ${eligibleDeal()}
    WHERE ${publicSlot} AND d.id IS NOT NULL AND EXISTS (
      SELECT 1 FROM "Waitlist" w
      WHERE w."userId"=${userId}::uuid AND w."categoryId"=v."categoryId"
        AND lower(w.locality)=lower(br.locality)
        AND w."startsAt"<=s."startsAt" AND w."endsAt">=s."endsAt"
        AND (w."businessId" IS NULL OR w."businessId"=b.id)
        AND (w."resourceId" IS NULL OR w."resourceId"=r.id)
        AND d."pricePaise"<=w."maxPricePaise"
    )
    ORDER BY s."startsAt",s.id OFFSET ${offset(page)} LIMIT ${customerPageSize + 1}
  `);
  return paged(matches, page);
}
