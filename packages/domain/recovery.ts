import type { Prisma } from "@prisma/client";
import { database } from "@slotswap/database";
import { BookingError } from "./state";
type Tx = Prisma.TransactionClient;

export async function quote(
  tx: Tx,
  businessId: string,
  original: number,
  fixed: number | null,
  startsAt: Date,
  at: Date,
) {
  const [row] = await tx.$queryRaw<
    { price: number | null }[]
  >`SELECT slotswap_quote(${businessId}::uuid,${original}::int,${fixed}::int,${startsAt}::timestamptz,${at}::timestamptz) AS price`;
  if (fixed !== null && row.price !== fixed) return null;
  return row.price;
}
type Publish = {
  slotId: string;
  fixed: number | null;
  cutoffBefore: number;
  sourceBookingId?: string;
};
export async function publish(
  tx: Tx,
  businessId: string,
  input: Publish,
  now: Date,
) {
  // The caller holds the business write lock (owner) or the shared business and exclusive slot locks (cancellation).
  const automatic = !!input.sourceBookingId;
  function ineligible(message: string): null {
    if (automatic) return null;
    throw new BookingError(409, "DEAL_UNAVAILABLE", message);
  }
  const slot = await tx.slot.findFirst({
    where: { id: input.slotId, resource: { branch: { businessId } } },
    include: { service: true, resource: true },
  });
  if (!slot)
    throw new BookingError(
      404,
      "NOT_FOUND",
      "Slot not found in this business.",
    );
  const biz = await tx.business.findUniqueOrThrow({
    where: { id: businessId },
  });
  const lead = +slot.startsAt - +now;
  if (automatic && (!biz.autoPublish || lead > biz.maxWindowMinutes * 60000))
    return null;
  const cutoffAt = new Date(
    +slot.startsAt -
      60000 * (automatic ? biz.minLeadMinutes : input.cutoffBefore),
  );
  if (
    biz.status !== "APPROVED" ||
    biz.archivedAt ||
    slot.retiredAt ||
    slot.resource.archivedAt ||
    slot.service.archivedAt ||
    slot.status !== "AVAILABLE" ||
    cutoffAt <= now
  )
    return ineligible(
      "Only available appointments before their cutoff can be published.",
    );
  if (
    await tx.deal.count({
      where: { slotId: slot.id, status: "ACTIVE", cutoffAt: { gt: now } },
    })
  )
    return ineligible("This appointment already has a published offer.");
  const original = slot.resource.pricePaise ?? slot.service.pricePaise;
  if (
    biz.minimumPaise > original ||
    (input.fixed !== null && input.fixed > original)
  )
    return ineligible(
      "The minimum or fixed price exceeds the regular appointment price.",
    );
  const price = await quote(
    tx,
    biz.id,
    original,
    input.fixed,
    slot.startsAt,
    now,
  );
  if (price === null)
    return ineligible(
      "The requested price is outside the business price limits.",
    );
  const deal = await tx.deal.create({
    data: {
      slotId: slot.id,
      managed: true,
      originalPaise: original,
      pricePaise: price,
      fixedPricePaise: input.fixed,
      status: "ACTIVE",
      cutoffAt,
      sourceBookingId: input.sourceBookingId,
    },
  });
  await tx.outboxEvent.create({
    data: {
      kind: "deal.published",
      payload: { dealId: deal.id, slotId: slot.id, businessId },
    },
  });
  return deal;
}
export async function expireDeals(
  tx: Tx = database(),
  slotId: string | null = null,
) {
  // One statement rechecks state and emits one event per transition even with concurrent workers.
  return tx.$executeRaw`WITH candidates AS (
    SELECT id FROM "Deal" WHERE (${slotId}::uuid IS NULL OR "slotId"=${slotId}::uuid) AND status='ACTIVE' AND "cutoffAt"<=statement_timestamp()
    ORDER BY "cutoffAt",id LIMIT 100 FOR UPDATE SKIP LOCKED
  ), due AS (
    UPDATE "Deal" d SET status='EXPIRED' FROM candidates c WHERE d.id=c.id
    RETURNING d.id,d."slotId")
    INSERT INTO "OutboxEvent"(id,kind,payload)
    SELECT gen_random_uuid(),'deal.expired',jsonb_build_object('dealId',due.id,'slotId',s.id,'businessId',br."businessId")
    FROM due JOIN "Slot" s ON s.id=due."slotId" JOIN "BusinessBranch" br ON br.id=s."branchId"`;
}
