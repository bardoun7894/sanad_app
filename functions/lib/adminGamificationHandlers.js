'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const {
  getDaysInMonth,
  computeBadgeTier,
  formatLocalDateKeys,
  getBadgeMetadata,
} = require('./monthlyGamification');
const { shouldDeliverPush } = require('./hookedRetention');
const {
  parseYearMonth,
  validateCoinAdjustment,
  computeNextCoinBalance,
  buildCoinAdjustmentTx,
  aggregateGamificationOverview,
} = require('./adminGamification');
const {
  detectNewlyCrossedCoinMilestones,
  coinMilestoneAlertDocId,
  buildCoinMilestoneAlertDoc,
} = require('./coinMilestoneAlerts');
const { CHALLENGES_31 } = require('../scripts/seed_monthly_challenges');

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
  return context.auth.uid;
}

/**
 * Admin Cloud Functions for Dec 2026 features:
 * - Gamification & Hooked Retention Overview KPIs
 * - Server-authoritative Gold Coin wallet adjustments with audit trail
 * - One-click Monthly Challenge Seeder from CMS
 * - Manual Monthly Badge Evaluation trigger
 */
function createAdminGamificationHandlers(db) {
  const adminGetGamificationOverview = functions.https.onCall(async (data, context) => {
    await requireAdmin(db, context);

    let parsed;
    try {
      parsed = parseYearMonth(data && data.yearMonth, new Date());
    } catch (err) {
      throw new functions.https.HttpsError('invalid-argument', err.message);
    }

    const { dateKey: todayKey } = formatLocalDateKeys(new Date(), 120);
    const { yearMonth } = parsed;

    const [
      usersSnap,
      gamificationSnap,
      monthLogsSnap,
      badgesSnap,
      reelsSnap,
      postsSnap,
    ] = await Promise.all([
      db.collection('users').get(),
      db.collectionGroup('gamification').get(),
      db
        .collectionGroup('monthly_challenge_logs')
        .where('year_month', '==', yearMonth)
        .get(),
      db
        .collectionGroup('monthly_badges')
        .where('year_month', '==', yearMonth)
        .get(),
      db.collection('reels').get(),
      db.collection('posts').get(),
    ]);

    const users = usersSnap.docs.map((d) => ({ uid: d.id, ...d.data() }));
    const summaries = gamificationSnap.docs
      .filter((d) => d.id === 'summary')
      .map((d) => ({
        uid: d.ref.parent && d.ref.parent.parent ? d.ref.parent.parent.id : '',
        ...d.data(),
      }));

    const monthLogs = monthLogsSnap.docs.map((d) => {
      const val = d.data() || {};
      const uid = val.uid || (d.ref.parent && d.ref.parent.parent ? d.ref.parent.parent.id : '');
      return { uid, date_key: val.date_key || d.id, ...val };
    });
    const todayLogs = monthLogs.filter((l) => l.date_key === todayKey);

    const badges = badgesSnap.docs.map((d) => d.data() || {});
    const reels = reelsSnap.docs.map((d) => d.data() || {});
    const posts = postsSnap.docs.map((d) => d.data() || {});

    const overview = aggregateGamificationOverview({
      summaries,
      todayLogs,
      monthLogs,
      badges,
      reels,
      posts,
      users,
      todayKey,
      yearMonth,
    });

    // Idempotently ensure existing >=15/30/60 coin holders have their one-time
    // milestone alert created (respects notified_coin_thresholds so it never repeats).
    const usersById = new Map(users.map((u) => [u.uid, u]));
    const nowTs = admin.firestore.Timestamp.now();
    const pendingBackfills = [];
    for (const s of summaries) {
      const uid = s.uid;
      if (!uid) continue;
      const userData = usersById.get(uid);
      if (!userData || userData.is_demo === true) continue;
      const role = String(userData.role || 'user').toLowerCase();
      if (role !== 'user') continue;
      const coins = Math.max(0, Number(s.gold_coins) || 0);
      if (coins < 15) continue;
      const existingNotified = Array.isArray(s.notified_coin_thresholds)
        ? s.notified_coin_thresholds
        : [];
      const crossed = detectNewlyCrossedCoinMilestones({
        previousCoins: 0,
        nextCoins: coins,
        notifiedThresholds: existingNotified,
      });
      if (crossed.length === 0) continue;
      const nextNotified = Array.from(
        new Set([...existingNotified, ...crossed.map((m) => m.threshold)])
      );
      const userName =
        userData.display_name ||
        userData.name ||
        userData.full_name ||
        userData.email ||
        uid;
      pendingBackfills.push(
        (async () => {
          const batch = db.batch();
          for (const milestone of crossed) {
            const alertRef = db
              .collection('admin_coin_milestone_alerts')
              .doc(coinMilestoneAlertDocId(uid, milestone.threshold));
            const existingAlert = await alertRef.get();
            if (!existingAlert.exists) {
              batch.set(
                alertRef,
                buildCoinMilestoneAlertDoc({
                  uid,
                  userName,
                  coins,
                  milestone,
                  nowTs,
                })
              );
            }
          }
          batch.set(
            db.collection('users').doc(uid).collection('gamification').doc('summary'),
            { notified_coin_thresholds: nextNotified },
            { merge: true }
          );
          await batch.commit();
        })().catch(() => {})
      );
    }
    if (pendingBackfills.length > 0) {
      await Promise.all(pendingBackfills);
    }

    return overview;
  });

  const adminAdjustUserGoldCoins = functions.https.onCall(async (data, context) => {
    const actorUid = await requireAdmin(db, context);
    const actorName =
      String(
        (context.auth &&
          context.auth.token &&
          (context.auth.token.name || context.auth.token.email)) ||
          actorUid
      ).trim();

    let validated;
    try {
      validated = validateCoinAdjustment(data || {});
    } catch (err) {
      throw new functions.https.HttpsError('invalid-argument', err.message);
    }

    const { userId, delta, reason } = validated;
    const notifyUser = Boolean(data && data.notifyUser === true);
    const now = new Date();
    const { dateKey, yearMonth } = formatLocalDateKeys(now, 120);
    const nowTs = admin.firestore.Timestamp.fromMillis(now.getTime());

    const userRef = db.collection('users').doc(userId);
    const summaryRef = userRef.collection('gamification').doc('summary');
    const walletTxRef = userRef.collection('wallet_transactions').doc();

    let nextBalance = 0;
    let allowPush = false;

    try {
      await db.runTransaction(async (tx) => {
        const [userSnap, summarySnap] = await Promise.all([
          tx.get(userRef),
          tx.get(summaryRef),
        ]);

        if (!userSnap.exists) {
          throw new functions.https.HttpsError('not-found', 'User not found');
        }

        const userData = userSnap.data() || {};
        allowPush = notifyUser && shouldDeliverPush(userData, 'wallet_update');

        const summary = summarySnap.exists ? summarySnap.data() : {};
        const prevBalance = Number(summary.gold_coins) || 0;
        nextBalance = computeNextCoinBalance(prevBalance, delta);

        const existingNotified = Array.isArray(summary.notified_coin_thresholds)
          ? summary.notified_coin_thresholds
          : [];
        const crossedMilestones =
          delta > 0
            ? detectNewlyCrossedCoinMilestones({
                previousCoins: prevBalance,
                nextCoins: nextBalance,
                notifiedThresholds: existingNotified,
              })
            : [];
        const nextNotifiedThresholds = Array.from(
          new Set([
            ...existingNotified,
            ...crossedMilestones.map((m) => m.threshold),
          ])
        );
        const userNameForAlert =
          userData.display_name ||
          userData.name ||
          userData.full_name ||
          userData.email ||
          userId;

        tx.set(
          summaryRef,
          {
            gold_coins: nextBalance,
            notified_coin_thresholds: nextNotifiedThresholds,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        for (const milestone of crossedMilestones) {
          const alertId = coinMilestoneAlertDocId(userId, milestone.threshold);
          tx.set(
            db.collection('admin_coin_milestone_alerts').doc(alertId),
            buildCoinMilestoneAlertDoc({
              uid: userId,
              userName: userNameForAlert,
              coins: nextBalance,
              milestone,
              nowTs,
            }),
            { merge: true }
          );
        }

        tx.set(
          walletTxRef,
          buildCoinAdjustmentTx({
            uid: userId,
            delta,
            nextBalance,
            reason,
            actorUid,
            actorName,
            dateKey,
            yearMonth,
            nowTs,
          })
        );
      });
    } catch (err) {
      if (err instanceof functions.https.HttpsError) throw err;
      throw new functions.https.HttpsError('failed-precondition', err.message);
    }

    const postWrites = [
      db.collection('activity_logs').add({
        user_id: userId,
        actor_uid: actorUid,
        type: 'admin_gold_coin_adjustment',
        delta,
        balance_after: nextBalance,
        reason,
        created_at: admin.firestore.FieldValue.serverTimestamp(),
      }),
    ];

    if (notifyUser) {
      const isGrant = delta > 0;
      const absDelta = Math.abs(delta);
      postWrites.push(
        db.collection('notifications').add({
          user_id: userId,
          title: isGrant ? 'تمت إضافة رصيد إلى محفظتك' : 'تحديث رصيد محفظة سند',
          title_en: isGrant ? 'Gold coins added to your wallet' : 'Sanad wallet balance updated',
          body: isGrant
            ? `أُضيفت ${absDelta} عملة ذهبية إلى محفظتك (${reason})`
            : `تم تعديل رصيدك بمقدار ${absDelta} عملة ذهبية (${reason})`,
          body_en: isGrant
            ? `${absDelta} Gold Coins added to your wallet (${reason})`
            : `${absDelta} Gold Coins adjusted in your wallet (${reason})`,
          type: 'wallet_update',
          is_read: false,
          push_fcm: allowPush,
          action_route: '/badges',
          route: '/badges',
          data: {
            type: 'wallet_update',
            action_route: '/badges',
            route: '/badges',
            delta: String(delta),
            balance_after: String(nextBalance),
          },
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        })
      );
    }

    await Promise.all(postWrites);

    return {
      ok: true,
      userId,
      delta,
      balanceAfter: nextBalance,
      transactionId: walletTxRef.id,
    };
  });

  const adminSeedMonthlyChallenges = functions.https.onCall(async (data, context) => {
    const actorUid = await requireAdmin(db, context);
    const actorName =
      String(
        (context.auth &&
          context.auth.token &&
          (context.auth.token.name || context.auth.token.email)) ||
          actorUid
      ).trim();

    let parsed;
    try {
      parsed = parseYearMonth(data && data.yearMonth, new Date());
    } catch (err) {
      throw new functions.https.HttpsError('invalid-argument', err.message);
    }

    const { yearMonth, daysInMonth } = parsed;
    const overwrite = Boolean(data && data.overwrite === true);
    const arcToType = {
      grounding: 'breathing',
      clarity: 'mindfulness',
      boundaries: 'selfCare',
      gratitude: 'gratitude',
    };

    const items = CHALLENGES_31.slice(0, daysInMonth);
    const refs = items.map((item) => {
      const dayStr = String(item.day).padStart(2, '0');
      return db.collection('daily_challenges').doc(`monthly_${yearMonth}_${dayStr}`);
    });

    const existingSnaps = overwrite ? [] : await db.getAll(...refs);
    const batch = db.batch();
    let seeded = 0;
    let skipped = 0;

    for (let i = 0; i < items.length; i++) {
      if (!overwrite && existingSnaps[i] && existingSnaps[i].exists) {
        skipped++;
        continue;
      }
      const item = items[i];
      const dayStr = String(item.day).padStart(2, '0');
      batch.set(
        refs[i],
        {
          title: item.titleAr,
          title_en: item.titleEn,
          description: item.descAr,
          description_en: item.descEn,
          type: arcToType[item.weekArc] || 'mindfulness',
          duration_minutes: item.duration,
          week_arc: item.weekArc,
          scheduled_date: `${yearMonth}-${dayStr}`,
          order: item.day,
          is_active: true,
          updated_by: actorUid,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      seeded++;
    }

    if (seeded > 0) {
      await batch.commit();
    }

    return { ok: true, yearMonth, daysInMonth, seeded, skipped };
  });

  const adminTriggerMonthlyBadgeEvaluation = functions.https.onCall(
    async (data, context) => {
      await requireAdmin(db, context);

      let parsed;
      try {
        parsed = parseYearMonth(data && data.yearMonth, new Date());
      } catch (err) {
        throw new functions.https.HttpsError('invalid-argument', err.message);
      }

      const targetMonth = parsed.yearMonth;
      const totalDays = getDaysInMonth(targetMonth);

      const logsSnap = await db
        .collectionGroup('monthly_challenge_logs')
        .where('year_month', '==', targetMonth)
        .where('status', '==', 'completed')
        .get();

      const countsByUser = new Map();
      for (const doc of logsSnap.docs) {
        const d = doc.data() || {};
        const uid = d.uid || (doc.ref.parent && doc.ref.parent.parent ? doc.ref.parent.parent.id : '');
        if (!uid) continue;
        countsByUser.set(uid, (countsByUser.get(uid) || 0) + 1);
      }

      let awarded = 0;
      let skipped = 0;

      for (const [uid, completedDays] of countsByUser.entries()) {
        const evalRes = computeBadgeTier(completedDays, totalDays);
        if (evalRes.tier === 'none') {
          skipped++;
          continue;
        }

        const userRef = db.collection('users').doc(uid);
        const badgeRef = userRef.collection('monthly_badges').doc(targetMonth);
        const existingBadge = await badgeRef.get();
        if (existingBadge.exists) {
          skipped++;
          continue;
        }

        const userSnap = await userRef.get();
        const userData = userSnap.exists ? userSnap.data() : {};
        const allowPush = shouldDeliverPush(userData, 'monthly_badge');
        const meta = getBadgeMetadata(evalRes.tier);
        const batch = db.batch();

        batch.set(badgeRef, {
          year_month: targetMonth,
          tier: evalRes.tier,
          completed_days: completedDays,
          total_days: totalDays,
          completion_rate: evalRes.completionRate,
          awarded_at: admin.firestore.FieldValue.serverTimestamp(),
          celebrated: false,
          badge_name_ar: meta.nameAr,
          badge_name_en: meta.nameEn,
        });

        batch.set(
          userRef.collection('gamification').doc('summary'),
          {
            equipped_badge_month: targetMonth,
            equipped_badge_tier: evalRes.tier,
            pending_celebration_month: targetMonth,
            pending_celebration_tier: evalRes.tier,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        batch.set(
          userRef,
          {
            equipped_badge_month: targetMonth,
            equipped_badge_tier: evalRes.tier,
          },
          { merge: true }
        );

        const notifRef = db.collection('notifications').doc();
        batch.set(notifRef, {
          user_id: uid,
          title: `حصلت على شارة ${meta.nameAr}`,
          title_en: `You earned the ${meta.nameEn} badge`,
          body: `أنجزت ${completedDays} من ${totalDays} يوماً في ${targetMonth}`,
          body_en: `You completed ${completedDays} of ${totalDays} days in ${targetMonth}`,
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

      return {
        ok: true,
        yearMonth: targetMonth,
        evaluatedUsers: countsByUser.size,
        awarded,
        skipped,
      };
    }
  );

  return {
    adminGetGamificationOverview,
    adminAdjustUserGoldCoins,
    adminSeedMonthlyChallenges,
    adminTriggerMonthlyBadgeEvaluation,
  };
}

module.exports = { createAdminGamificationHandlers };
