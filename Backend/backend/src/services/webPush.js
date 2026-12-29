import { sendNotification, setVapidDetails } from 'web-push';
import prisma from '../db/index.js';
import config from '../config/index.js';
import { logger } from '../lib/logger.js';

let vapidConfigured = false;

export function webPushAvailable() {
  return Boolean(config.webPush.publicKey && config.webPush.privateKey);
}

function configureVapid() {
  if (!webPushAvailable()) return false;
  if (!vapidConfigured) {
    setVapidDetails(
      config.webPush.subject,
      config.webPush.publicKey,
      config.webPush.privateKey,
    );
    vapidConfigured = true;
  }
  return true;
}

/** Send app reminders to every opted-in browser and prune expired endpoints. */
export async function sendWebPushReminder(userId, notification) {
  if (!configureVapid()) return 0;
  const subscriptions = await prisma.webPushSubscription.findMany({ where: { userId } });
  if (!subscriptions.length) return 0;

  const dailyReminder = notification.eventType === 'daily_activity_reminder';
  const reminder = {
    title: dailyReminder ? 'Time for Bible reading and prayer' : notification.title,
    body: dailyReminder
      ? 'Take a few quiet minutes for today\'s reading and prayer.'
      : notification.body || '',
    data: notification.data || {},
    tag: `${notification.eventType}:${notification.eventKey}`,
  };
  let delivered = 0;
  await Promise.all(subscriptions.map(async (subscription) => {
    try {
      await sendNotification(
        {
          endpoint: subscription.endpoint,
          expirationTime: subscription.expirationTime?.getTime() ?? null,
          keys: { p256dh: subscription.p256dh, auth: subscription.auth },
        },
        JSON.stringify(reminder),
        { TTL: 3600, urgency: 'normal' },
      );
      delivered += 1;
    } catch (error) {
      if (error?.statusCode === 404 || error?.statusCode === 410) {
        await prisma.webPushSubscription.delete({ where: { id: subscription.id } }).catch(() => {});
        return;
      }
      logger.warn('web push delivery failed', `user=${userId} status=${error?.statusCode || 'network'}`);
    }
  }));
  return delivered;
}
