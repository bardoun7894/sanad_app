'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const {
  AUDIENCE_SEGMENTS,
  matchesAudienceSegment,
  estimateAudienceCounts,
  validateCampaignPayload,
  buildNotificationDoc,
  parseTimestamp,
} = require('./adminNotifications');

const CAMPAIGNS_COLLECTION = 'notification_campaigns';
const BATCH_LIMIT = 400;

async function requireAdmin(db, context) {
  if (!context.auth || !context.auth.uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required');
  }
  let isAdmin = context.auth.token && context.auth.token.admin === true;
  if (!isAdmin) {
    const callerDoc = await db.collection('users').doc(context.auth.uid).get();
    isAdmin = callerDoc.exists && callerDoc.data().role === 'admin';
  }
  if (!isAdmin) {
    throw new functions.https.HttpsError('permission-denied', 'Admin access required');
  }
  return {
    uid: context.auth.uid,
    name: String(
      (context.auth.token && (context.auth.token.name || context.auth.token.email)) ||
        context.auth.uid
    ).trim(),
  };
}

/**
 * Loads all users + active FCM token UIDs from Firestore for accurate segment
 * estimation and campaign fanout.
 */
async function loadAudienceDataset(db) {
  const [usersSnap, tokensSnap] = await Promise.all([
    db.collection('users').get(),
    db.collection('user_fcm_tokens').get(),
  ]);

  const pushTokenUserIds = new Set();
  for (const doc of tokensSnap.docs) {
    const data = doc.data() || {};
    const hasValidArrayToken =
      Array.isArray(data.tokens) &&
      data.tokens.some((t) =>
        typeof t === 'string'
          ? t.trim().length > 0
          : Boolean(t && typeof t.token === 'string' && t.token.trim().length > 0)
      );
    const hasToken =
      (typeof data.token === 'string' && data.token.trim().length > 0) ||
      hasValidArrayToken ||
      (typeof data.fcm_token === 'string' && data.fcm_token.trim().length > 0);
    if (hasToken) {
      pushTokenUserIds.add(doc.id);
    }
  }

  const users = usersSnap.docs.map((doc) => ({
    uid: doc.id,
    ...doc.data(),
  }));

  return { users, pushTokenUserIds };
}

/**
 * Writes batched `notifications/` documents for a campaign and updates the
 * campaign's delivery result fields (`sent_count`, `failed_count`, `status`).
 */
