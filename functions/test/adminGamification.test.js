'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  parseYearMonth,
  validateCoinAdjustment,
  computeNextCoinBalance,
  buildCoinAdjustmentTx,
  aggregateGamificationOverview,
} = require('../lib/adminGamification');

test('parseYearMonth validates YYYY-MM and computes accurate month length', () => {
  assert.deepEqual(parseYearMonth('2026-12'), {
    year: 2026,
    month: 12,
    yearMonth: '2026-12',
    daysInMonth: 31,
  });
  assert.deepEqual(parseYearMonth('2028-02'), {
    year: 2028,
    month: 2,
    yearMonth: '2028-02',
    daysInMonth: 29,
  });
  assert.throws(() => parseYearMonth('2026-13'), /range/);
  assert.throws(() => parseYearMonth('bad'), /YYYY-MM/);
});

test('validateCoinAdjustment and computeNextCoinBalance enforce safe bounds', () => {
  assert.deepEqual(
    validateCoinAdjustment({ userId: 'u1', delta: 5, reason: 'Community helper reward' }),
    { userId: 'u1', delta: 5, reason: 'Community helper reward' }
  );
  assert.throws(() => validateCoinAdjustment({ userId: '', delta: 5, reason: 'ok reason' }));
  assert.throws(() => validateCoinAdjustment({ userId: 'u1', delta: 0, reason: 'ok reason' }));
  assert.throws(() => validateCoinAdjustment({ userId: 'u1', delta: 1.5, reason: 'ok reason' }));
  assert.throws(() => validateCoinAdjustment({ userId: 'u1', delta: 1500, reason: 'ok reason' }));
  assert.throws(() => validateCoinAdjustment({ userId: 'u1', delta: 5, reason: 'no' }));

  assert.equal(computeNextCoinBalance(10, 5), 15);
  assert.equal(computeNextCoinBalance(10, -10), 0);
  assert.throws(() => computeNextCoinBalance(3, -5), /Insufficient coin balance/);
});

test('buildCoinAdjustmentTx creates schema-compatible wallet transaction without exclamation marks', () => {
  const grantTx = buildCoinAdjustmentTx({
    uid: 'u1',
    delta: 3,
    nextBalance: 8,
    reason: 'Beta tester thank-you',
    actorUid: 'admin1',
    dateKey: '2026-12-03',
    yearMonth: '2026-12',
    nowTs: 'TS',
  });
  assert.equal(grantTx.type, 'admin_grant');
  assert.equal(grantTx.amount, 3);
  assert.equal(grantTx.balance_after, 8);
  assert.equal(grantTx.actor_uid, 'admin1');
  assert.equal(grantTx.title_ar.includes('!'), false);
  assert.equal(grantTx.title_en.includes('!'), false);

  const deductTx = buildCoinAdjustmentTx({
    uid: 'u1',
    delta: -2,
    nextBalance: 6,
    reason: 'Session discount redemption',
    actorUid: 'admin1',
    dateKey: '2026-12-03',
    yearMonth: '2026-12',
    nowTs: 'TS',
  });
  assert.equal(deductTx.type, 'admin_deduct');
  assert.equal(deductTx.amount, -2);
  assert.equal(deductTx.balance_after, 6);
});

test('aggregateGamificationOverview computes coins, badges, reels, posts, and Hooked retention while excluding demo/staff accounts', () => {
  const res = aggregateGamificationOverview({
    yearMonth: '2026-12',
    todayKey: '2026-12-03',
    users: [
      {
        uid: 'u1',
        role: 'user',
        display_name: 'Amina',
        notifications_enabled: true,
        daily_reminders: true,
        last_morning_challenge_date: '2026-12-03',
      },
      {
        uid: 'u2',
        role: 'user',
        display_name: 'Omar',
        notifications_enabled: true,
        daily_reminders: false,
        comeback_nudge_state: { stage: 'd7' },
      },
      {
        uid: 'u3',
        role: 'user',
        display_name: 'Salma',
        notifications_enabled: false,
        daily_reminders: false,
        comeback_nudge_state: { stage: 'd14' },
      },
      { uid: 'demo1', role: 'user', is_demo: true, display_name: 'Demo' },
      { uid: 'adm1', role: 'admin', display_name: 'Admin' },
    ],
    summaries: [
      {
        uid: 'u1',
        gold_coins: 12,
        current_month: '2026-12',
        current_month_coins: 3,
        current_month_completed: 3,
        current_streak: 4,
        equipped_badge_tier: 'gold',
      },
      {
        uid: 'u2',
        gold_coins: 5,
        current_month: '2026-12',
        current_month_coins: 1,
        current_month_completed: 1,
        current_streak: 0,
      },
      {
        uid: 'demo1',
        gold_coins: 999,
        current_month: '2026-12',
        current_month_coins: 99,
        current_streak: 30,
      },
    ],
    todayLogs: [
      { uid: 'u1', status: 'completed' },
      { uid: 'u2', status: 'started' },
    ],
    monthLogs: [
      { uid: 'u1', status: 'completed' },
      { uid: 'u1', status: 'completed' },
      { uid: 'u2', status: 'started' },
    ],
    badges: [
      { tier: 'gold' },
      { tier: 'silver' },
      { tier: 'bronze' },
      { tier: 'bronze' },
    ],
    reels: [
      { is_published: true, views_count: 120, likes_count: 14 },
      { is_published: false, views_count: 5, likes_count: 1 },
    ],
    posts: [
      { post_source: 'sanad_official' },
      { post_source: 'sanad_official' },
      { post_source: 'community' },
    ],
  });

  assert.equal(res.coins.totalGoldCoins, 17);
  assert.equal(res.coins.monthGoldCoins, 4);
  assert.equal(res.coins.activeCoinHolders, 2);
  assert.equal(res.coins.topHolders[0].uid, 'u1');
  assert.equal(res.challenges.startedToday, 2);
  assert.equal(res.challenges.completedToday, 1);
  assert.equal(res.challenges.monthCompletions, 2);
  assert.equal(res.challenges.monthActiveParticipants, 2);
  assert.equal(res.challenges.activeStreaks, 1);
  assert.deepEqual(res.badges, { gold: 1, silver: 1, bronze: 2, total: 4 });
  assert.deepEqual(res.reels, { total: 2, published: 1, totalViews: 125, totalLikes: 15 });
  assert.deepEqual(res.community, { officialPostsCount: 2, communityPostsCount: 1 });
  assert.deepEqual(res.retention, {
    totalUsers: 3,
    pushOptInCount: 2,
    pushOptInRate: 67,
    dailyRemindersOptInCount: 1,
    dailyRemindersOptInRate: 33,
    morningAnchorsSentToday: 1,
    comebackD7Sent: 1,
    comebackD14Sent: 1,
  });
});
