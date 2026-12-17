'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const {
  getDaysInMonth,
  computeBadgeTier,
  evaluateCompletionWindow,
  resolveLockMs,
  computeNextStreak,
  isWithinQuietHours,
  formatLocalDateKeys,
  getPreviousYearMonth,
  getBadgeMetadata,
} = require('./monthlyGamification');
const { shouldDeliverPush } = require('./hookedRetention');
const {
  detectNewlyCrossedCoinMilestones,
  coinMilestoneAlertDocId,
  buildCoinMilestoneAlertDoc,
} = require('./coinMilestoneAlerts');

function requireAuthUid(context) {
  if (!context.auth || !context.auth.uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required');
  }
  return context.auth.uid;
}

/**
 * Creates Cloud Functions handlers for Spec 008 (Monthly Challenges & Badges).
 */
function createMonthlyGamificationHandlers(db) {
  const startDailyChallenge = functions.https.onCall(async (data, context) => {
    const uid = requireAuthUid(context);
    const challengeId = String((data && data.challengeId) || '').trim();
    const tzOffsetMinutes = Number((data && data.tzOffsetMinutes) || 0);
    if (!challengeId) {
      throw new functions.https.HttpsError('invalid-argument', 'challengeId is required');
    }

    const now = new Date();
    const { dateKey, yearMonth } = formatLocalDateKeys(now, tzOffsetMinutes);
    const logRef = db
      .collection('users')
      .doc(uid)
      .collection('monthly_challenge_logs')
      .doc(dateKey);
    // Lock length follows the admin dashboard's duration_minutes.
    const chSnap = await db.collection('daily_challenges').doc(challengeId).get();
    const lockMinutes = chSnap.exists ? chSnap.data().duration_minutes ?? 5 : null;
    const lockMs = resolveLockMs(lockMinutes);

    const result = await db.runTransaction(async (tx) => {
      const existing = await tx.get(logRef);
      if (existing.exists) {
        const d = existing.data();
        const startedAtMs = d.started_at ? d.started_at.toMillis() : now.getTime();
        const unlockAtMs = startedAtMs + lockMs;
        return {
          status: d.status || 'started',
          dateKey,
          yearMonth: d.year_month || yearMonth,
          challengeId: d.challenge_id || challengeId,
          startedAtMs,
          unlockAtMs,
          alreadyStarted: true,
        };
      }

      const startedAtMs = now.getTime();
      const unlockAtMs = startedAtMs + lockMs;
      const startedTs = admin.firestore.Timestamp.fromMillis(startedAtMs);
      const unlockTs = admin.firestore.Timestamp.fromMillis(unlockAtMs);

      tx.set(logRef, {
        uid,
        date_key: dateKey,
        year_month: yearMonth,
        challenge_id: challengeId,
        status: 'started',
        started_at: startedTs,
        unlock_at: unlockTs,
        lock_minutes: Math.round(lockMs / 60000),
        tz_offset_minutes: tzOffsetMinutes,
        ready_notified: false,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      });

      return {
        status: 'started',
        dateKey,
        yearMonth,
        challengeId,
        startedAtMs,
        unlockAtMs,
        alreadyStarted: false,
      };
    });

    return result;
  });

  const completeDailyChallenge = functions.https.onCall(async (data, context) => {
    const uid = requireAuthUid(context);
    const tzOffsetMinutes = Number((data && data.tzOffsetMinutes) || 0);
    const requestedDateKey = data && data.dateKey ? String(data.dateKey).trim() : null;
    const selfConfirmed = Boolean(data && data.selfConfirmed);
    const journalVisited = Boolean(data && data.journalVisited);
    const now = new Date();
    const localKeys = formatLocalDateKeys(now, tzOffsetMinutes);
    const dateKey = requestedDateKey || localKeys.dateKey;

    const userRef = db.collection('users').doc(uid);
    const logRef = userRef.collection('monthly_challenge_logs').doc(dateKey);
    const summaryRef = userRef.collection('gamification').doc('summary');
    const walletTxRef = userRef.collection('wallet_transactions').doc(dateKey);

    return db.runTransaction(async (tx) => {
      const logSnap = await tx.get(logRef);
      if (!logSnap.exists) {
        throw new functions.https.HttpsError(
          'failed-precondition',
          'Challenge must be started before completing'
        );
      }

      const log = logSnap.data();
      if (log.status === 'completed') {
        const sumSnap = await tx.get(summaryRef);
        const sum = sumSnap.exists ? sumSnap.data() : {};
        return {
          status: 'completed',
          alreadyCompleted: true,
          dateKey,
          yearMonth: log.year_month || localKeys.yearMonth,
          currentStreak: sum.current_streak || 1,
          completedDaysThisMonth: sum.current_month_completed || 1,
          totalDaysThisMonth: getDaysInMonth(log.year_month || localKeys.yearMonth),
          coinsAwarded: 0,
          goldCoinsBalance: sum.gold_coins || 0,
          currentMonthCoins: sum.current_month_coins || 0,
        };
      }

      const startedAtMs = log.started_at ? log.started_at.toMillis() : 0;
      const chId = String(log.challenge_id || '');
      const chSnap = chId ? await tx.get(db.collection('daily_challenges').doc(chId)) : null;
      const lockMs = resolveLockMs(
        chSnap && chSnap.exists ? chSnap.data().duration_minutes ?? 5 : log.lock_minutes
      );
      const check = evaluateCompletionWindow({ startedAtMs, nowMs: now.getTime(), lockMs });
      if (!check.ok) {
        if (check.reason === 'locked_10h') {
          throw new functions.https.HttpsError(
            'failed-precondition',
            'Challenge completion is still locked',
            {
              reason: 'locked_10h',
              remainingMs: check.remainingMs,
              unlockAtMs: check.unlockAtMs,
            }
          );
        }
        throw new functions.https.HttpsError(
          'deadline-exceeded',
          'Challenge completion window (24h) has expired',
          { reason: check.reason }
        );
      }

      const yearMonth = log.year_month || dateKey.slice(0, 7);
      const totalDaysThisMonth = getDaysInMonth(yearMonth);
      const summarySnap = await tx.get(summaryRef);
      const summary = summarySnap.exists ? summarySnap.data() : {};

      const streak = computeNextStreak({
        lastCompletedDate: summary.last_completed_date || null,
        todayDate: dateKey,
        currentStreak: summary.current_streak || 0,
        longestStreak: summary.longest_streak || 0,
      });

      const prevMonth = summary.current_month || null;
      const completedDaysThisMonth =
        prevMonth === yearMonth ? (summary.current_month_completed || 0) + 1 : 1;
      const coinsAwarded = 1;
      const prevGoldCoins = Number(summary.gold_coins) || 0;
      const nextGoldCoins = prevGoldCoins + coinsAwarded;
      const nextMonthCoins =
        prevMonth === yearMonth
          ? (Number(summary.current_month_coins) || 0) + coinsAwarded
          : coinsAwarded;

      const existingNotified = Array.isArray(summary.notified_coin_thresholds)
        ? summary.notified_coin_thresholds
        : [];
      const crossedMilestones = detectNewlyCrossedCoinMilestones({
        previousCoins: prevGoldCoins,
        nextCoins: nextGoldCoins,
        notifiedThresholds: existingNotified,
      });
      let userNameForAlert = uid;
      if (crossedMilestones.length > 0) {
        const userSnap = await tx.get(userRef);
        const uData = userSnap.exists ? userSnap.data() : {};
        userNameForAlert =
          uData.display_name || uData.name || uData.full_name || uData.email || uid;
      }
      const nextNotifiedThresholds = Array.from(
        new Set([...existingNotified, ...crossedMilestones.map((m) => m.threshold)])
      );

      const completedTs = admin.firestore.Timestamp.fromMillis(now.getTime());
      tx.update(logRef, {
        status: 'completed',
        completed_at: completedTs,
        coins_awarded: coinsAwarded,
        self_confirmed: selfConfirmed,
        journal_visited: journalVisited,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      });

      tx.set(
        summaryRef,
        {
          current_streak: streak.currentStreak,
          longest_streak: streak.longestStreak,
          last_completed_date: streak.lastCompletedDate,
          current_month: yearMonth,
          current_month_completed: completedDaysThisMonth,
          current_month_total: totalDaysThisMonth,
          total_completed_all_time: admin.firestore.FieldValue.increment(1),
          gold_coins: nextGoldCoins,
          current_month_coins: nextMonthCoins,
          notified_coin_thresholds: nextNotifiedThresholds,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      for (const milestone of crossedMilestones) {
        const alertId = coinMilestoneAlertDocId(uid, milestone.threshold);
        tx.set(
          db.collection('admin_coin_milestone_alerts').doc(alertId),
          buildCoinMilestoneAlertDoc({
            uid,
            userName: userNameForAlert,
            coins: nextGoldCoins,
            milestone,
            nowTs: completedTs,
          }),
          { merge: true }
        );
      }

      tx.set(
        walletTxRef,
        {
          uid,
          type: 'challenge_reward',
          amount: coinsAwarded,
          date_key: dateKey,
          year_month: yearMonth,
          challenge_id: log.challenge_id || '',
          title_ar: 'مكافأة إنجاز التحدي اليومي',
          title_en: 'Daily Challenge Reward',
          reason: 'إنجاز التحدي اليومي تلقائياً',
          actor_type: 'system',
          actor_name: 'النظام تلقائياً',
          balance_after: nextGoldCoins,
          created_at: completedTs,
        },
        { merge: true }
      );

      // Keep legacy engagement summary synced for backward compatibility.
      tx.set(
        userRef.collection('engagement').doc('summary'),
        {
          current_streak: streak.currentStreak,
          longest_streak: streak.longestStreak,
          last_activity_date: completedTs,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      return {
        status: 'completed',
        alreadyCompleted: false,
        dateKey,
        yearMonth,
        currentStreak: streak.currentStreak,
        longestStreak: streak.longestStreak,
        completedDaysThisMonth,
        totalDaysThisMonth,
        coinsAwarded,
        goldCoinsBalance: nextGoldCoins,
        currentMonthCoins: nextMonthCoins,
      };
    });
  });

  const equipMonthlyBadge = functions.https.onCall(async (data, context) => {
    const uid = requireAuthUid(context);
    const yearMonth = String((data && data.yearMonth) || '').trim();
    const userRef = db.collection('users').doc(uid);
    const summaryRef = userRef.collection('gamification').doc('summary');

    // Allow unequipping by passing empty yearMonth.
    if (!yearMonth) {
      await Promise.all([
        userRef.set(
          {
            equipped_badge_tier: null,
            equipped_badge_month: null,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        ),
        summaryRef.set(
          {
            equipped_badge_tier: null,
            equipped_badge_month: null,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        ),
      ]);
      return { equipped: false, tier: null, yearMonth: null };
    }

    const badgeRef = userRef.collection('monthly_badges').doc(yearMonth);
    const badgeSnap = await badgeRef.get();
    if (!badgeSnap.exists || !badgeSnap.data().tier) {
      throw new functions.https.HttpsError(
        'not-found',
        'Requested monthly badge has not been earned'
      );
    }

    const tier = badgeSnap.data().tier;
    await Promise.all([
      userRef.set(
        {
          equipped_badge_tier: tier,
          equipped_badge_month: yearMonth,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      ),
      summaryRef.set(
        {
          equipped_badge_tier: tier,
          equipped_badge_month: yearMonth,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      ),
    ]);

    return { equipped: true, tier, yearMonth };
  });

  const markBadgeCelebrated = functions.https.onCall(async (data, context) => {
    const uid = requireAuthUid(context);
    const yearMonth = String((data && data.yearMonth) || '').trim();
    if (!yearMonth) {
      throw new functions.https.HttpsError('invalid-argument', 'yearMonth is required');
    }

    const userRef = db.collection('users').doc(uid);
    await Promise.all([
      userRef
        .collection('monthly_badges')
        .doc(yearMonth)
        .set(
          {
            celebrated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        ),
      userRef
        .collection('gamification')
        .doc('summary')
        .set(
          {
            pending_celebration_month: null,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        ),
    ]);

    return { ok: true, yearMonth };
  });

  /**
   * Runs at 00:05 UTC on the 1st of every month to evaluate the prior month,
   * award Gold/Silver/Bronze badges, auto-equip onto user profiles, and send
   * a gentle celebration notification.
   */
  const evaluateMonthlyBadges = functions.pubsub
    .schedule('5 0 1 * *')
    .timeZone('UTC')
    .onRun(async () => {
      const now = new Date();
      const currentMonth = formatLocalDateKeys(now, 0).yearMonth;
      const targetMonth = getPreviousYearMonth(currentMonth);
      const totalDays = getDaysInMonth(targetMonth);

      const logsSnap = await db
        .collectionGroup('monthly_challenge_logs')
        .where('year_month', '==', targetMonth)
        .where('status', '==', 'completed')
        .get();

      const countsByUid = new Map();
      for (const doc of logsSnap.docs) {
        const d = doc.data();
        const uid = d.uid || (doc.ref.parent.parent && doc.ref.parent.parent.id);
        if (!uid) continue;
        countsByUid.set(uid, (countsByUid.get(uid) || 0) + 1);
      }

      let awarded = 0;
      for (const [uid, completedDays] of countsByUid.entries()) {
        const evalRes = computeBadgeTier(completedDays, totalDays);
        if (!evalRes.tier) continue;

        const meta = getBadgeMetadata(evalRes.tier);
        const userRef = db.collection('users').doc(uid);
        const badgeRef = userRef.collection('monthly_badges').doc(targetMonth);
        const existing = await badgeRef.get();
        if (existing.exists && existing.data().tier === evalRes.tier) continue;

        const batch = db.batch();
        batch.set(
          badgeRef,
          {
            year_month: targetMonth,
            tier: evalRes.tier,
            title_ar: meta.titleAr,
            title_en: meta.titleEn,
            completed_days: evalRes.completedDays,
            total_days: evalRes.totalDays,
            completion_pct: evalRes.completionPct,
            awarded_at: admin.firestore.FieldValue.serverTimestamp(),
            celebrated_at: null,
          },
          { merge: true }
        );

        // Auto-equip earned badge onto profile ring + mark celebration pending.
        batch.set(
          userRef,
          {
            equipped_badge_tier: evalRes.tier,
            equipped_badge_month: targetMonth,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        batch.set(
          userRef.collection('gamification').doc('summary'),
          {
            equipped_badge_tier: evalRes.tier,
            equipped_badge_month: targetMonth,
            pending_celebration_month: targetMonth,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        const userSnap = await userRef.get();
        const userData = userSnap.exists ? userSnap.data() : {};
        const allowPush = shouldDeliverPush(userData, 'monthly_badge');

        // Top-level notifications/{id} doc (project convention).
        const notifRef = db.collection('notifications').doc();
        batch.set(notifRef, {
          user_id: uid,
          title: `حصلت على شارة ${meta.titleAr}`,
          title_en: `You earned the ${meta.titleEn} badge`,
          body: `أتممت ${evalRes.completedDays} من أصل ${evalRes.totalDays} تحدياً هذا الشهر.`,
          body_en: `You completed ${evalRes.completedDays} of ${evalRes.totalDays} challenges this month.`,
          type: 'monthly_badge',
          is_read: false,
          push_fcm: allowPush,
          action_route: '/badges',
          route: '/badges',
          data: {
            type: 'monthly_badge',
            action_route: '/badges',
            route: '/badges',
            year_month: targetMonth,
            tier: evalRes.tier,
          },
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        });

        await batch.commit();
        awarded++;
      }

      console.log(`evaluateMonthlyBadges(${targetMonth}): awarded ${awarded} badges`);
      return null;
    });

  /**
   * Runs every 30 minutes to notify users whose challenge verification timer
   * just unlocked, respecting local quiet hours (22:00 - 07:59) and user
   * notification preferences.
   */
  const sendChallengeReadyNotifications = functions.pubsub
    .schedule('every 30 minutes')
    .onRun(async () => {
      const nowTs = admin.firestore.Timestamp.now();
      const readySnap = await db
        .collectionGroup('monthly_challenge_logs')
        .where('status', '==', 'started')
        .where('ready_notified', '==', false)
        .where('unlock_at', '<=', nowTs)
        .limit(200)
        .get();

      const now = new Date();
      let sent = 0;

      for (const doc of readySnap.docs) {
        const d = doc.data();
        const uid = d.uid || (doc.ref.parent.parent && doc.ref.parent.parent.id);
        if (!uid) continue;

        const { localHour } = formatLocalDateKeys(now, d.tz_offset_minutes || 0);
        if (isWithinQuietHours(localHour)) continue;

        const userSnap = await db.collection('users').doc(uid).get();
        const userData = userSnap.exists ? userSnap.data() : {};
        const allowPush = shouldDeliverPush(userData, 'challenge_ready');

        const batch = db.batch();
        batch.update(doc.ref, {
          ready_notified: true,
          ready_notified_at: admin.firestore.FieldValue.serverTimestamp(),
        });

        if (allowPush) {
          const notifRef = db.collection('notifications').doc();
          batch.set(notifRef, {
            user_id: uid,
            title: 'تحديك اليومي جاهز للتأكيد',
            title_en: 'Your daily challenge is ready to confirm',
            body: 'انتهت مدة تحدي اليوم. يمكنك تأكيد إنجازك الآن.',
            body_en: 'Your challenge time is up. Ready to confirm today\'s challenge?',
            type: 'challenge_ready',
            is_read: false,
            push_fcm: true,
            action_route: '/',
            route: '/',
            data: {
              type: 'challenge_ready',
              action_route: '/',
              route: '/',
              date_key: d.date_key || doc.id,
            },
            created_at: admin.firestore.FieldValue.serverTimestamp(),
          });
          sent++;
        }

        await batch.commit();
      }

      console.log(`sendChallengeReadyNotifications: notified ${sent} users`);
      return null;
    });

  /**
   * Toggles whether the user's equipped monthly badge is publicly visible
   * to other community members (default: true).
   */
  const setBadgeVisibility = functions.https.onCall(async (data, context) => {
    const uid = requireAuthUid(context);
    const visible = data && typeof data.visible === 'boolean' ? data.visible : true;
    const userRef = db.collection('users').doc(uid);
    const summaryRef = userRef.collection('gamification').doc('summary');

    await Promise.all([
      userRef.set(
        {
          badge_public_visible: visible,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      ),
      summaryRef.set(
        {
          badge_public_visible: visible,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      ),
    ]);

    return { ok: true, visible };
  });

  return {
    startDailyChallenge,
    completeDailyChallenge,
    equipMonthlyBadge,
    setBadgeVisibility,
    markBadgeCelebrated,
    evaluateMonthlyBadges,
    sendChallengeReadyNotifications,
  };
}

module.exports = { createMonthlyGamificationHandlers };
