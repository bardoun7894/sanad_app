'use strict';

const { getDaysInMonth } = require('./monthlyGamification');

/**
 * Validates and parses a YYYY-MM yearMonth string.
 * Throws Error on invalid format or month out of 1..12.
 */
function parseYearMonth(input, fallbackDate = new Date()) {
  if (!input) {
    const y = fallbackDate.getUTCFullYear();
    const m = fallbackDate.getUTCMonth() + 1;
    const yearMonth = `${y}-${String(m).padStart(2, '0')}`;
    return { year: y, month: m, yearMonth, daysInMonth: getDaysInMonth(yearMonth) };
  }
  const raw = String(input).trim();
  if (!/^\d{4}-\d{2}$/.test(raw)) {
    throw new Error('yearMonth must match YYYY-MM');
  }
  const [yStr, mStr] = raw.split('-');
  const year = Number(yStr);
  const month = Number(mStr);
  if (month < 1 || month > 12 || year < 2024 || year > 2035) {
    throw new Error('yearMonth out of allowed range');
  }
  return { year, month, yearMonth: raw, daysInMonth: getDaysInMonth(raw) };
}

/**
 * Validates an admin Gold Coin wallet adjustment request.
 */
function validateCoinAdjustment({ userId, delta, reason }) {
  const uid = String(userId || '').trim();
  if (!uid) {
    throw new Error('userId is required');
  }
  const parsedDelta = Number(delta);
  if (!Number.isInteger(parsedDelta) || parsedDelta === 0) {
    throw new Error('delta must be a non-zero integer');
  }
  if (Math.abs(parsedDelta) > 1000) {
    throw new Error('delta cannot exceed +/-1000 coins in a single adjustment');
  }
  const cleanReason = String(reason || '').trim();
  if (cleanReason.length < 3 || cleanReason.length > 200) {
    throw new Error('reason must be between 3 and 200 characters');
  }
  return { userId: uid, delta: parsedDelta, reason: cleanReason };
}

/**
 * Computes resulting coin balance after an admin adjustment, preventing negative balances.
 */
function computeNextCoinBalance(currentBalance, delta) {
  const current = Math.max(0, Number(currentBalance) || 0);
  const next = current + delta;
  if (next < 0) {
    throw new Error(
      `Insufficient coin balance (${current}) for adjustment (${delta})`
    );
  }
  return next;
}

/**
 * Builds canonical `users/{uid}/wallet_transactions/{txId}` document matching
 * the mobile `WalletTransaction` schema.
 */
function buildCoinAdjustmentTx({
  uid,
  delta,
  nextBalance,
  reason,
  actorUid,
  actorName = '',
  dateKey,
  yearMonth,
  nowTs,
}) {
  const isGrant = delta > 0;
  return {
    uid,
    type: isGrant ? 'admin_grant' : 'admin_deduct',
    amount: delta,
    date_key: dateKey,
    year_month: yearMonth,
    challenge_id: '',
    title_ar: isGrant ? 'رصيد مضاف من فريق سند' : 'خصم عملات ذهبية (استرداد مكافأة)',
    title_en: isGrant ? 'Sanad Team Coin Credit' : 'Gold Coin Redemption / Deduction',
    reason,
    actor_type: 'admin',
    actor_uid: actorUid,
    actor_name: actorName || actorUid,
    balance_after: nextBalance,
    created_at: nowTs,
  };
}

/**
 * Pure aggregation for `adminGetGamificationOverview`.
 * Excludes demo users (`is_demo === true`) and non-user roles from retention ratios.
 */
