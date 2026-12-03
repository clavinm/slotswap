ALTER TABLE "Booking" ADD COLUMN "originalPaise" INTEGER;
ALTER TABLE "Payment" ADD COLUMN "method" TEXT, ADD COLUMN "scenario" TEXT,
  ADD COLUMN "dueAt" TIMESTAMPTZ(3), ADD COLUMN "checkoutUrl" TEXT;
ALTER TABLE "Refund" ADD COLUMN "status" TEXT NOT NULL DEFAULT 'SUCCEEDED';
CREATE UNIQUE INDEX "Payment_one_checkout" ON "Payment" ("bookingId")
  WHERE provider IN ('juspay-sandbox','local-simulation');
CREATE INDEX "Payment_due" ON "Payment" ("dueAt") WHERE "dueAt" IS NOT NULL;
