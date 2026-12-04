import { database } from "@slotswap/database";
import { Prisma } from "@prisma/client";
import { expireLocked, lockSlot } from "./bookings";
import { quote } from "./recovery";
type Tx = Prisma.TransactionClient;
const channels = ["in_app", "email", "whatsapp"];
type Notice = {
  userId: string;
  kind: string;
  message: string;
  key: string;
  href: string;
  allowed?: string[];
};

async function notify(tx: Tx, notice: Notice) {
  const user = await tx.user.findUniqueOrThrow({
    where: { id: notice.userId },
    select: { alertChannels: true },
  });
  const selected = channels.filter(
    (channel) =>
      user.alertChannels.includes(channel) &&
      (!notice.allowed || notice.allowed.includes(channel)),
  );
  if (!selected.length) return;
  const [created] = await tx.notification.createManyAndReturn({
    data: [
      {
        kind: notice.kind,
        message: notice.message,
        dedupeKey: notice.key,
        href: notice.href,
        userId: notice.userId,
        inApp: selected.includes("in_app"),
      },
    ],
    skipDuplicates: true,
    select: { id: true },
  });
  if (!created) return;
  // These rows are the simulated adapters' complete side effect. Nothing leaves the database.
  await tx.notificationDelivery.createMany({
    data: selected
      .filter((channel) => channel !== "in_app")
      .map((channel) => ({ channel, notificationId: created.id })),
  });
  if (selected.includes("in_app"))
    await tx.outboxEvent.create({
      data: {
        kind: "notification.created",
        payload: { userId: notice.userId, notificationId: created.id },
      },
    });
}
async function matchDeal(
  tx: Tx,
  dealId: string,
  reduced = false,
  waitlistId?: string,
) {
  const deal = await tx.deal.findUnique({
    where: { id: dealId },
    include: {
      slot: {
        include: {
          resource: true,
          service: { include: { branch: { include: { business: true } } } },
        },
      },
    },
  });
  if (!deal) return;
  const slot = deal.slot,
    branch = slot.service.branch,
    business = branch.business,
    now = new Date();
  if (
    deal.status !== "ACTIVE" ||
    deal.cutoffAt <= now ||
    slot.startsAt <= now ||
    slot.retiredAt ||
    slot.status !== "AVAILABLE" ||
    slot.service.archivedAt ||
    slot.resource.archivedAt ||
    business.archivedAt ||
    business.status !== "APPROVED"
  )
    return;
  const original = Math.min(
    deal.originalPaise,
    slot.resource.pricePaise ?? slot.service.pricePaise,
  );
  const price = deal.managed
    ? await quote(
        tx,
        business.id,
        original,
        deal.fixedPricePaise,
        slot.startsAt,
        now,
      )
    : deal.pricePaise;
  if (price === null) return;
  const matches = await tx.waitlist.findMany({
    where: {
      id: waitlistId,
      categoryId: slot.service.categoryId,
      locality: { equals: branch.locality, mode: "insensitive" },
      startsAt: { lte: slot.startsAt },
      endsAt: { gte: slot.endsAt },
      maxPricePaise: { gte: price },
      AND: [
        { OR: [{ businessId: null }, { businessId: business.id }] },
        { OR: [{ resourceId: null }, { resourceId: slot.resourceId }] },
      ],
    },
    orderBy: { id: "asc" },
    select: { id: true, userId: true, channels: true },
  });
  for (const waitlist of matches)
    await notify(tx, {
      userId: waitlist.userId,
      kind: reduced ? "deal.price_reduced" : "waitlist.match",
      key: "match/" + deal.id + "/" + waitlist.id,
      allowed: waitlist.channels,
      message:
        (reduced ? "Price reduced" : "Waitlist match") +
        " · " +
        slot.service.name +
        " at " +
        business.name +
        " · " +
        new Intl.NumberFormat("en-IN", {
          style: "currency",
          currency: "INR",
        }).format(price / 100),
      href:
        "/marketplace/" +
        business.id +
        "?branch=" +
        branch.id +
        "&slot=" +
        slot.id,
    });
}
function property(payload: Prisma.JsonValue, name: string) {
  const value =
    payload && typeof payload === "object" && !Array.isArray(payload)
      ? payload[name]
      : null;
  if (
    typeof value !== "string" ||
    !/^[a-f\d]{8}-(?:[a-f\d]{4}-){3}[a-f\d]{12}$/i.test(value)
  )
    throw new Error("Invalid event identifier");
  return value;
}
async function schedule(tx: Tx, kind: string, bookingId: string, at: Date) {
  await tx.outboxEvent.createMany({
    data: [
      {
        kind,
        payload: { bookingId },
        dispatchAfter: at,
        scheduleKey: kind + "/" + bookingId,
      },
    ],
    skipDuplicates: true,
  });
}
async function bookingEvent(
  tx: Tx,
  kind: string,
  bookingId: string,
  eventId: string,
) {
  const booking = await tx.booking.findUniqueOrThrow({
    where: { id: bookingId },
    include: { slot: { include: { service: true } } },
  });
  const now = new Date(),
    held =
      booking.status === "RESERVED" || booking.status === "PAYMENT_PENDING";
  if (kind === "booking.reserved" && held && booking.expiresAt) {
    await schedule(
      tx,
      "reservation.warning",
      booking.id,
      new Date(+booking.expiresAt - 60000),
    );
    await schedule(tx, "reservation.expiry", booking.id, booking.expiresAt);
  }
  if (kind === "reservation.expiry" && held) {
    const lock = await lockSlot(tx, booking.slotId);
    await expireLocked(tx, booking.slotId, lock.business.id, lock.now);
    return;
  }
  if (
    kind === "booking.confirmed" &&
    booking.status === "CONFIRMED" &&
    booking.slot.startsAt > now
  )
    await schedule(
      tx,
      "appointment.reminder",
      booking.id,
      new Date(+booking.slot.startsAt - 3600000),
    );
  const labels: Record<string, string> = {
    "booking.confirmed": "Booking confirmed",
    "booking.cancelled": "Booking cancelled",
    "booking.completed": "Checked in",
    "payment.refunded": "Refund processed",
    "reservation.warning": "Reservation expires soon",
    "appointment.reminder": "Appointment reminder",
  };
  if (
    (kind === "reservation.warning" &&
      (!held || !booking.expiresAt || booking.expiresAt <= now)) ||
    (kind === "appointment.reminder" &&
      (booking.status !== "CONFIRMED" || booking.slot.startsAt <= now))
  )
    return;
  if (labels[kind])
    await notify(tx, {
      userId: booking.customerId,
      kind,
      key: "event/" + eventId + "/" + booking.customerId,
      message: labels[kind] + " · " + booking.slot.service.name,
      href: "/checkout/" + booking.id,
    });
  if (kind === "booking.cancelled" || kind === "booking.expired") {
    const deals = await tx.deal.findMany({
      where: {
        slotId: booking.slotId,
        status: "ACTIVE",
        cutoffAt: { gt: now },
      },
      select: { id: true },
    });
    for (const deal of deals) await matchDeal(tx, deal.id);
  }
}
export async function processEvent(id: string) {
  await database().$transaction(
    async (tx) => {
      const [event] = await tx.$queryRaw<
        { id: string; kind: string; payload: Prisma.JsonValue }[]
      >`SELECT id,kind,payload FROM "OutboxEvent" WHERE id=${id}::uuid AND "deliveredAt" IS NULL AND "failedAt" IS NULL FOR UPDATE`;
      if (!event) return;
      const { kind, payload } = event;
      if (kind === "deal.published" || kind === "deal.price_reduced")
        await matchDeal(
          tx,
          property(payload, "dealId"),
          kind === "deal.price_reduced",
        );
      else if (kind === "business.approved") {
        const businessId = property(payload, "businessId");
        const members = await tx.businessMembership.findMany({
          where: { businessId, role: "OWNER" },
          include: { business: { select: { name: true } } },
        });
        for (const member of members)
          await notify(tx, {
            userId: member.userId,
            kind,
            key: "event/" + id + "/" + member.userId,
            message: "Business approved · " + member.business.name,
            href: "/workspace/owner/" + businessId,
          });
      } else if (kind === "waitlist.joined") {
        const waitlistId = property(payload, "waitlistId"),
          waitlist = await tx.waitlist.findUnique({
            where: { id: waitlistId },
          });
        if (waitlist) {
          const deals = await tx.deal.findMany({
            where: {
              status: "ACTIVE",
              cutoffAt: { gt: new Date() },
              slot: {
                status: "AVAILABLE",
                startsAt: { gte: waitlist.startsAt },
                endsAt: { lte: waitlist.endsAt },
                resourceId: waitlist.resourceId ?? undefined,
                service: {
                  categoryId: waitlist.categoryId,
                  branch: {
                    businessId: waitlist.businessId ?? undefined,
                    locality: {
                      equals: waitlist.locality,
                      mode: "insensitive",
                    },
                  },
                },
              },
            },
            select: { id: true },
          });
          for (const deal of deals)
            await matchDeal(tx, deal.id, false, waitlist.id);
        }
      } else if (
        kind.startsWith("booking.") ||
        kind.startsWith("reservation.") ||
        kind === "appointment.reminder" ||
        kind === "payment.refunded"
      )
        await bookingEvent(tx, kind, property(payload, "bookingId"), id);
      await tx.outboxEvent.update({
        where: { id },
        data: { deliveredAt: new Date() },
      });
    },
    { maxWait: 10000, timeout: 30000 },
  );
}

