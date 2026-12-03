import { Temporal } from "@js-temporal/polyfill";
import { type Tx, ManagementError, requireMatch } from "./http";
type Window = { weekday: number; openMinute: number; closeMinute: number };
export function dayBounds(date: string, zone: string) {
  const day = Temporal.PlainDate.from(date);
  return {
    start: new Date(day.toZonedDateTime(zone).epochMilliseconds),
    end: new Date(day.add({ days: 1 }).toZonedDateTime(zone).epochMilliseconds),
  };
}
function ranges(date: string, zone: string, hours: Window[]) {
  const day = Temporal.PlainDate.from(date);
  const at = (minute: number) =>
    day.toPlainDateTime().add({ minutes: minute }).toZonedDateTime(zone)
      .epochMilliseconds;
  return hours
    .filter((h) => h.weekday === day.dayOfWeek % 7)
    .map((h) => ({ start: at(h.openMinute), end: at(h.closeMinute) }));
}
const scheduleSelect = {
  timezone: true,
  hours: true,
  holidays: { select: { date: true } },
} as const;
export async function generate(
  tx: Tx,
  branchId: string,
  serviceId: string,
  resourceId: string,
  date: string,
) {
  const branch = await tx.businessBranch.findUniqueOrThrow({
    where: { id: branchId },
    select: scheduleSelect,
  });
  const service = await tx.service.findFirst({
    where: { id: serviceId, branchId, archivedAt: null },
  });
  const resource = await tx.resource.findFirst({
    where: { id: resourceId, branchId, archivedAt: null },
  });
  requireMatch(service);
  requireMatch(resource);
  if (resource.categoryId && resource.categoryId !== service.categoryId)
    throw new ManagementError(409, "Select a compatible service and resource.");
  const slots = [];
  const duration = service.durationMinutes * 60000;
  const now = Date.now();
  if (
    !branch.holidays.some((h) => h.date.toISOString().slice(0, 10) === date)
  ) {
    for (const window of ranges(date, branch.timezone, branch.hours)) {
      for (
        let start = window.start;
        start + duration <= window.end;
        start += duration
      ) {
        if (start >= now)
          slots.push({
            branchId,
            serviceId,
            resourceId,
            startsAt: new Date(start),
            endsAt: new Date(start + duration),
          });
      }
    }
  }
  // ON CONFLICT DO NOTHING also skips intervals covered by the GiST exclusion constraint.
  const count = slots.length
    ? (await tx.slot.createMany({ data: slots, skipDuplicates: true })).count
    : 0;
  return {
    count,
    message: count === 1 ? "1 slot generated." : count + " slots generated.",
  };
}
export async function reconcile(tx: Tx, branchId: string, unblockId?: string) {
  const branch = await tx.businessBranch.findUniqueOrThrow({
    where: { id: branchId },
    select: scheduleSelect,
  });
  const holidays = new Set(
    branch.holidays.map((h) => h.date.toISOString().slice(0, 10)),
  );
  const slots = await tx.slot.findMany({
    where: {
      branchId,
      retiredAt: null,
      endsAt: { gt: new Date() },
      ...(unblockId ? { id: unblockId } : { status: { not: "BLOCKED" } }),
    },
    include: { resource: true, service: true },
  });
  const invalid = [];
  for (const slot of slots) {
    const date = Temporal.Instant.fromEpochMilliseconds(+slot.startsAt)
      .toZonedDateTimeISO(branch.timezone)
      .toPlainDate()
      .toString();
    const compatible =
      !slot.resource.archivedAt &&
      !slot.service.archivedAt &&
      (!slot.resource.categoryId ||
        slot.resource.categoryId === slot.service.categoryId);
    const inHours = ranges(date, branch.timezone, branch.hours).some(
      (w) => w.start <= +slot.startsAt && w.end >= +slot.endsAt,
    );
    if (
      compatible &&
      inHours &&
      !holidays.has(date) &&
      +slot.endsAt - +slot.startsAt === slot.service.durationMinutes * 60000
    )
      continue;
    if (unblockId) {
      await tx.slot.update({
        where: { id: unblockId },
        data: { retiredAt: new Date() },
      });
      return false;
    }
    if (slot.status !== "AVAILABLE")
      throw new ManagementError(
        409,
        "This change conflicts with a held or booked appointment.",
      );
    invalid.push(slot.id);
  }
  if (invalid.length) await block(tx, invalid, true);
  return true;
}
export async function block(tx: Tx, ids: string[], retire = false) {
  const changed = await tx.slot.updateMany({
    where: { id: { in: ids }, status: "AVAILABLE" },
    data: { status: "BLOCKED", retiredAt: retire ? new Date() : null },
  });
  if (changed.count !== ids.length)
    throw new ManagementError(
      409,
      "Slot availability changed. Refresh and try again.",
    );
  await tx.deal.updateMany({
    where: { slotId: { in: ids }, status: "ACTIVE" },
    data: { status: "WITHDRAWN" },
  });
}
