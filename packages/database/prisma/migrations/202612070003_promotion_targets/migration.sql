-- AlterTable
ALTER TABLE "BusinessBranch" ADD COLUMN     "city" TEXT;

-- AlterTable
ALTER TABLE "Promotion" ADD COLUMN     "city" TEXT,
ADD COLUMN     "merchantBudget" INTEGER,
ADD COLUMN     "platformBudget" INTEGER;

-- CreateTable
CREATE TABLE "PromotionTarget" (
    "id" UUID NOT NULL,
    "promotionId" UUID NOT NULL,
    "businessId" UUID,
    "branchId" UUID,
    "categoryId" UUID,
    "serviceId" UUID,
    "resourceId" UUID,

    CONSTRAINT "PromotionTarget_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "PromotionTarget_promotionId_idx" ON "PromotionTarget"("promotionId");

-- AddForeignKey
ALTER TABLE "PromotionTarget" ADD CONSTRAINT "PromotionTarget_promotionId_fkey" FOREIGN KEY ("promotionId") REFERENCES "Promotion"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionTarget" ADD CONSTRAINT "PromotionTarget_businessId_fkey" FOREIGN KEY ("businessId") REFERENCES "Business"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionTarget" ADD CONSTRAINT "PromotionTarget_branchId_fkey" FOREIGN KEY ("branchId") REFERENCES "BusinessBranch"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionTarget" ADD CONSTRAINT "PromotionTarget_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "Category"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionTarget" ADD CONSTRAINT "PromotionTarget_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES "Service"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "PromotionTarget" ADD CONSTRAINT "PromotionTarget_resourceId_fkey" FOREIGN KEY ("resourceId") REFERENCES "Resource"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "PromotionTarget" ADD CHECK (num_nonnulls("businessId","branchId","categoryId","serviceId","resourceId")=1);
ALTER TABLE "Promotion" ADD CHECK ("merchantBudget">=0 AND "platformBudget">=0);
