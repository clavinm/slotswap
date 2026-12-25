import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
import type { Offer } from "./search";
export async function cardDetails(
  items: Offer[],
  user: { id: string; role: string } | null,
) {
  const ids = [...new Set(items.map((o) => o.businessId))];
  const data = new Map<
    string,
    { rating?: number; reviewCount?: number; saved?: boolean }
  >();
  if (!ids.length) return data;
  const db = database();
  const [ratings, saves] = await Promise.all([
    db.$queryRaw<
      { id: string; rating: number; count: number }[]
    >`SELECT br."businessId" AS id, avg(r.rating)::float AS rating, count(*)::int AS count FROM "Review" r JOIN "Booking" b ON b.id=r."bookingId" JOIN "Slot" s ON s.id=b."slotId" JOIN "BusinessBranch" br ON br.id=s."branchId" WHERE b.status IN ('CONFIRMED','COMPLETED') AND br."businessId" IN (${Prisma.join(ids.map((id) => Prisma.sql`${id}::uuid`))}) GROUP BY br."businessId"`,
    user && user.role !== "ADMIN"
      ? db.favourite.findMany({
          where: { userId: user.id, businessId: { in: ids } },
          select: { businessId: true },
        })
      : [],
  ]);
  for (const r of ratings)
    data.set(r.id, { rating: r.rating, reviewCount: r.count });
  for (const s of saves)
    data.set(s.businessId, { ...data.get(s.businessId), saved: true });
  return data;
}
