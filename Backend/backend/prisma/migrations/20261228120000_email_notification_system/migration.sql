ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'password_changed';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'new_device_login';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'prayer_reminder';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'missed_check_in';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'weekly_progress_summary';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'streak_milestone';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'goal_completed';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'partner_comment';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'payment_successful';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'payment_failed';
ALTER TYPE "NotificationEventType" ADD VALUE IF NOT EXISTS 'subscription_ending_soon';

ALTER TABLE "NotificationPreference"
ADD COLUMN "emailCategories" JSONB NOT NULL DEFAULT '{}'::jsonb;

-- Accounts created while verification was intentionally bypassed are treated
-- as established accounts so this change does not lock existing members out.
UPDATE "User" SET "emailVerifiedAt" = CURRENT_TIMESTAMP WHERE "emailVerifiedAt" IS NULL;

ALTER TABLE "Notification"
ADD COLUMN "deliveryAttempts" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN "deliveryNextAttemptAt" TIMESTAMP(3);
CREATE INDEX "Notification_deliveryStatus_deliveryNextAttemptAt_idx"
ON "Notification"("deliveryStatus", "deliveryNextAttemptAt");

CREATE TABLE "LoginDevice" (
  "id" UUID NOT NULL,
  "userId" UUID NOT NULL,
  "fingerprint" TEXT NOT NULL,
  "label" TEXT NOT NULL,
  "firstSeenAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "lastSeenAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "LoginDevice_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "LoginDevice_userId_fingerprint_key" ON "LoginDevice"("userId", "fingerprint");
CREATE INDEX "LoginDevice_userId_lastSeenAt_idx" ON "LoginDevice"("userId", "lastSeenAt");
ALTER TABLE "LoginDevice" ADD CONSTRAINT "LoginDevice_userId_fkey"
FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

INSERT INTO "NotificationEventDef" ("id", "key", "label", "description", "updatedAt") VALUES
  (gen_random_uuid(), 'password_changed', 'Password changed', 'Security email after a password reset or change.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'new_device_login', 'New device sign-in', 'Security alert when an account is used on a new device.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'prayer_reminder', 'Prayer reminder', 'Daily reminder to set aside time for prayer.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'missed_check_in', 'Missed check-in', 'Evening reminder when no daily activity was checked in.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'weekly_progress_summary', 'Weekly progress summary', 'Weekly summary of completed activities.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'streak_milestone', 'Growth streak milestone', 'Sent when a member reaches a daily activity streak milestone.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'goal_completed', 'Goal completed', 'Sent when a member completes a personal goal.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'partner_comment', 'Partner or leader comment', 'Sent when a leader or member replies to a question.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'payment_successful', 'Payment successful', 'Receipt and confirmation for a successful payment.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'payment_failed', 'Payment failed', 'Notice when a payment could not be completed.', CURRENT_TIMESTAMP),
  (gen_random_uuid(), 'subscription_ending_soon', 'Subscription ending soon', 'Reminder seven days before member access expires.', CURRENT_TIMESTAMP)
ON CONFLICT ("key") DO NOTHING;
