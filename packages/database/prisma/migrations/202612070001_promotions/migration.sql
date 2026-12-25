-- CreateEnum
CREATE TYPE "CampaignState" AS ENUM ('DRAFT', 'SCHEDULED', 'ACTIVE', 'PAUSED', 'EXHAUSTED', 'EXPIRED', 'ARCHIVED');

-- CreateEnum
CREATE TYPE "RedemptionState" AS ENUM ('RESERVED', 'REDEEMED', 'RELEASED', 'EXPIRED', 'REVERSED');

-- CreateEnum
CREATE TYPE "CouponAccess" AS ENUM ('PUBLIC', 'HIDDEN', 'PRIVATE', 'FIRST_TIME_CUSTOMERS', 'SELECTED_CUSTOMERS');

-- CreateEnum
CREATE TYPE "FundingSource" AS ENUM ('MERCHANT', 'PLATFORM', 'SHARED', 'PAYMENT_PARTNER');

-- CreateTable
CREATE TABLE "PromotionGroup" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "perCustomer" INTEGER NOT NULL,

    CONSTRAINT "PromotionGroup_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "Promotion" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT NOT NULL DEFAULT '',
    "terms" TEXT NOT NULL DEFAULT '',
    "state" "CampaignState" NOT NULL DEFAULT 'DRAFT',
    "version" INTEGER NOT NULL DEFAULT 1,
    "access" "CouponAccess" NOT NULL DEFAULT 'PUBLIC',
    "listed" BOOLEAN NOT NULL DEFAULT true,
    "automatic" BOOLEAN NOT NULL DEFAULT false,
    "percent" BOOLEAN NOT NULL DEFAULT false,
    "value" INTEGER NOT NULL,
    "cap" INTEGER,
    "minimum" INTEGER NOT NULL DEFAULT 0,
    "originalBase" BOOLEAN NOT NULL DEFAULT false,
    "startsAt" TIMESTAMPTZ(3) NOT NULL,
    "endsAt" TIMESTAMPTZ(3) NOT NULL,
    "appointmentFrom" TIMESTAMPTZ(3),
    "appointmentUntil" TIMESTAMPTZ(3),
    "weekdays" INTEGER[] DEFAULT ARRAY[]::INTEGER[],
    "minuteFrom" INTEGER,
    "minuteUntil" INTEGER,
    "locality" TEXT,
    "businessId" UUID,
    "branchId" UUID,
    "categoryId" UUID,
    "serviceId" UUID,
    "resourceId" UUID,
    "firstOnly" BOOLEAN NOT NULL DEFAULT false,
    "perUser" INTEGER,
    "totalLimit" INTEGER,
    "daily" INTEGER,
    "weekly" INTEGER,
    "monthly" INTEGER,
    "budget" INTEGER,
    "funding" "FundingSource" NOT NULL DEFAULT 'PLATFORM',
    "merchantBps" INTEGER NOT NULL DEFAULT 0,
    "stackDeal" BOOLEAN NOT NULL DEFAULT false,
    "stackAuto" BOOLEAN NOT NULL DEFAULT false,
    "exclusiveGroup" TEXT,
    "priority" INTEGER NOT NULL DEFAULT 0,
    "restoration" TEXT NOT NULL DEFAULT 'NEVER_RESTORE',
    "cutoffMinutes" INTEGER NOT NULL DEFAULT 0,
    "groupId" UUID,

    CONSTRAINT "Promotion_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CouponCode" (
    "id" UUID NOT NULL,
    "code" TEXT NOT NULL,
    "promotionId" UUID NOT NULL,
    "expiresAt" TIMESTAMPTZ(3),

    CONSTRAINT "CouponCode_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PromotionAssignment" (
    "promotionId" UUID NOT NULL,
    "customerId" UUID NOT NULL,

    CONSTRAINT "PromotionAssignment_pkey" PRIMARY KEY ("promotionId","customerId")
);

-- CreateTable
CREATE TABLE "PromotionRestriction" (
    "id" UUID NOT NULL,
    "customerId" UUID NOT NULL,
    "promotionId" UUID,
    "groupId" UUID,
    "reason" TEXT NOT NULL,
    "until" TIMESTAMPTZ(3),
    "revokedAt" TIMESTAMPTZ(3),

    CONSTRAINT "PromotionRestriction_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "BookingCart" (
    "id" UUID NOT NULL,
    "customerId" UUID NOT NULL,
    "slotId" UUID NOT NULL,
    "dealId" UUID,
    "couponId" UUID,
    "version" INTEGER NOT NULL DEFAULT 1,
    "status" TEXT NOT NULL DEFAULT 'OPEN',
    "updatedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "BookingCart_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CheckoutQuote" (
    "id" UUID NOT NULL,
    "cartId" UUID NOT NULL,
    "version" INTEGER NOT NULL,
    "bill" JSONB NOT NULL,
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expiresAt" TIMESTAMPTZ(3) NOT NULL,
    "bookingId" UUID,

    CONSTRAINT "CheckoutQuote_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "CouponRedemption" (
    "id" UUID NOT NULL,
    "promotionId" UUID NOT NULL,
    "groupSnapshot" UUID,
    "couponId" UUID,
    "customerId" UUID NOT NULL,
    "bookingId" UUID NOT NULL,
    "firstOnly" BOOLEAN NOT NULL,
    "amount" INTEGER NOT NULL,
    "merchant" INTEGER NOT NULL,
    "platform" INTEGER NOT NULL,
    "restoration" TEXT NOT NULL,
    "cutoffMinutes" INTEGER NOT NULL,
    "status" "RedemptionState" NOT NULL DEFAULT 'RESERVED',
    "createdAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "CouponRedemption_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "PromotionEvent" (
    "id" UUID NOT NULL,
    "promotionId" UUID,
    "actorId" UUID,
    "action" TEXT NOT NULL,
    "details" JSONB NOT NULL,
    "at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "PromotionEvent_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "BookingSettlement" (
    "bookingId" UUID NOT NULL,
    "bill" JSONB NOT NULL,
    "merchantPaise" INTEGER NOT NULL,
    "platformPaise" INTEGER NOT NULL,

    CONSTRAINT "BookingSettlement_pkey" PRIMARY KEY ("bookingId")
);

-- CreateTable
CREATE TABLE "BranchCharges" (
    "branchId" UUID NOT NULL,
    "feePaise" INTEGER NOT NULL DEFAULT 0,
    "serviceTaxBps" INTEGER NOT NULL DEFAULT 0,
    "feeTaxBps" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "BranchCharges_pkey" PRIMARY KEY ("branchId")
);

-- CreateIndex
CREATE INDEX "Promotion_state_startsAt_endsAt_idx" ON "Promotion"("state", "startsAt", "endsAt");

-- CreateIndex
CREATE INDEX "Promotion_businessId_idx" ON "Promotion"("businessId");

-- CreateIndex
CREATE UNIQUE INDEX "CouponCode_code_key" ON "CouponCode"("code");

-- CreateIndex
CREATE INDEX "PromotionRestriction_customerId_revokedAt_idx" ON "PromotionRestriction"("customerId", "revokedAt");

-- CreateIndex
CREATE INDEX "BookingCart_customerId_status_idx" ON "BookingCart"("customerId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "CheckoutQuote_bookingId_key" ON "CheckoutQuote"("bookingId");

-- CreateIndex
CREATE INDEX "CheckoutQuote_cartId_version_idx" ON "CheckoutQuote"("cartId", "version");

-- CreateIndex
CREATE INDEX "CouponRedemption_promotionId_status_createdAt_idx" ON "CouponRedemption"("promotionId", "status", "createdAt");

-- CreateIndex
CREATE INDEX "CouponRedemption_customerId_status_idx" ON "CouponRedemption"("customerId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "CouponRedemption_bookingId_promotionId_key" ON "CouponRedemption"("bookingId", "promotionId");

-- CreateIndex
CREATE INDEX "PromotionEvent_promotionId_at_idx" ON "PromotionEvent"("promotionId", "at");

-- AddForeignKey
ALTER TABLE "Promotion" ADD CONSTRAINT "Promotion_businessId_fkey" FOREIGN KEY ("businessId") REFERENCES "Business"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Promotion" ADD CONSTRAINT "Promotion_branchId_fkey" FOREIGN KEY ("branchId") REFERENCES "BusinessBranch"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Promotion" ADD CONSTRAINT "Promotion_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "Category"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Promotion" ADD CONSTRAINT "Promotion_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES "Service"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Promotion" ADD CONSTRAINT "Promotion_resourceId_fkey" FOREIGN KEY ("resourceId") REFERENCES "Resource"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Promotion" ADD CONSTRAINT "Promotion_groupId_fkey" FOREIGN KEY ("groupId") REFERENCES "PromotionGroup"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CouponCode" ADD CONSTRAINT "CouponCode_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES "Promotion"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionAssignment" ADD CONSTRAINT "PromotionAssignment_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES "Promotion"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionAssignment" ADD CONSTRAINT "PromotionAssignment_customerId_fkey" FOREIGN KEY ("customerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionRestriction" ADD CONSTRAINT "PromotionRestriction_customerId_fkey" FOREIGN KEY ("customerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionRestriction" ADD CONSTRAINT "PromotionRestriction_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES "Promotion"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionRestriction" ADD CONSTRAINT "PromotionRestriction_groupId_fkey" FOREIGN KEY ("groupId") REFERENCES "PromotionGroup"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BookingCart" ADD CONSTRAINT "BookingCart_customerId_fkey" FOREIGN KEY ("customerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BookingCart" ADD CONSTRAINT "BookingCart_slotId_fkey" FOREIGN KEY ("slotId") REFERENCES "Slot"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BookingCart" ADD CONSTRAINT "BookingCart_dealId_fkey" FOREIGN KEY ("dealId") REFERENCES "Deal"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BookingCart" ADD CONSTRAINT "BookingCart_couponId_fkey" FOREIGN KEY ("couponId") REFERENCES "CouponCode"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CheckoutQuote" ADD CONSTRAINT "CheckoutQuote_cartId_fkey" FOREIGN KEY ("cartId") REFERENCES "BookingCart"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CheckoutQuote" ADD CONSTRAINT "CheckoutQuote_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES "Booking"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CouponRedemption" ADD CONSTRAINT "CouponRedemption_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES "Promotion"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CouponRedemption" ADD CONSTRAINT "CouponRedemption_couponId_fkey" FOREIGN KEY ("couponId") REFERENCES "CouponCode"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CouponRedemption" ADD CONSTRAINT "CouponRedemption_customerId_fkey" FOREIGN KEY ("customerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "CouponRedemption" ADD CONSTRAINT "CouponRedemption_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES "Booking"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionEvent" ADD CONSTRAINT "PromotionEvent_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES "Promotion"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BookingSettlement" ADD CONSTRAINT "BookingSettlement_bookingId_fkey" FOREIGN KEY ("bookingId") REFERENCES "Booking"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "BranchCharges" ADD CONSTRAINT "BranchCharges_branchId_fkey" FOREIGN KEY ("branchId") REFERENCES "BusinessBranch"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


ALTER TABLE "Booking" DROP CONSTRAINT "Booking_check", ADD CONSTRAINT "Booking_check" CHECK ("pricePaise" >= 0 AND "commissionPaise" BETWEEN 0 AND greatest("originalPaise","pricePaise") AND "commissionBps" BETWEEN 0 AND 10000);
CREATE UNIQUE INDEX "BookingCart_open_customer" ON "BookingCart"("customerId") WHERE status='OPEN';
ALTER TABLE "CouponCode" ADD CHECK (code ~ '^[A-Z0-9][A-Z0-9_-]{2,31}$');
ALTER TABLE "Promotion" ADD CHECK (value > 0 AND (NOT percent OR value<=10000) AND minimum>=0 AND cap>=0 AND budget>=0 AND "startsAt"<"endsAt" AND "perUser">0 AND "totalLimit">0 AND daily>0 AND weekly>0 AND monthly>0 AND "minuteFrom" BETWEEN 0 AND 1439 AND "minuteUntil" BETWEEN 1 AND 1440 AND "minuteFrom"<"minuteUntil" AND "merchantBps" BETWEEN 0 AND 10000 AND "cutoffMinutes">=0);
ALTER TABLE "PromotionRestriction" ADD CHECK (num_nonnulls("groupId","promotionId")<=1);
ALTER TABLE "CouponRedemption" ADD CHECK (amount>0 AND merchant>=0 AND platform>=0 AND merchant+platform=amount);
ALTER TABLE "PromotionGroup" ADD CHECK ("perCustomer">0);
ALTER TABLE "BranchCharges" ADD CHECK ("feePaise">=0 AND "serviceTaxBps" BETWEEN 0 AND 10000 AND "feeTaxBps" BETWEEN 0 AND 10000);
