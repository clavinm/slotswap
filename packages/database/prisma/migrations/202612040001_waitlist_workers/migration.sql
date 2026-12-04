ALTER TABLE "User" ADD COLUMN "alertChannels" text[] NOT NULL DEFAULT ARRAY['in_app']::text[];
ALTER TABLE "Waitlist" ADD COLUMN channels text[] NOT NULL DEFAULT ARRAY['in_app','email','whatsapp']::text[];
ALTER TABLE "Notification" ADD COLUMN "inApp" boolean NOT NULL DEFAULT true, ADD COLUMN href text;
CREATE TABLE "NotificationDelivery" (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  "notificationId" uuid NOT NULL REFERENCES "Notification"(id) ON DELETE CASCADE,
  channel text NOT NULL CHECK (channel IN ('email','whatsapp')),
  "createdAt" timestamptz(3) NOT NULL DEFAULT now(),
  UNIQUE ("notificationId",channel)
);
ALTER TABLE "OutboxEvent" ADD COLUMN "dispatchAfter" timestamptz(3) NOT NULL DEFAULT now(),
 ADD COLUMN "failedAt" timestamptz(3), ADD COLUMN attempts integer NOT NULL DEFAULT 0,
 ADD COLUMN "scheduleKey" text UNIQUE;
CREATE INDEX "outbox_dispatch_due" ON "OutboxEvent" ("dispatchAfter","createdAt") WHERE "deliveredAt" IS NULL AND "failedAt" IS NULL;
CREATE INDEX "Waitlist_categoryId_endsAt_idx" ON "Waitlist" ("categoryId","endsAt");
CREATE INDEX "Waitlist_userId_endsAt_idx" ON "Waitlist" ("userId","endsAt");
CREATE INDEX "Notification_userId_inApp_readAt_createdAt_idx" ON "Notification" ("userId","inApp","readAt","createdAt");
CREATE TABLE "WorkerStatus" (
 id text PRIMARY KEY, "seenAt" timestamptz(3) NOT NULL, waiting integer NOT NULL,
 active integer NOT NULL, delayed integer NOT NULL, failed integer NOT NULL
);
