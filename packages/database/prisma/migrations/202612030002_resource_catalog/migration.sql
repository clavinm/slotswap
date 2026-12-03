BEGIN;
ALTER TABLE "Resource"
 ADD COLUMN "categoryId" UUID REFERENCES "Category"(id) ON DELETE RESTRICT ON UPDATE CASCADE,
 ADD COLUMN "imageUrls" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
 ADD COLUMN "pricePaise" INTEGER CHECK ("pricePaise" >= 0);
-- Core catalog is available even on installations without demonstration users.
INSERT INTO "Category" (id,name) VALUES
 ('5dae0964-91d9-5aa3-adec-220595d0a2ba','Sports courts'),
 ('0f3bc142-5e60-5bc5-a776-ed580362a85b','Salons'),
 ('c08a0a09-c929-5676-afbf-ed7098699b11','Gaming centres')
ON CONFLICT DO NOTHING;
COMMIT;
