-- Keep past refund IDs and all financial values. A cancellation can reverse a subsidy even when no customer money moved.
ALTER TABLE "SettlementReversal" ADD COLUMN id UUID NOT NULL DEFAULT gen_random_uuid();
ALTER TABLE "SettlementReversal" DROP CONSTRAINT "SettlementReversal_pkey",
  ADD PRIMARY KEY (id), ALTER COLUMN "refundId" DROP NOT NULL;
CREATE UNIQUE INDEX "SettlementReversal_refundId_key" ON "SettlementReversal"("refundId");
CREATE UNIQUE INDEX "SettlementReversal_zero_booking_key" ON "SettlementReversal"("bookingId") WHERE "refundId" IS NULL;
ALTER TABLE "SettlementReversal" ADD CHECK ("refundId" IS NOT NULL OR "paidRefundPaise" = 0);
