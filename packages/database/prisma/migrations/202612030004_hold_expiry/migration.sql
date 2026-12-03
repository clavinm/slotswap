BEGIN;
UPDATE "Booking" SET "expiresAt" = "createdAt" + interval '5 minutes'
WHERE status IN ('RESERVED', 'PAYMENT_PENDING') AND "expiresAt" IS NULL;
ALTER TABLE "Booking" ADD CONSTRAINT "Booking_hold_requires_expiry"
  CHECK (status NOT IN ('RESERVED', 'PAYMENT_PENDING') OR "expiresAt" IS NOT NULL);
COMMIT;