async function dispatchCampaignDoc(db, campaignRef, campaignData, now = new Date()) {
  const { users, pushTokenUserIds } = await loadAudienceDataset(db);
  const matchedUsers = users.filter((u) =>
    matchesAudienceSegment(u, campaignData.segment || 'all', now, pushTokenUserIds)
  );

  let sentCount = 0;
  let failedCount = 0;
  const errors = [];

  for (let i = 0; i < matchedUsers.length; i += BATCH_LIMIT) {
    const slice = matchedUsers.slice(i, i + BATCH_LIMIT);
    const batch = db.batch();

    for (const user of slice) {
      const notifRef = db.collection('notifications').doc();
      batch.set(
        notifRef,
        buildNotificationDoc({
          userId: user.uid,
          title: campaignData.title,
          body: campaignData.body,
          campaignId: campaignRef.id,
          actionRoute: campaignData.action_route || null,
          linkUrl: campaignData.link_url || null,
          linkLabel: campaignData.link_label || null,
          isTest: false,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        })
      );
    }

    try {
      await batch.commit();
      sentCount += slice.length;
    } catch (err) {
      failedCount += slice.length;
      errors.push(String(err && err.message ? err.message : err));
    }
  }

  const finalStatus =
    matchedUsers.length === 0
      ? 'sent'
      : sentCount === 0 && failedCount > 0
        ? 'failed'
        : 'sent';

  await campaignRef.set(
    {
      status: finalStatus,
      target_count: matchedUsers.length,
      sent_count: sentCount,
      failed_count: failedCount,
      errors: errors.slice(0, 10),
      sent_at: admin.firestore.FieldValue.serverTimestamp(),
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return {
    campaignId: campaignRef.id,
    status: finalStatus,
    targetCount: matchedUsers.length,
    sentCount,
    failedCount,
    errors: errors.slice(0, 10),
  };
}

function serializeCampaign(doc) {
  const d = doc.data() || {};
  const toIso = (val) => {
    const parsed = parseTimestamp(val);
    return parsed ? parsed.toISOString() : null;
  };
  return {
    id: doc.id,
    title: d.title || '',
    body: d.body || '',
    segment: d.segment || 'all',
    scheduleMode: d.schedule_mode || 'now',
    status: d.status || 'sent',
    actionRoute: d.action_route || null,
    linkUrl: d.link_url || null,
    linkLabel: d.link_label || null,
    destinationLabel: d.destination_label || '',
    targetCount: Number(d.target_count || 0),
    sentCount: Number(d.sent_count || 0),
    failedCount: Number(d.failed_count || 0),
    fcmSentCount: Number(d.fcm_sent_count || 0),
    fcmFailedCount: Number(d.fcm_failed_count || 0),
    fcmNoTokenCount: Number(d.fcm_no_token_count || 0),
    openedCount: Number(d.opened_count || 0),
    pushReachableCount: Number(d.push_reachable_count || 0),
    scheduledAt: toIso(d.scheduled_at),
    sentAt: toIso(d.sent_at),
    createdAt: toIso(d.created_at),
    createdBy: d.created_by || '',
    createdByName: d.created_by_name || '',
    errors: Array.isArray(d.errors) ? d.errors : [],
  };
}

function createAdminNotificationsHandlers(db) {
  const adminEstimateNotificationAudience = functions.https.onCall(
    async (data, context) => {
      await requireAdmin(db, context);
      const { users, pushTokenUserIds } = await loadAudienceDataset(db);
      const now = new Date();
      const estimate = estimateAudienceCounts(users, now, pushTokenUserIds);
      const requestedSegment =
        data && typeof data.segment === 'string' && AUDIENCE_SEGMENTS.includes(data.segment)
          ? data.segment
          : 'all';

      return {
        segment: requestedSegment,
        expectedCount: estimate.segmentCounts[requestedSegment] || 0,
        pushReachableCount: estimate.pushReachableCounts[requestedSegment] || 0,
        totalUsers: estimate.totalUsers,
        notificationsOffCount: estimate.notificationsOffCount || 0,
        excludedDemoOrGuestCount: estimate.excludedDemoOrGuestCount || 0,
        fcmServerConfigured: true,
        segmentCounts: estimate.segmentCounts,
        pushReachableCounts: estimate.pushReachableCounts,
      };
    }
  );

  const adminSendTestNotification = functions.https.onCall(async (data, context) => {
    const actor = await requireAdmin(db, context);

    let validated;
    try {
      validated = validateCampaignPayload(
        {
          ...(data || {}),
          segment: 'all',
          scheduleMode: 'now',
        },
        new Date()
      );
    } catch (err) {
      throw new functions.https.HttpsError('invalid-argument', err.message);
    }

    const targetUid =
      data && typeof data.targetUserId === 'string' && data.targetUserId.trim()
        ? data.targetUserId.trim()
        : actor.uid;

    const [targetUserSnap, targetTokenSnap] = await Promise.all([
      db.collection('users').doc(targetUid).get(),
      db.collection('user_fcm_tokens').doc(targetUid).get(),
    ]);
    const targetUser = targetUserSnap.exists
      ? { uid: targetUid, ...targetUserSnap.data() }
      : null;
    const tokenData = targetTokenSnap.exists ? targetTokenSnap.data() || {} : {};
    const hasArrayToken =
      Array.isArray(tokenData.tokens) &&
      tokenData.tokens.some((t) =>
        typeof t === 'string'
          ? t.trim().length > 0
          : Boolean(t && typeof t.token === 'string' && t.token.trim().length > 0)
      );
    const hasFcmToken = Boolean(
      (typeof tokenData.token === 'string' && tokenData.token.trim().length > 0) ||
        hasArrayToken ||
        (typeof tokenData.fcm_token === 'string' && tokenData.fcm_token.trim().length > 0) ||
        (targetUser &&
          typeof targetUser.fcm_token === 'string' &&
          targetUser.fcm_token.trim().length > 0)
    );
    const pushEligible = Boolean(
      hasFcmToken &&
        targetUser &&
        targetUser.notifications_enabled !== false &&
        targetUser.push_enabled !== false
    );

    const notifRef = db.collection('notifications').doc();
    await notifRef.set(
      buildNotificationDoc({
        userId: targetUid,
        title: validated.title,
        body: validated.body,
        actionRoute: validated.actionRoute,
        linkUrl: validated.linkUrl,
        linkLabel: validated.linkLabel,
        isTest: true,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      })
    );

    return {
      ok: true,
      notificationId: notifRef.id,
      targetUserId: targetUid,
      actionRoute: validated.actionRoute,
      linkUrl: validated.linkUrl,
      hasFcmToken,
      pushEligible,
      fcmServerConfigured: true,
    };
  });

  const adminCreateNotificationCampaign = functions.https.onCall(
    async (data, context) => {
      const actor = await requireAdmin(db, context);
      const now = new Date();

      let validated;
      try {
        validated = validateCampaignPayload(data, now);
      } catch (err) {
        throw new functions.https.HttpsError('invalid-argument', err.message);
      }

      const { users, pushTokenUserIds } = await loadAudienceDataset(db);
      const estimate = estimateAudienceCounts(users, now, pushTokenUserIds);
      const expectedCount = estimate.segmentCounts[validated.segment] || 0;
      const pushReachableCount = estimate.pushReachableCounts[validated.segment] || 0;

      const campaignRef = db.collection(CAMPAIGNS_COLLECTION).doc();
      const baseDoc = {
        title: validated.title,
        body: validated.body,
        segment: validated.segment,
        schedule_mode: validated.scheduleMode,
        status: validated.scheduleMode === 'scheduled' ? 'scheduled' : 'sending',
        action_route: validated.actionRoute,
        link_url: validated.linkUrl,
        link_label: validated.linkLabel,
        destination_label: validated.destinationLabel,
        target_count: expectedCount,
        push_reachable_count: pushReachableCount,
        sent_count: 0,
        failed_count: 0,
        fcm_sent_count: 0,
        fcm_failed_count: 0,
        fcm_no_token_count: 0,
        opened_count: 0,
        errors: [],
        scheduled_at: validated.scheduledAt
          ? admin.firestore.Timestamp.fromDate(validated.scheduledAt)
          : null,
        sent_at: null,
        created_by: actor.uid,
        created_by_name: actor.name,
        created_at: admin.firestore.FieldValue.serverTimestamp(),
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      };

      await campaignRef.set(baseDoc);

      if (validated.scheduleMode === 'scheduled') {
        return {
          campaignId: campaignRef.id,
          status: 'scheduled',
          targetCount: expectedCount,
          pushReachableCount,
          sentCount: 0,
          failedCount: 0,
          scheduledAt: validated.scheduledAt.toISOString(),
        };
      }

      const result = await dispatchCampaignDoc(db, campaignRef, baseDoc, now);
      return {
        ...result,
        pushReachableCount,
      };
    }
  );

  const adminCancelNotificationCampaign = functions.https.onCall(
    async (data, context) => {
      const actor = await requireAdmin(db, context);
      const campaignId = String((data && data.campaignId) || '').trim();
      if (!campaignId) {
        throw new functions.https.HttpsError(
          'invalid-argument',
          'campaignId is required'
        );
      }

      const ref = db.collection(CAMPAIGNS_COLLECTION).doc(campaignId);
      const snap = await ref.get();
      if (!snap.exists) {
        throw new functions.https.HttpsError('not-found', 'Campaign not found');
      }
      const currentStatus = (snap.data() || {}).status;
      if (currentStatus !== 'scheduled') {
        throw new functions.https.HttpsError(
          'failed-precondition',
          `Cannot cancel campaign with status "${currentStatus}"`
        );
      }

      await ref.update({
        status: 'cancelled',
        cancelled_by: actor.uid,
        cancelled_at: admin.firestore.FieldValue.serverTimestamp(),
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { ok: true, campaignId, status: 'cancelled' };
    }
  );

  const adminListNotificationCampaigns = functions.https.onCall(
    async (data, context) => {
      await requireAdmin(db, context);
      const limit = Math.min(Math.max(Number((data && data.limit) || 40), 1), 100);
      const snap = await db
        .collection(CAMPAIGNS_COLLECTION)
        .orderBy('created_at', 'desc')
        .limit(limit)
        .get();

      return {
        campaigns: snap.docs.map(serializeCampaign),
      };
    }
  );

  const dispatchScheduledNotificationCampaigns = functions.pubsub
    .schedule('every 5 minutes')
    .timeZone('UTC')
    .onRun(async () => {
      const now = new Date();
      const snap = await db
        .collection(CAMPAIGNS_COLLECTION)
        .where('status', '==', 'scheduled')
        .get();

      let dispatched = 0;
      for (const doc of snap.docs) {
        const data = doc.data() || {};
        const scheduledAt = parseTimestamp(data.scheduled_at);
        if (!scheduledAt || scheduledAt.getTime() > now.getTime()) {
          continue;
        }

        // Atomic claim so overlapping scheduler runs never double-dispatch
        const claimed = await db.runTransaction(async (tx) => {
          const fresh = await tx.get(doc.ref);
          if (!fresh.exists || (fresh.data() || {}).status !== 'scheduled') {
            return false;
          }
          tx.update(doc.ref, {
            status: 'sending',
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          });
          return true;
        });

        if (!claimed) continue;
        await dispatchCampaignDoc(db, doc.ref, data, now);
        dispatched += 1;
      }

      return { dispatched };
    });

  return {
    adminEstimateNotificationAudience,
    adminSendTestNotification,
    adminCreateNotificationCampaign,
    adminCancelNotificationCampaign,
    adminListNotificationCampaigns,
    dispatchScheduledNotificationCampaigns,
  };
}

module.exports = {
  createAdminNotificationsHandlers,
  dispatchCampaignDoc,
};
