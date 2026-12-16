'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  COIN_MILESTONE_THRESHOLDS,
  detectNewlyCrossedCoinMilestones,
  coinMilestoneAlertDocId,
  buildCoinMilestoneAlertDoc,
} = require('../lib/coinMilestoneAlerts');

test('COIN_MILESTONE_THRESHOLDS defines exact 15 / 30 / 60 reward tiers', () => {
  assert.deepEqual(
    COIN_MILESTONE_THRESHOLDS.map((m) => m.threshold),
    [15, 30, 60]
  );
  assert.equal(COIN_MILESTONE_THRESHOLDS[0].rewardCode, 'discount_10');
  assert.equal(COIN_MILESTONE_THRESHOLDS[1].rewardCode, 'discount_20');
  assert.equal(COIN_MILESTONE_THRESHOLDS[2].rewardCode, 'free_session');
});

test('detectNewlyCrossedCoinMilestones fires once per threshold and skips notified ones', () => {
  assert.deepEqual(
    detectNewlyCrossedCoinMilestones({
      previousCoins: 13,
      nextCoins: 14,
      notifiedThresholds: [],
    }),
    []
  );

  const at15 = detectNewlyCrossedCoinMilestones({
    previousCoins: 14,
    nextCoins: 15,
    notifiedThresholds: [],
  });
  assert.deepEqual(
    at15.map((m) => m.threshold),
    [15]
  );

  // Already notified for 15: reaching 16 must NOT re-fire 15.
  assert.deepEqual(
    detectNewlyCrossedCoinMilestones({
      previousCoins: 15,
      nextCoins: 16,
      notifiedThresholds: [15],
    }),
    []
  );

  // Crossing 30 fires only 30 when 15 is already notified.
  const at30 = detectNewlyCrossedCoinMilestones({
    previousCoins: 29,
    nextCoins: 30,
    notifiedThresholds: [15],
  });
  assert.deepEqual(
    at30.map((m) => m.threshold),
    [30]
  );

  // Jump straight to 65 with only 15 notified fires both 30 and 60 once.
  const jump65 = detectNewlyCrossedCoinMilestones({
    previousCoins: 20,
    nextCoins: 65,
    notifiedThresholds: [15],
  });
  assert.deepEqual(
    jump65.map((m) => m.threshold),
    [30, 60]
  );

  // All 3 notified: no more alerts.
  assert.deepEqual(
    detectNewlyCrossedCoinMilestones({
      previousCoins: 65,
      nextCoins: 70,
      notifiedThresholds: [15, 30, 60],
    }),
    []
  );
});

test('buildCoinMilestoneAlertDoc creates deterministic id, Arabic copy, and user profile route', () => {
  assert.equal(coinMilestoneAlertDocId('user_abc', 15), 'user_abc_15');
  const doc = buildCoinMilestoneAlertDoc({
    uid: 'user_abc',
    userName: 'أحمد علي',
    coins: 15,
    milestone: COIN_MILESTONE_THRESHOLDS[0],
    nowTs: 'NOW',
  });
  assert.equal(doc.uid, 'user_abc');
  assert.equal(doc.user_name, 'أحمد علي');
  assert.equal(doc.coins, 15);
  assert.equal(doc.threshold, 15);
  assert.equal(doc.route, '/admin/users/user_abc');
  assert.equal(doc.acknowledged, false);
  assert.match(doc.body_ar, /خصم ١٠٪/);
});
