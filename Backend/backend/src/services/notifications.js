import prisma from '../db/index.js';
import { logger } from '../lib/logger.js';
import { DateTime } from 'luxon';
import { sendEmail, notificationEmail } from './email/index.js';
import { sendWebPushReminder } from './webPush.js';

const EMAIL_CATEGORY_BY_EVENT = {
  welcome_verification: 'account',
  password_changed: 'account',
  new_device_login: 'account',
  daily_activity_reminder: 'reminders',
  prayer_reminder: 'reminders',
  missed_check_in: 'reminders',
  weekly_report_reminder: 'accountability',
  monthly_report_reminder: 'accountability',
  quarterly_review_reminder: 'accountability',
  annual_reflection_reminder: 'accountability',
  session_upcoming: 'reminders',
  weekly_progress_summary: 'progress',
  streak_milestone: 'progress',
  goal_completed: 'progress',
  partner_comment: 'accountability',
  admin_report_comment: 'accountability',
  admin_report_follow_up: 'accountability',
  programme_published: 'announcements',
  material_published: 'announcements',
  new_announcement: 'announcements',
  membership_approved: 'account',
  partner_request_received: 'accountability',
  partner_request_accepted: 'accountability',
  partner_request_declined: 'accountability',
  session_proposed: 'accountability',
  session_accepted: 'accountability',
  session_rescheduled: 'accountability',
  session_cancelled: 'accountability',
  prayer_request_received: 'accountability',
  payment_successful: 'payments',
  payment_failed: 'payments',
  subscription_ending_soon: 'payments',
};

const EMAIL_CATEGORY_DEFAULTS = {
  account: true,
  payments: true,
  reminders: false,
  progress: false,
  accountability: false,
  announcements: false,
};

const WEB_PUSH_REMINDER_EVENTS = new Set([
  'daily_activity_reminder',
  'missed_check_in',
]);

function escapeHtml(value) {
  return String(value || '').replace(/[&<>\"']/g, (char) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '\"': '&quot;', "'": '&#39;',
  })[char]);
}

/**
 * Create an in-app notification, deduplicated per (userId, eventType, eventKey)
 * via the database unique constraint. Optionally mirrors to email according to
 * the user's notification preferences and the event's default.
 */
export async function notify({
  userId,
  eventType,
  eventKey,
  title,
  body = null,
  data = null,
  forceEmail = false,
}) {
  if (!userId || !eventType || !eventKey) return null;

  const preference = await prisma.notificationPreference.findUnique({ where: { userId } }).catch(() => null);
  const wantsInApp = preference?.inAppEnabled !== false;
  const wantsEmail = forceEmail || (await emailAllowed(userId, eventType));
  const wantsWebPush = preference?.webPushEnabled === true && WEB_PUSH_REMINDER_EVENTS.has(eventType);
  if (!wantsInApp && !wantsEmail && !wantsWebPush) return null;

  let notification = null;
  try {
    notification = await prisma.notification.create({
      data: {
        userId,
        eventType,
        eventKey: String(eventKey),
        title,
        body,
        data: data ?? undefined,
        channel: wantsInApp ? 'IN_APP' : 'EMAIL',
      },
    });
  } catch (err) {
    if (err?.code === 'P2002') return null; // already delivered — deduplicated
    logger.error('notification create failed', err?.message);
    return null;
  }

  if (wantsEmail) {
    await deliverEmail(notification);
  }
  if (wantsWebPush) {
    await sendWebPushReminder(userId, notification).catch((error) => {
      logger.warn('web push service failed', error?.message || 'unknown error');
    });
  }
  return notification;
}

async function emailAllowed(userId, eventType) {
  try {
    const [pref, def, user] = await Promise.all([
      prisma.notificationPreference.findUnique({ where: { userId } }),
      prisma.notificationEventDef.findUnique({ where: { key: eventType } }),
      prisma.user.findUnique({ where: { id: userId }, select: { timezone: true } }),
    ]);
    if (pref && !pref.emailEnabled) return false;
    const category = EMAIL_CATEGORY_BY_EVENT[eventType];
    if (category && pref?.emailCategories?.[category] === false) return false;
    if (category && pref?.emailCategories?.[category] !== true && !EMAIL_CATEGORY_DEFAULTS[category]) return false;
    if (def && !def.defaultEnabled) return false;
    if (
      pref &&
      !['account', 'payments'].includes(category) &&
      inQuietHours(pref, user?.timezone || 'Africa/Lagos')
    ) return false;
    return Boolean(pref ? pref.emailEnabled : true);
  } catch {
    return false;
  }
}

