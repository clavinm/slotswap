import { Prisma, type SlotStatus } from "@prisma/client";
import { database } from "@slotswap/database";
import { cancellationLeadMinutes } from "@slotswap/domain";
import { eligibleDeal, publicSlot, quoteColumns } from "./public-inventory";

export const publishedBusiness = {
  status: "APPROVED",
  archivedAt: null,
} as const;
const horizon = 45;
export const availabilityPageSize = 48;
const limitCatalog = 100;

function dateKey(instant: Date, timeZone: string) {
  return new Intl.DateTimeFormat("en-CA", {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    timeZone,
  }).format(instant);
}

function dateWindow(now: Date, timezone: string) {
  const today = dateKey(now, timezone);
  const last = new Date(today + "T00:00:00Z");
  last.setUTCDate(last.getUTCDate() + horizon - 1);
  return { today, lastDate: last.toISOString().slice(0, 10) };
}

function publicBranch(id: string, branch?: string) {
  return { id: branch, businessId: id, business: publishedBusiness };
}

export const reviewsFor = (businessId: string) => ({
  booking: {
    status: { in: ["CONFIRMED" as const, "COMPLETED" as const] },
    slot: { resource: { branch: { businessId } } },
  },
});

export function readVenue(id: string, branchId?: string, slotId?: string) {
  return database().$transaction(
    async (tx) => {
      const branch = await tx.businessBranch.findFirst({
        where: publicBranch(id, branchId),
        orderBy: [{ name: "asc" }, { id: "asc" }],
        select: {
          id: true,
          name: true,
          locality: true,
          timezone: true,
          latitude: true,
          longitude: true,
          business: {
            select: {
              name: true,
              refundBps: true,
              cancelLeadMinutes: true,
              branches: {
                select: { id: true, name: true, locality: true },
                orderBy: [{ name: "asc" }, { id: "asc" }],
                take: limitCatalog,
              },
            },
          },
          resources: {
            where: { archivedAt: null },
            orderBy: [{ name: "asc" }, { id: "asc" }],
            take: limitCatalog,
            select: { id: true, name: true, capacity: true, imageUrls: true },
          },
          services: {
            where: { archivedAt: null },
            orderBy: [{ name: "asc" }, { id: "asc" }],
            take: limitCatalog,
            select: {
              id: true,
              name: true,
              pricePaise: true,
              durationMinutes: true,
              category: { select: { name: true } },
            },
          },
          hours: {
            orderBy: [{ weekday: "asc" }, { openMinute: "asc" }],
            select: { weekday: true, openMinute: true, closeMinute: true },
          },
        },
      });
      if (!branch) return null;
      const [{ now }] = await tx.$queryRaw<
        { now: Date }[]
      >`SELECT CURRENT_TIMESTAMP AS now`;
      const window = dateWindow(now, branch.timezone);
      const ratings = await tx.review.aggregate({
        where: reviewsFor(id),
        _avg: { rating: true },
        _count: true,
      });
      const reviews = await tx.review.findMany({
        where: reviewsFor(id),
        orderBy: { id: "asc" },
        take: 6,
        select: { rating: true, body: true },
      });
      const holidays = await tx.businessHoliday.findMany({
        where: {
          branchId: branch.id,
          date: {
            gte: new Date(window.today),
            lte: new Date(window.lastDate),
          },
        },
        orderBy: { date: "asc" },
        select: { date: true },
      });
      const preferred = slotId
        ? await tx.slot.findFirst({
            where: {
              id: slotId,
              branchId: branch.id,
              retiredAt: null,
              startsAt: { gt: now },
              resource: { archivedAt: null },
              service: { archivedAt: null },
            },
            select: { startsAt: true },
          })
        : null;
      const dates = await tx.$queryRaw<
        { date: string }[]
      >`SELECT DISTINCT to_char(s."startsAt" AT TIME ZONE br.timezone,'YYYY-MM-DD') AS date
        FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
        JOIN "Service" v ON v.id=s."serviceId" JOIN "Resource" r ON r.id=s."resourceId"
        WHERE br.id=${branch.id}::uuid AND ${publicSlot}
        AND s."startsAt"<(${window.lastDate}::date+1)::timestamp AT TIME ZONE br.timezone
        ORDER BY date LIMIT ${horizon}`;
      const images = [...new Set(branch.resources.flatMap((r) => r.imageUrls))]
        .filter((source) => {
          const url = URL.parse(source);
          return url?.protocol === "https:" && !url.username && !url.password;
        })
        .slice(0, 12);
      const preferredDate =
        preferred && dateKey(preferred.startsAt, branch.timezone);
      return {
        id,
        name: branch.business.name,
        branch: {
          id: branch.id,
          name: branch.name,
          locality: branch.locality,
          timezone: branch.timezone,
          latitude: branch.latitude,
          longitude: branch.longitude,
        },
        branches: branch.business.branches,
        resources: branch.resources.map(({ id, name, capacity }) => ({
          id,
          name,
          capacity,
        })),
        services: branch.services.map(({ category, ...service }) => ({
          ...service,
          category: category.name,
        })),
        images,
        hours: branch.hours,
        holidays: holidays.map(({ date }) => date.toISOString().slice(0, 10)),
        ...window,
        dates: dates.map(({ date }) => date),
        preferredDate:
          preferredDate && preferredDate <= window.lastDate
            ? preferredDate
            : null,
        rating: ratings._avg.rating,
        reviewCount: ratings._count,
        reviews,
        cancellation: {
          leadMinutes:
            branch.business.cancelLeadMinutes ?? cancellationLeadMinutes(),
          refundBps: branch.business.refundBps,
        },
      };
    },
    { isolationLevel: "RepeatableRead" },
  );
}