// Price cache drives notifications only. Discovery and reservation still quote independently.
export async function refreshDealPrices() {
  return database().$executeRaw`WITH candidates AS (
    SELECT d.id,b.id AS business_id,d."pricePaise" AS old,q.price FROM "Deal" d
    JOIN "Slot" s ON s.id=d."slotId" JOIN "Service" v ON v.id=s."serviceId"
    JOIN "Resource" r ON r.id=s."resourceId" JOIN "BusinessBranch" br ON br.id=s."branchId"
    JOIN "Business" b ON b.id=br."businessId" CROSS JOIN LATERAL (
      SELECT slotswap_quote(b.id,least(d."originalPaise",coalesce(r."pricePaise",v."pricePaise")),d."fixedPricePaise",s."startsAt",statement_timestamp()) AS price) q
    WHERE d.managed AND d.status='ACTIVE' AND d."fixedPricePaise" IS NULL AND d."cutoffAt">statement_timestamp()
    AND s."startsAt">statement_timestamp() AND s.status='AVAILABLE' AND s."retiredAt" IS NULL AND v."archivedAt" IS NULL AND r."archivedAt" IS NULL
    AND b.status='APPROVED' AND b."archivedAt" IS NULL AND q.price<>d."pricePaise" ORDER BY d.id LIMIT 100 FOR UPDATE OF d SKIP LOCKED
  ), changed AS (UPDATE "Deal" d SET "pricePaise"=c.price FROM candidates c WHERE d.id=c.id RETURNING d.id,c.business_id,c.old,c.price)
  INSERT INTO "OutboxEvent"(id,kind,payload) SELECT gen_random_uuid(),CASE WHEN price<old THEN 'deal.price_reduced' ELSE 'deal.price_changed' END,jsonb_build_object('dealId',id,'businessId',business_id) FROM changed`;
}