function inQuietHours(pref, timezone) {
  if (!pref.quietHoursStart || !pref.quietHoursEnd) return false;
  const now = DateTime.now().setZone(timezone || 'Africa/Lagos');
  const minute = now.hour * 60 + now.minute;
  const toMinutes = (value) => {
    const [hour, min] = value.split(':').map(Number);
    return hour * 60 + min;
  };
  const start = toMinutes(pref.quietHoursStart);
  const end = toMinutes(pref.quietHoursEnd);
  return start === end ? false : start < end ? minute >= start && minute < end : minute >= start || minute < end;
}

async function deliverEmail(notification) {
  const deliveryAttempts = (notification.deliveryAttempts || 0) + 1;
  const started = await prisma.notification.update({
    where: { id: notification.id },
    data: { deliveryStatus: 'QUEUED', deliveryAttempts, deliveryNextAttemptAt: null },
  }).catch(() => null);
  if (!started) return;
  try {
    const user = await prisma.user.findUnique({ where: { id: notification.userId } });
    if (!user?.email) return;
    const message = notificationEmail(user.email, notification.title, notification.body);
    message.html = `<h2>${escapeHtml(notification.title)}</h2><p>${escapeHtml(notification.body).replace(/\r?\n/g, '<br/>')}</p><hr/><p><em>MyGrowth Diet App</em></p>`;
    const result = await sendEmail(message);
    await prisma.notification.update({
      where: { id: notification.id },
      data: result.ok
        ? { deliveryStatus: 'SENT', emailSentAt: new Date(), deliveryAttempts, deliveryNextAttemptAt: null, deliveryError: null }
        : {
            deliveryStatus: 'FAILED',
            deliveryError: (result.error || 'unknown').slice(0, 500),
            deliveryAttempts,
            deliveryNextAttemptAt: deliveryAttempts < 5 ? new Date(Date.now() + Math.min(60, 2 ** deliveryAttempts) * 60_000) : null,
          },
    });
  } catch (err) {
    logger.error('notification email failed', err?.message);
    await prisma.notification
      .update({
        where: { id: notification.id },
        data: {
          deliveryStatus: 'FAILED',
          deliveryError: String(err?.message || err).slice(0, 500),
          deliveryAttempts,
          deliveryNextAttemptAt: deliveryAttempts < 5 ? new Date(Date.now() + Math.min(60, 2 ** deliveryAttempts) * 60_000) : null,
        },
      })
      .catch(() => {});
  }
}

/** Retry transient email failures with bounded exponential backoff. */
export async function retryFailedNotificationEmails(now = new Date(), limit = 50) {
  const pending = await prisma.notification.findMany({
    where: {
      OR: [
        {
          deliveryStatus: 'FAILED',
          deliveryAttempts: { lt: 5 },
          deliveryNextAttemptAt: { lte: now },
        },
        { deliveryStatus: 'QUEUED', deliveryAttempts: { lt: 5 } },
      ],
    },
    orderBy: { deliveryNextAttemptAt: 'asc' },
    take: limit,
  });
  for (const notification of pending) await deliverEmail(notification);
  return pending.length;
}

/** Notify every active member (used for published programmes/announcements). */
export async function notifyAllMembers({ eventType, eventKey, title, body, data, filter = {} }) {
  const users = await prisma.user.findMany({
    where: { role: 'MEMBER', status: 'ACTIVE', ...filter },
    select: { id: true },
  });
  let created = 0;
  for (const u of users) {
    const n = await notify({ userId: u.id, eventType, eventKey, title, body, data });
    if (n) created += 1;
  }
  return created;
}

export default { notify, notifyAllMembers };
