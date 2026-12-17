'use strict';

/**
 * Hardened campaign delivery & open telemetry for `onNotificationCreated`
 * and `onNotificationRead` triggers.
 *
 * Security invariants:
 * - Only server/admin-issued campaign notifications (`campaign_source === 'admin_campaign'`,
 *   `type === 'system'`, `push_fcm === true`, `data.is_announcement === true`,
 *   `data.is_test !== true`) are eligible to mutate `notification_campaigns` counters.
 * - `campaignId` MUST match `^[A-Za-z0-9_-]{1,128}$` (no `/`, no path traversal).
 * - Never creates ghost docs in `notification_campaigns`: updates run inside a
 *   Firestore transaction only after confirming the campaign doc already exists.
 * - Both delivery (`delivery_counted_at`) and open (`opened_counted_at`) counters
 *   are idempotent and guarded atomically inside a Firestore transaction.
 */

const CAMPAIGNS_COLLECTION = 'notification_campaigns';
const CAMPAIGN_SOURCE_ADMIN = 'admin_campaign';
const CAMPAIGN_ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

function isValidCampaignId(value) {
  return typeof value === 'string' && CAMPAIGN_ID_PATTERN.test(value);
}

/**
 * Extracts and validates the campaign ID ONLY from a server/admin-created
 * campaign notification document. Returns null for user-created, test,
 * malformed, or invalid-ID notifications.
 */
function extractTrustedCampaignId(notifData) {
  if (!notifData || typeof notifData !== 'object') return null;
  if (notifData.campaign_source !== CAMPAIGN_SOURCE_ADMIN) return null;
  if (notifData.type !== 'system') return null;
  if (notifData.push_fcm !== true) return null;

  const extra = notifData.data;
  if (!extra || typeof extra !== 'object') return null;
  if (extra.is_announcement !== true) return null;
  if (extra.is_test === true) return null;

  const campaignId = extra.campaign_id;
  if (!isValidCampaignId(campaignId)) return null;
  return campaignId;
}

function resolveDeliveryMetricField(pushStatus) {
  if (pushStatus === 'sent') return 'fcm_sent_count';
  if (pushStatus === 'failed') return 'fcm_failed_count';
  if (pushStatus === 'no_token' || pushStatus === 'opted_out') {
    return 'fcm_no_token_count';
  }
  return null;
}

/**
 * Atomically records a single FCM delivery outcome on an existing
 * `notification_campaigns/{campaignId}` document.
 */
async function recordCampaignDeliveryMetric({
  db,
  notifRef,
  notifData,
  pushStatus,
  serverTimestamp,
  increment,
}) {
  const campaignId = extractTrustedCampaignId(notifData);
  if (!campaignId) {
    return { updated: false, reason: 'untrusted_or_invalid_campaign' };
  }

  const metricField = resolveDeliveryMetricField(pushStatus);
  if (!metricField) {
    return { updated: false, reason: 'ignored_status' };
  }

  const campaignRef = db.collection(CAMPAIGNS_COLLECTION).doc(campaignId);

  return db.runTransaction(async (tx) => {
    const [campaignSnap, notifSnap] = await Promise.all([
      tx.get(campaignRef),
      tx.get(notifRef),
    ]);

    if (!campaignSnap.exists) {
      return { updated: false, reason: 'campaign_not_found' };
    }

    if (notifSnap.exists && (notifSnap.data() || {}).delivery_counted_at) {
      return { updated: false, reason: 'already_counted' };
    }

    tx.update(campaignRef, {
      [metricField]: increment(1),
      updated_at: serverTimestamp(),
    });

    if (notifSnap.exists) {
      tx.update(notifRef, {
        delivery_counted_at: serverTimestamp(),
      });
    }

    return { updated: true, campaignId, metricField };
  });
}

/**
 * Atomically records a one-time `opened_count` increment on an existing
 * `notification_campaigns/{campaignId}` document when `is_read` transitions
 * from non-true to `true`. Guarded by `opened_counted_at` inside a transaction
 * so toggling `is_read` repeatedly can never inflate `opened_count`.
 */
async function recordCampaignOpenMetric({
  db,
  notifRef,
  beforeData,
  afterData,
  serverTimestamp,
  increment,
}) {
  const before = beforeData || {};
  const after = afterData || {};

  if (before.is_read === true || after.is_read !== true) {
    return { updated: false, reason: 'not_read_transition' };
  }

  if (before.opened_counted_at || after.opened_counted_at) {
    return { updated: false, reason: 'already_counted' };
  }

  const campaignId = extractTrustedCampaignId(after);
  if (!campaignId) {
    return { updated: false, reason: 'untrusted_or_invalid_campaign' };
  }

  const campaignRef = db.collection(CAMPAIGNS_COLLECTION).doc(campaignId);

  return db.runTransaction(async (tx) => {
    const [notifSnap, campaignSnap] = await Promise.all([
      tx.get(notifRef),
      tx.get(campaignRef),
    ]);

    if (!notifSnap.exists) {
      return { updated: false, reason: 'notification_not_found' };
    }

    const freshData = notifSnap.data() || {};
    if (freshData.is_read !== true) {
      return { updated: false, reason: 'not_read' };
    }

    if (freshData.opened_counted_at) {
      return { updated: false, reason: 'already_counted' };
    }

    const freshCampaignId = extractTrustedCampaignId(freshData);
    if (freshCampaignId !== campaignId) {
      return { updated: false, reason: 'untrusted_or_invalid_campaign' };
    }

    if (!campaignSnap.exists) {
      return { updated: false, reason: 'campaign_not_found' };
    }

    tx.update(notifRef, {
      opened_counted_at: serverTimestamp(),
    });

    tx.update(campaignRef, {
      opened_count: increment(1),
      updated_at: serverTimestamp(),
    });

    return { updated: true, campaignId };
  });
}

module.exports = {
  CAMPAIGNS_COLLECTION,
  CAMPAIGN_SOURCE_ADMIN,
  CAMPAIGN_ID_PATTERN,
  isValidCampaignId,
  extractTrustedCampaignId,
  resolveDeliveryMetricField,
  recordCampaignDeliveryMetric,
  recordCampaignOpenMetric,
};
