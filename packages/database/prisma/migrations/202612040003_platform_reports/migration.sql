ALTER TABLE "User" ADD COLUMN suspended boolean NOT NULL DEFAULT false;
CREATE TABLE "PlatformSettings" (
  id integer PRIMARY KEY CHECK (id=1), "commissionBps" integer NOT NULL CHECK ("commissionBps" BETWEEN 0 AND 10000)
);
CREATE TABLE "Dispute" (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  "bookingId" uuid NOT NULL UNIQUE REFERENCES "Booking"(id) ON DELETE RESTRICT,
  reason text NOT NULL,
  "createdAt" timestamptz(3) NOT NULL DEFAULT now(),
  resolution text,
  "resolvedAt" timestamptz(3),
  CHECK ((resolution IS NULL) = ("resolvedAt" IS NULL))
);
CREATE INDEX "Slot_startsAt_idx" ON "Slot"("startsAt");
CREATE INDEX "Booking_slotId_idx" ON "Booking"("slotId");
CREATE INDEX "Payment_bookingId_idx" ON "Payment"("bookingId");
CREATE INDEX "Refund_paymentId_idx" ON "Refund"("paymentId");
