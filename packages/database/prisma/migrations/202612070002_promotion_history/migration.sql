-- CreateTable
CREATE TABLE "SettlementReversal" (
    "refundId" UUID NOT NULL,
    "bookingId" UUID NOT NULL,
    "paidRefundPaise" INTEGER NOT NULL,
    "merchantReversalPaise" INTEGER NOT NULL,
    "commissionReversalPaise" INTEGER NOT NULL,
    "platformReversalPaise" INTEGER NOT NULL,
    "taxReversalPaise" INTEGER NOT NULL,
    "at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "SettlementReversal_pkey" PRIMARY KEY ("refundId")
);

-- CreateIndex
CREATE INDEX "SettlementReversal_bookingId_idx" ON "SettlementReversal"("bookingId");

-- AddForeignKey
ALTER TABLE "SettlementReversal" ADD CONSTRAINT "SettlementReversal_refundId_fkey" FOREIGN KEY ("refundId") REFERENCES "Refund"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "SettlementReversal" ADD CONSTRAINT "SettlementReversal_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES "BookingSettlement"("bookingId") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE FUNCTION slotswap_keep_financial_snapshot() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 RAISE EXCEPTION 'A finalized financial snapshot is immutable';
END;
$$;
CREATE TRIGGER immutable_settlement BEFORE UPDATE OR DELETE ON "BookingSettlement" FOR EACH ROW EXECUTE FUNCTION slotswap_keep_financial_snapshot();
CREATE TRIGGER immutable_reversal BEFORE UPDATE OR DELETE ON "SettlementReversal" FOR EACH ROW EXECUTE FUNCTION slotswap_keep_financial_snapshot();
CREATE TRIGGER immutable_quote BEFORE UPDATE OR DELETE ON "CheckoutQuote" FOR EACH ROW WHEN (OLD."bookingId" IS NOT NULL) EXECUTE FUNCTION slotswap_keep_financial_snapshot();
CREATE TRIGGER immutable_promotion_event BEFORE UPDATE OR DELETE ON "PromotionEvent" FOR EACH ROW EXECUTE FUNCTION slotswap_keep_financial_snapshot();
