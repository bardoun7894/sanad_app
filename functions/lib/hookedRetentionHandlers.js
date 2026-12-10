'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const { formatLocalDateKeys } = require('./monthlyGamification');
const {
  shouldSendMorningChallenge,
  buildMorningChallengeCopy,
  evaluateComebackStage,
  buildComebackCopy,
} = require('./hookedRetention');

/**
 * Scheduled Cloud Functions for ethical Hooked retention loops:
 * - Hourly Morning Challenge Anchor respecting user `reminder_time`, quiet hours,
 *   and opt-outs (`notifications_enabled`, `daily_reminders`).
 * - Daily Shame-Free Comeback Ladder (D0-D6 silent -> D7 gentle -> D14 article -> D30+ stop).
 */
function createHookedRetentionHandlers(db) {
  const sendMorningChallengeReminders = functions.pubsub
    .schedule('0 * * * *')
    .timeZone('UTC')
    .onRun(async () => {
      const now = new Date();
      const usersSnap = await db
        .collection('users')
        .where('role', '==', 'user')
        .limit(400)
        .get();

      const copy = buildMorningChallengeCopy();
      let sent = 0;

      for (const userDoc of usersSnap.docs) {
        const uid = userDoc.id;
        const userData = userDoc.data() || {};
        const tzOffset = Number(userData.tz_offset_minutes || 120);
        const { dateKey, localHour } = formatLocalDateKeys(now, tzOffset);

        const todayLogSnap = await userDoc.ref
          .collection('monthly_challenge_logs')
          .doc(dateKey)
          .get();

        if (
          !shouldSendMorningChallenge({
            userData,
            localHour,
            todayKey: dateKey,
            hasTodayLog: todayLogSnap.exists,
          })
        ) {
          continue;
        }

        const batch = db.batch();
        batch.set(
          userDoc.ref,
          { last_morning_challenge_date: dateKey },
          { merge: true }
        );
        const notifRef = db.collection('notifications').doc();
        batch.set(notifRef, {
          user_id: uid,
          title: copy.title,
          title_en: copy.title_en,
          body: copy.body,
          body_en: copy.body_en,
          type: copy.type,
          is_read: false,
          push_fcm: true,
          action_route: copy.action_route,
          route: copy.route,
          data: {
            type: copy.type,
            action_route: copy.action_route,
            route: copy.route,
            date_key: dateKey,
          },
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        });
        await batch.commit();
        sent++;
      }

      console.log(`sendMorningChallengeReminders: sent ${sent} morning anchors`);
      return null;
    });

  const sendGentleComebackNudges = functions.pubsub
    .schedule('0 16 * * *')
    .timeZone('UTC')
    .onRun(async () => {
      const nowMs = Date.now();
      const sevenDaysAgo = admin.firestore.Timestamp.fromMillis(
        nowMs - 7 * 24 * 60 * 60 * 1000
      );
      const thirtyDaysAgo = admin.firestore.Timestamp.fromMillis(
        nowMs - 30 * 24 * 60 * 60 * 1000
      );

      const candidatesSnap = await db
        .collection('users')
        .where('last_active_at', '<=', sevenDaysAgo)
        .where('last_active_at', '>', thirtyDaysAgo)
        .limit(300)
        .get();

      let sent = 0;

      for (const userDoc of candidatesSnap.docs) {
        const uid = userDoc.id;
        const userData = userDoc.data() || {};
        if ((userData.role || 'user') !== 'user') continue;

        const lastActive = userData.last_active_at;
        if (!lastActive || typeof lastActive.toMillis !== 'function') continue;

        const daysInactive = Math.floor(
          (nowMs - lastActive.toMillis()) / (24 * 60 * 60 * 1000)
        );
        const lastMarker = userData.comeback_nudge_state || {};
        const sameLapse = lastMarker.last_active_ms === lastActive.toMillis();
        const lastStageSent = sameLapse ? lastMarker.stage : null;

        const nextStage = evaluateComebackStage({
          daysInactive,
          lastStageSent,
          userData,
        });
        if (!nextStage) continue;

        const copy = buildComebackCopy(nextStage);
        const batch = db.batch();
        batch.set(
          userDoc.ref,
          {
            comeback_nudge_state: {
              stage: nextStage,
              last_active_ms: lastActive.toMillis(),
              sent_at: admin.firestore.FieldValue.serverTimestamp(),
            },
          },
          { merge: true }
        );
        const notifRef = db.collection('notifications').doc();
        batch.set(notifRef, {
          user_id: uid,
          title: copy.title,
          title_en: copy.title_en,
          body: copy.body,
          body_en: copy.body_en,
          type: copy.type,
          is_read: false,
          push_fcm: true,
          action_route: copy.action_route,
          route: copy.route,
          data: {
            type: copy.type,
            action_route: copy.action_route,
            route: copy.route,
            comeback_stage: nextStage,
          },
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        });
        await batch.commit();
        sent++;
      }

      console.log(`sendGentleComebackNudges: sent ${sent} gentle comeback nudges`);
      return null;
    });

  return {
    sendMorningChallengeReminders,
    sendGentleComebackNudges,
  };
}

module.exports = { createHookedRetentionHandlers };
