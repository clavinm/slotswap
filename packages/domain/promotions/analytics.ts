import type { Tx } from "./pricing";
// Each row belongs to one campaign. A booking with two offers belongs to both campaign cohorts.
export async function campaignAnalytics(tx: Tx, ids: string[]) {
  if (!ids.length) return [];
  const rows = await tx.$queryRaw<
    {
      id: string;
      applications: number;
      appliedCarts: number;
      convertedCarts: number;
      confirmed: number;
      newCustomers: number;
      repeatBookings: number;
      cancellations: number;
      bookingValue: bigint;
      platformContribution: bigint;
    }[]
  >`
 WITH applied AS (
 SELECT "promotionId" id,count(*)::int applications,count(DISTINCT details->>'cartId')::int carts
 FROM "PromotionEvent" WHERE "promotionId"=ANY(${ids}::uuid[]) AND action='coupon.applied' GROUP BY 1
 ), confirmed AS (
 SELECT r."promotionId" id,r."customerId",b.id booking,b."createdAt",b."pricePaise",st."platformPaise"-coalesce(rev.platform,0) contribution,
 EXISTS(SELECT 1 FROM "BookingStatusHistory" h WHERE h."bookingId"=b.id AND h.status='CANCELLED') cancelled,
 NOT EXISTS(SELECT 1 FROM "Booking" earlier WHERE earlier."customerId"=b."customerId" AND earlier.id<>b.id AND (earlier.status IN ('CONFIRMED','COMPLETED','REFUNDED','REFUND_PENDING') OR EXISTS(SELECT 1 FROM "BookingStatusHistory" h WHERE h."bookingId"=earlier.id AND h.status='CONFIRMED')) AND (coalesce((SELECT min(h.at) FROM "BookingStatusHistory" h WHERE h."bookingId"=earlier.id AND h.status='CONFIRMED'),earlier."createdAt"),earlier.id)<(coalesce((SELECT min(h.at) FROM "BookingStatusHistory" h WHERE h."bookingId"=b.id AND h.status='CONFIRMED'),b."createdAt"),b.id)) first_booking,
 EXISTS(SELECT 1 FROM "PromotionEvent" e WHERE e."promotionId"=r."promotionId" AND e.action='coupon.applied' AND e.details->>'cartId'=q."cartId"::text) applied
 FROM "CouponRedemption" r JOIN "Booking" b ON b.id=r."bookingId" JOIN "BookingSettlement" st ON st."bookingId"=b.id JOIN "CheckoutQuote" q ON q."bookingId"=b.id
 LEFT JOIN LATERAL (SELECT sum("platformReversalPaise") platform FROM "SettlementReversal" WHERE "bookingId"=b.id) rev ON true
 WHERE r."promotionId"=ANY(${ids}::uuid[])
 )
 SELECT p.id,coalesce(a.applications,0)::int applications,coalesce(a.carts,0)::int "appliedCarts",count(c.booking) FILTER(WHERE c.applied)::int "convertedCarts",
 count(c.booking)::int confirmed,count(c.booking) FILTER(WHERE c.first_booking)::int "newCustomers",count(c.booking) FILTER(WHERE NOT c.first_booking)::int "repeatBookings",
 count(c.booking) FILTER(WHERE c.cancelled)::int cancellations,coalesce(sum(c."pricePaise"),0)::bigint "bookingValue",coalesce(sum(c.contribution),0)::bigint "platformContribution"
 FROM "Promotion" p LEFT JOIN applied a ON a.id=p.id LEFT JOIN confirmed c ON c.id=p.id WHERE p.id=ANY(${ids}::uuid[]) GROUP BY p.id,a.applications,a.carts`;
  return rows.map((row) => {
    const bookingValue = Number(row.bookingValue),
      platformContribution = Number(row.platformContribution);
    if (
      !Number.isSafeInteger(bookingValue) ||
      !Number.isSafeInteger(platformContribution)
    )
      throw new RangeError(
        "Campaign reporting amount exceeds the supported range.",
      );
    return { ...row, bookingValue, platformContribution };
  });
}
