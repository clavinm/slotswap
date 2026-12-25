import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
import { Temporal } from "@js-temporal/polyfill";
import { z } from "zod";
import { dayBounds } from "../management/calendar";
import { ownerScope } from "../businesses";
import { ManagementError, requireMatch, type Actor } from "../management/http";

const zone = "Asia/Kolkata";
export function reportRange(from?: string, to?: string) {
  const today = Temporal.Now.plainDateISO(zone);
  const first = from ?? today.subtract({ days: 29 }).toString(),
    last = to ?? today.toString();
  if (
    !z.iso.date().safeParse(first).success ||
    !z.iso.date().safeParse(last).success ||
    first > last ||
    Temporal.PlainDate.from(first).until(last).days >= 366
  )
    throw new ManagementError(
      400,
      "Choose an inclusive range of up to 366 days.",
    );
  return { from: first, to: last };
}
const empty = {
  gmv: 0,
  refunds: 0,
  commission: 0,
  earnings:0,
  confirmed: 0,
  completed: 0,
  recovered: 0,
  orders: 0,
  cancellations: 0,
  completedBookings: 0,
  expiredBookings: 0,
  failedPayments: 0,
  slots: 0,
  occupied: 0,
  offers: 0,
  sold: 0,
};
type Metrics = typeof empty;
type Row = Record<keyof Metrics, bigint> & { day: string; category: string };
function add(target: Metrics, row: Row) {
  for (const k of Object.keys(empty) as (keyof Metrics)[])
    target[k] += Number(row[k]);
}
function summarize(m: Metrics) {
  return {
    ...m,
    net: m.gmv - m.refunds,

    average: m.orders ? Math.round(m.gmv / m.orders) : 0,
    occupancy: m.slots ? Math.round((1000 * m.occupied) / m.slots) / 10 : 0,
    conversion: m.offers ? Math.round((1000 * m.sold) / m.offers) / 10 : 0,
  };
}
export async function analytics(
  actor: Pick<Actor, "id" | "role">,
  businessId: string | null,
  range: ReturnType<typeof reportRange>,
) {
  if (businessId === null && actor.role !== "ADMIN")
    throw new ManagementError(403, "Administrator access required.");
  if (businessId !== null && actor.role !== "OWNER")
    throw new ManagementError(403, "Owner access required.");
  const start = dayBounds(range.from, zone).start,
    end = dayBounds(range.to, zone).end;
  return database().$transaction(
    async (tx) => {
      if (businessId)
        requireMatch(
          await tx.business.findFirst({
            where: { id: businessId, ...ownerScope(actor.id) },
            select: { id: true },
          }),
        );
      const scope = businessId
        ? Prisma.sql`AND br."businessId"=${businessId}::uuid`
        : Prisma.empty;
      // Aggregate refunds per payment and payments per booking before joining inventory.
      // Each slot contributes at most one unit of occupancy regardless of booking attempts.
      const rows = await tx.$queryRaw<Row[]>`WITH inventory AS (
 SELECT s.id,s.status,s."retiredAt",to_char(s."startsAt" AT TIME ZONE 'Asia/Kolkata','YYYY-MM-DD') AS day,c.name category
 FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId"
 JOIN "Service" v ON v.id=s."serviceId" JOIN "Category" c ON c.id=v."categoryId"
 WHERE s."startsAt">=${start} AND s."startsAt"<${end} ${scope}
 ), receipts AS (
 SELECT b.id,b."slotId",b.status,d."sourceBookingId",coalesce(c."amountPaise",0) fee,st."merchantPaise" settlement,coalesce(rev.merchant,0) reversed_merchant,coalesce(rev.commission,0) reversed_commission,
 coalesce(p.gross,0) gross,coalesce(p.refunded,0) refunded,coalesce(p.failed,0) failed,coalesce(p.captured,0)>0 paid,
 EXISTS(SELECT 1 FROM "BookingStatusHistory" h WHERE h."bookingId"=b.id AND h.status='CANCELLED') cancelled
 FROM inventory i JOIN "Booking" b ON b."slotId"=i.id LEFT JOIN "Deal" d ON d.id=b."dealId"
 LEFT JOIN "BookingSettlement" st ON st."bookingId"=b.id
 LEFT JOIN LATERAL (SELECT sum("merchantReversalPaise") merchant,sum("commissionReversalPaise") commission FROM "SettlementReversal" WHERE "bookingId"=b.id) rev ON true
 LEFT JOIN "Commission" c ON c."bookingId"=b.id
 LEFT JOIN LATERAL (SELECT sum(p."amountPaise") FILTER(WHERE p.status IN ('SUCCEEDED','REFUNDED','PARTIALLY_REFUNDED')) gross,
 sum((SELECT coalesce(sum(r."amountPaise"),0) FROM "Refund" r WHERE r."paymentId"=p.id AND r.status='SUCCEEDED')) refunded,
 count(*) FILTER(WHERE p.status='FAILED') failed,count(*) FILTER(WHERE p.status IN ('SUCCEEDED','REFUNDED','PARTIALLY_REFUNDED')) captured
 FROM "Payment" p WHERE p."bookingId"=b.id) p ON true
 ), bookings AS (
 SELECT "slotId",sum(gross) gmv,sum(refunded) refunds,
 sum(CASE WHEN settlement IS NOT NULL THEN fee-reversed_commission WHEN gross>0 THEN round(fee*(gross-refunded)::numeric/gross) ELSE CASE WHEN paid THEN fee ELSE 0 END END) commission,
 sum(CASE WHEN settlement IS NULL THEN gross-refunded-CASE WHEN gross>0 THEN round(fee*(gross-refunded)::numeric/gross) ELSE 0 END ELSE settlement-reversed_merchant END) earnings,
 sum(gross-refunded) FILTER(WHERE status='CONFIRMED') confirmed,sum(gross-refunded) FILTER(WHERE status='COMPLETED') completed,
 sum(gross-refunded) FILTER(WHERE "sourceBookingId" IS NOT NULL) recovered,count(*) FILTER(WHERE paid) orders,
 count(*) FILTER(WHERE cancelled OR status='CANCELLED') cancellations,count(*) FILTER(WHERE status='COMPLETED') completed_bookings,
 count(*) FILTER(WHERE status='EXPIRED') expired,sum(failed) failed
 FROM receipts GROUP BY "slotId"
 ), deals AS (
 SELECT d."slotId",count(*) offers,count(*) FILTER(WHERE d.status='SOLD') sold FROM inventory i JOIN "Deal" d ON d."slotId"=i.id WHERE d.status<>'DRAFT' GROUP BY d."slotId"
 )
 SELECT day,category,coalesce(sum(gmv),0)::bigint gmv,coalesce(sum(refunds),0)::bigint refunds,
 coalesce(sum(earnings),0)::bigint earnings,coalesce(sum(commission),0)::bigint commission,coalesce(sum(confirmed),0)::bigint confirmed,coalesce(sum(completed),0)::bigint completed,
 coalesce(sum(recovered),0)::bigint recovered,coalesce(sum(orders),0)::bigint orders,coalesce(sum(cancellations),0)::bigint cancellations,
 coalesce(sum(completed_bookings),0)::bigint "completedBookings",coalesce(sum(expired),0)::bigint "expiredBookings",coalesce(sum(failed),0)::bigint "failedPayments",
 count(*) FILTER(WHERE i."retiredAt" IS NULL AND i.status<>'BLOCKED') slots,count(*) FILTER(WHERE i."retiredAt" IS NULL AND i.status='BOOKED') occupied,
 coalesce(sum(offers),0)::bigint offers,coalesce(sum(sold),0)::bigint sold FROM inventory i LEFT JOIN bookings b ON b."slotId"=i.id LEFT JOIN deals d ON d."slotId"=i.id
 GROUP BY day,category ORDER BY day,category`;
      const total = { ...empty },
        daily = new Map<string, Metrics>(),
        categories = new Map<string, Metrics>();
      for (
        let day = Temporal.PlainDate.from(range.from);
        day.toString() <= range.to;
        day = day.add({ days: 1 })
      )
        daily.set(day.toString(), { ...empty });
      for (const row of rows) {
        add(total, row);
        add(daily.get(row.day)!, row);
        const category = categories.get(row.category) ?? { ...empty };
        add(category, row);
        categories.set(row.category, category);
      }
      const today = dayBounds(Temporal.Now.plainDateISO(zone).toString(), zone),
        now = new Date();
      const branch = { businessId: businessId ?? undefined };
      const todaysBookings = await tx.booking.count({
        where: {
          status: { in: ["CONFIRMED", "COMPLETED"] },
          slot: {
            startsAt: { gte: today.start, lt: today.end },
            resource: { branch },
          },
        },
      });
      const activeDeals = await tx.deal.count({
        where: {
          status: "ACTIVE",
          cutoffAt: { gt: now },
          slot: {
            startsAt: { gt: now },
            status: "AVAILABLE",
            retiredAt: null,
            service: { archivedAt: null },
            resource: {
              archivedAt: null,
              branch: {
                ...branch,
                business: { status: "APPROVED", archivedAt: null },
              },
            },
          },
        },
      });
      return {
        range,
        todaysBookings,
        activeDeals,
        total: summarize(total),
        daily: Array.from(daily, ([day, m]) => ({ day, ...summarize(m) })),
        categories: Array.from(categories, ([name, m]) => ({
          name,
          ...summarize(m),
        })),
      };
    },
    { isolationLevel: "RepeatableRead", timeout: 20000 },
  );
}
export type Report = Awaited<ReturnType<typeof analytics>>;
