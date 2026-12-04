import { database } from "@slotswap/database";
import { Temporal } from "@js-temporal/polyfill";
import { ownerScope } from "../businesses";
import { dayBounds } from "./calendar";
import { z } from "zod";
export async function dashboard(
  userId: string,
  id: string,
  branchId?: string,
  day?: string,
  view = "day",
  resourceId?: string,
  state?: string,
) {
  if (!z.uuid().safeParse(id).success) return null;
  const db = database();
  const business = await db.business.findFirst({
    where: { id, ...ownerScope(userId) },
    include: {
      pricingRules: { orderBy: { minutesBefore: "desc" } },
      branches: { orderBy: [{ name: "asc" }, { id: "asc" }] },
    },
  });
  if (!business) return null;
  const branch = branchId
    ? business.branches.find((b) => b.id === branchId)
    : business.branches[0];
  if (branchId && !branch) return null;
  const timezone = branch?.timezone ?? "Asia/Kolkata";
  const date =
    day && z.iso.date().safeParse(day).success
      ? day
      : Temporal.Now.plainDateISO(timezone).toString();
  const bounds = dayBounds(date, timezone);
  const week = view === "week";
  if (week)
    bounds.end = dayBounds(
      Temporal.PlainDate.from(date).add({ days: 6 }).toString(),
      timezone,
    ).end;
  if (resourceId && !z.uuid().safeParse(resourceId).success) return null;
  const stateFilter = z
    .enum(["AVAILABLE", "HELD", "BOOKED", "BLOCKED"])
    .optional()
    .safeParse(state || undefined);
  if (!stateFilter.success) return null;
  const inventory = branch
    ? await db.businessBranch.findFirst({
        where: { id: branch.id, business: { id, ...ownerScope(userId) } },
        include: {
          resources: { orderBy: { name: "asc" } },
          services: { orderBy: { name: "asc" } },
          hours: { orderBy: [{ weekday: "asc" }, { openMinute: "asc" }] },
          holidays: { orderBy: { date: "asc" } },
        },
      })
    : null;
  const slots = branch
    ? await db.slot.findMany({
        where: {
          resource: {
            branch: { id: branch.id, business: { id, ...ownerScope(userId) } },
          },
          retiredAt: null,
          resourceId: resourceId || undefined,
          status: stateFilter.data,
          startsAt: { gte: bounds.start, lt: bounds.end },
        },
        include: {
          bookings: {
            orderBy: { createdAt: "desc" },
            select: {
              id: true,
              status: true,
              pricePaise: true,
              customer: { select: { name: true } },
            },
          },
          deals: {
            where: { status: "ACTIVE", cutoffAt: { gt: new Date() } },
            select: { id: true, cutoffAt: true },
          },
          service: { select: { name: true, pricePaise: true } },
          resource: { select: { name: true, pricePaise: true } },
        },
        orderBy: [{ startsAt: "asc" }, { resourceId: "asc" }],
      })
    : [];
  const categories = await db.category.findMany({ orderBy: { name: "asc" } });
  const interested = await db.waitlist.count({
    where: {
      endsAt: { gt: new Date() },
      OR: [{ businessId: id }, { resource: { branch: { businessId: id } } }],
    },
  });
  return {
    interested,
    week,
    resourceFilter: resourceId ?? "",
    stateFilter: stateFilter.data ?? "",
    business,
    branch: inventory,
    date,
    slots: slots.map((slot) => ({
      ...slot,
      upcoming: +slot.startsAt > Date.now(),
    })),
    categories,
  };
}
export type Dashboard = NonNullable<Awaited<ReturnType<typeof dashboard>>>;
