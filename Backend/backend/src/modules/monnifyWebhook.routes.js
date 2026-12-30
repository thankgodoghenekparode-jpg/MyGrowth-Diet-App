import { Router } from 'express';

import { asyncHandler } from '../lib/errors.js';
import { processGivingWebhook } from './giving/giving.routes.js';
import { processSubscriptionWebhook } from './subscription/subscription.routes.js';

const router = Router();

/**
 * Monnify provides one transaction-completion webhook URL per integration.
 * Forward the signed event to both processors; the unique payment reference
 * ensures only its matching subscription or giving transaction is handled.
 */
router.post('/', asyncHandler(async (req, res) => {
  await processSubscriptionWebhook(req);
  await processGivingWebhook(req);
  res.sendStatus(200);
}));

export default router;
