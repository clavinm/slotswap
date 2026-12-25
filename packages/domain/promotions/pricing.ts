import type { Prisma, Promotion } from "@prisma/client";
import { quote } from "../recovery";
import { BookingError, unavailable } from "../state";
export type Tx = Prisma.TransactionClient;
export function basis(amount: number, bps: number) {
  return Number((BigInt(amount) * BigInt(bps) + 5000n) / 10000n);
}
export async function slotPrice(
  tx: Tx,
  slotId: string,
  dealId: string | null,
  now: Date,
) {
  const row = await tx.slot.findUnique({
    where: { id: slotId },
    include: {
      resource: true,
      service: {
        include: { branch: { include: { charges: true, business: true } } },
      },
    },
  });
  if (!row) throw new BookingError(404, "NOT_FOUND", "Slot not found.");
  const slot = { ...row, branch: row.service.branch };
  if (
    slot.status !== "AVAILABLE" ||
    slot.retiredAt ||
    slot.startsAt <= now ||
    slot.resource.archivedAt ||
    slot.service.archivedAt ||
    slot.branch.business.status !== "APPROVED" ||
    slot.branch.business.archivedAt
  )
    unavailable();
  let original = slot.resource.pricePaise ?? slot.service.pricePaise,
    sale = original;
  if (dealId) {
    const deal = await tx.deal.findFirst({
      where: { id: dealId, slotId, status: "ACTIVE", cutoffAt: { gt: now } },
    });
    if (!deal)
      throw new BookingError(
        409,
        "DEAL_UNAVAILABLE",
        "This offer is no longer available.",
      );
    original = deal.managed
      ? Math.min(original, deal.originalPaise)
      : deal.originalPaise;
    const price = deal.managed
      ? await quote(
          tx,
          slot.branch.businessId,
          original,
          deal.fixedPricePaise,
          slot.startsAt,
          now,
        )
      : deal.pricePaise;
    if (price === null) unavailable();
    sale = price;
  }
  return { slot, original, sale, dealId };
}
export type Selection = Awaited<ReturnType<typeof slotPrice>>;
export function discount(
  p: Pick<Promotion, "value" | "percent" | "cap" | "originalBase">,
  remaining: number,
  original: number,
) {
  const raw = p.percent
    ? basis(p.originalBase ? original : remaining, p.value)
    : p.value;
  return Math.min(raw, p.cap ?? raw, remaining);
}
export function adjustment(
  p: Promotion,
  amount: number,
  coupon: { id: string; code: string } | null,
) {
  const merchant =
    p.funding === "MERCHANT"
      ? amount
      : p.funding === "SHARED"
        ? basis(amount, p.merchantBps)
        : 0;
  return {
    promotionId: p.id,
    version: p.version,
    title: p.title,
    couponId: coupon?.id ?? null,
    code: coupon?.code ?? null,
    amount,
    merchant,
    platform: amount - merchant,
    funding: p.funding,
    groupSnapshot: p.groupId,
    firstOnly: p.firstOnly || p.access === "FIRST_TIME_CUSTOMERS",
    restoration: p.restoration,
    cutoffMinutes: p.cutoffMinutes,
  };
}
export type Adjustment = ReturnType<typeof adjustment>;
export function priceBill(
  selection: Selection,
  adjustments: Adjustment[],
  commissionBps: number,
) {
  const { slot, sale, original } = selection;
  const merchant = adjustments.reduce((n, a) => n + a.merchant, 0),
    platform = adjustments.reduce((n, a) => n + a.platform, 0);
  const service = sale - merchant - platform,
    charges = slot.branch.charges;
  const fee = charges?.feePaise ?? 0,
    serviceTaxBps = charges?.serviceTaxBps ?? 0,
    feeTaxBps = charges?.feeTaxBps ?? 0;
  const tax = basis(service, serviceTaxBps) + basis(fee, feeTaxBps),
    total = service + fee + tax;
  if (total > 2147483647)
    throw new BookingError(
      422,
      "AMOUNT_LIMIT",
      "This booking exceeds the supported amount.",
    );
  const commission = basis(sale - merchant, commissionBps);
  return {
    currency: "INR",
    slotId: slot.id,
    businessId: slot.branch.businessId,
    branchId: slot.branchId,
    resourceId: slot.resourceId,
    serviceId: slot.serviceId,
    startsAt: slot.startsAt.toISOString(),
    endsAt: slot.endsAt.toISOString(),
    dealId: selection.dealId,
    original,
    sale,
    dealSaving: original - sale,
    adjustments,
    service,
    fee,
    tax,
    serviceTaxBps,
    feeTaxBps,
    total,
    commissionBps,
    commission,
    merchantDiscount: merchant,
    platformDiscount: platform,
    merchantSettlement: sale - merchant - commission,
    platformContribution: commission + fee - platform,
  };
}
export type Bill = ReturnType<typeof priceBill>;