function aggregateGamificationOverview({
  summaries = [],
  todayLogs = [],
  monthLogs = [],
  badges = [],
  reels = [],
  posts = [],
  users = [],
  todayKey = '',
  yearMonth = '',
}) {
  const realUsersById = new Map();
  let pushOptInCount = 0;
  let dailyRemindersOptInCount = 0;
  let morningAnchorsSentToday = 0;
  let comebackD7Sent = 0;
  let comebackD14Sent = 0;

  for (const u of users) {
    if (!u || u.is_demo === true) continue;
    const role = String(u.role || 'user').toLowerCase();
    if (role !== 'user') continue;
    realUsersById.set(u.uid, u);

    if (u.notifications_enabled !== false) pushOptInCount++;
    if (u.notifications_enabled !== false && u.daily_reminders !== false) {
      dailyRemindersOptInCount++;
    }
    if (todayKey && u.last_morning_challenge_date === todayKey) {
      morningAnchorsSentToday++;
    }
    const comebackStage = u.comeback_nudge_state && u.comeback_nudge_state.stage;
    if (comebackStage === 'd7') comebackD7Sent++;
    if (comebackStage === 'd14') comebackD14Sent++;
  }

  let totalGoldCoins = 0;
  let monthGoldCoins = 0;
  let activeCoinHolders = 0;
  let activeStreaks = 0;
  const holders = [];

  for (const s of summaries) {
    if (!s || !s.uid) continue;
    const userDoc = realUsersById.get(s.uid);
    if (users.length > 0 && !userDoc) continue;

    const coins = Math.max(0, Number(s.gold_coins) || 0);
    const currentStreak = Math.max(0, Number(s.current_streak) || 0);
    const mCoins =
      s.current_month === yearMonth ? Math.max(0, Number(s.current_month_coins) || 0) : 0;

    totalGoldCoins += coins;
    monthGoldCoins += mCoins;
    if (coins > 0) {
      activeCoinHolders++;
      holders.push({
        uid: s.uid,
        name:
          (userDoc && (userDoc.display_name || userDoc.name || userDoc.email)) ||
          s.uid,
        goldCoins: coins,
        currentStreak,
        monthCompleted:
          s.current_month === yearMonth
            ? Math.max(0, Number(s.current_month_completed) || 0)
            : 0,
        equippedBadgeTier: s.equipped_badge_tier || 'none',
      });
    }
    if (currentStreak > 0) activeStreaks++;
  }

  holders.sort((a, b) => b.goldCoins - a.goldCoins || b.currentStreak - a.currentStreak);

  let startedToday = 0;
  let completedToday = 0;
  for (const log of todayLogs) {
    if (!log) continue;
    if (log.status === 'completed') {
      completedToday++;
      startedToday++;
    } else if (log.status === 'started') {
      startedToday++;
    }
  }

  let monthCompletions = 0;
  const monthActiveUids = new Set();
  for (const log of monthLogs) {
    if (!log) continue;
    if (log.uid) monthActiveUids.add(log.uid);
    if (log.status === 'completed') monthCompletions++;
  }

  const badgeCounts = { gold: 0, silver: 0, bronze: 0, total: 0 };
  for (const b of badges) {
    if (!b) continue;
    const tier = String(b.tier || '').toLowerCase();
    if (tier === 'gold' || tier === 'silver' || tier === 'bronze') {
      badgeCounts[tier]++;
      badgeCounts.total++;
    }
  }

  let publishedReels = 0;
  let totalReelViews = 0;
  let totalReelLikes = 0;
  for (const r of reels) {
    if (!r) continue;
    if (r.is_published === true) publishedReels++;
    totalReelViews += Math.max(0, Number(r.views_count) || 0);
    totalReelLikes += Math.max(0, Number(r.likes_count) || 0);
  }

  let officialPostsCount = 0;
  let communityPostsCount = 0;
  for (const p of posts) {
    if (!p) continue;
    if (p.post_source === 'sanad_official') {
      officialPostsCount++;
    } else {
      communityPostsCount++;
    }
  }

  const totalRealUsers = realUsersById.size;
  const pct = (num, den) => (den > 0 ? Math.round((num / den) * 100) : 0);

  return {
    yearMonth,
    todayKey,
    coins: {
      totalGoldCoins,
      monthGoldCoins,
      activeCoinHolders,
      topHolders: holders.slice(0, 10),
      milestoneHolders: holders.filter((h) => h.goldCoins >= 15),
    },
    challenges: {
      startedToday,
      completedToday,
      monthCompletions,
      monthActiveParticipants: monthActiveUids.size,
      activeStreaks,
    },
    badges: badgeCounts,
    reels: {
      total: reels.length,
      published: publishedReels,
      totalViews: totalReelViews,
      totalLikes: totalReelLikes,
    },
    community: {
      officialPostsCount,
      communityPostsCount,
    },
    retention: {
      totalUsers: totalRealUsers,
      pushOptInCount,
      pushOptInRate: pct(pushOptInCount, totalRealUsers),
      dailyRemindersOptInCount,
      dailyRemindersOptInRate: pct(dailyRemindersOptInCount, totalRealUsers),
      morningAnchorsSentToday,
      comebackD7Sent,
      comebackD14Sent,
    },
  };
}

module.exports = {
  parseYearMonth,
  validateCoinAdjustment,
  computeNextCoinBalance,
  buildCoinAdjustmentTx,
  aggregateGamificationOverview,
};