export type AvailabilityInput = {
  branch: string;
  date: string;
  resource?: string;
  service?: string;
  slot?: string;
  page: number;
};
type SlotRow = {
  id: string;
  status: SlotStatus;
  startsAt: Date;
  endsAt: Date;
  resourceId: string;
  resource: string;
  serviceId: string;
  service: string;
  capacity: number;
  dealId: string | null;
  price: number;
  original: number;
  discount: number;
  cutoffAt: Date | null;
  nextPriceAt: Date | null;
};

export function readAvailability(id: string, filter: AvailabilityInput) {
  return database().$transaction(
    async (tx) => {
      const branch = await tx.businessBranch.findFirst({
        where: publicBranch(id, filter.branch),
        select: { id: true, timezone: true },
      });
      if (!branch) return { status: "missing" } as const;
      const [{ now }] = await tx.$queryRaw<
        { now: Date }[]
      >`SELECT CURRENT_TIMESTAMP AS now`;
      const window = dateWindow(now, branch.timezone);
      if (filter.date < window.today || filter.date > window.lastDate) {
        return { status: "date", ...window } as const;
      }
      const scope = [
        Prisma.sql`br.id=${branch.id}::uuid`,
        publicSlot,
        Prisma.sql`s."startsAt">=(${filter.date}::date::timestamp AT TIME ZONE br.timezone)
        AND s."startsAt"<((${filter.date}::date+1)::timestamp AT TIME ZONE br.timezone)`,
      ];
      if (filter.resource)
        scope.push(Prisma.sql`r.id=${filter.resource}::uuid`);
      if (filter.service) scope.push(Prisma.sql`v.id=${filter.service}::uuid`);
      const preferred = filter.slot
        ? Prisma.sql`(s.id=${filter.slot}::uuid) DESC,`
        : Prisma.empty;
      const rows = await tx.$queryRaw<
        SlotRow[]
      >`SELECT s.id,s.status,s."startsAt",s."endsAt",
      r.id AS "resourceId",r.name AS resource,r.capacity,v.id AS "serviceId",v.name AS service,${quoteColumns}
      FROM "Slot" s JOIN "BusinessBranch" br ON br.id=s."branchId" JOIN "Business" b ON b.id=br."businessId"
      JOIN "Service" v ON v.id=s."serviceId" JOIN "Resource" r ON r.id=s."resourceId"
      ${eligibleDeal()}
      WHERE ${Prisma.join(scope, " AND ")}
      ORDER BY ${preferred} s."startsAt",s.id
      LIMIT ${availabilityPageSize + 1} OFFSET ${(filter.page - 1) * availabilityPageSize}`;
      return {
        status: "ok",
        data: {
          ...window,
          date: filter.date,
          timezone: branch.timezone,
          observedAt: now,
          page: filter.page,
          nextPage:
            rows.length > availabilityPageSize && filter.page < 100
              ? filter.page + 1
              : null,
          items: rows
            .slice(0, availabilityPageSize)
            .map(
              ({
                dealId,
                price,
                original,
                discount,
                cutoffAt,
                nextPriceAt,
                ...slot
              }) => ({
                ...slot,
                quote:
                  slot.status === "AVAILABLE"
                    ? {
                        dealId,
                        price,
                        original,
                        discount,
                        cutoffAt,
                        nextPriceAt,
                      }
                    : null,
              }),
            ),
        },
      } as const;
    },
    { isolationLevel: "RepeatableRead" },
  );
}
