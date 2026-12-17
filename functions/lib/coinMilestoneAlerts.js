'use strict';

/**
 * Gold Coin reward thresholds that trigger a one-time instant admin alert
 * when a user reaches each milestone.
 */
const COIN_MILESTONE_THRESHOLDS = Object.freeze([
  Object.freeze({
    threshold: 15,
    rewardCode: 'discount_10',
    rewardLabelAr: 'خصم ١٠٪ على جلسة',
    rewardLabelEn: '10% session discount',
  }),
  Object.freeze({
    threshold: 30,
    rewardCode: 'discount_20',
    rewardLabelAr: 'خصم ٢٠٪ على جلسة',
    rewardLabelEn: '20% session discount',
  }),
  Object.freeze({
    threshold: 60,
    rewardCode: 'free_session',
    rewardLabelAr: 'جلسة مجانية',
    rewardLabelEn: 'Free session',
  }),
]);

/**
 * Pure detection of newly reached Gold Coin milestones, firing at most once
 * per threshold per user.
 *
 * @param {object} params
 * @param {number} params.previousCoins
 * @param {number} params.nextCoins
 * @param {number[]} [params.notifiedThresholds]
 * @returns {Array<{threshold: number, rewardCode: string, rewardLabelAr: string, rewardLabelEn: string}>}
 */
function detectNewlyCrossedCoinMilestones({
  previousCoins = 0,
  nextCoins = 0,
  notifiedThresholds = [],
}) {
  const next = Math.max(0, Number(nextCoins) || 0);
  const already = new Set(
    Array.isArray(notifiedThresholds)
      ? notifiedThresholds.map((n) => Number(n)).filter((n) => Number.isFinite(n))
      : []
  );

  // Only emit when balance reaches or exceeds a threshold that has not yet been notified.
  return COIN_MILESTONE_THRESHOLDS.filter(
    (m) => next >= m.threshold && !already.has(m.threshold)
  );
}

/**
 * Builds the deterministic alert document ID for (uid, threshold) so concurrent
 * writes can never duplicate an alert for the same threshold.
 */
function coinMilestoneAlertDocId(uid, threshold) {
  return `${String(uid).trim()}_${Number(threshold)}`;
}

/**
 * Builds the `admin_coin_milestone_alerts/{uid}_{threshold}` payload.
 */
function buildCoinMilestoneAlertDoc({
  uid,
  userName,
  coins,
  milestone,
  nowTs,
}) {
  const cleanName = String(userName || '').trim() || String(uid);
  return {
    uid: String(uid),
    user_name: cleanName,
    coins: Math.max(0, Number(coins) || 0),
    threshold: milestone.threshold,
    reward_code: milestone.rewardCode,
    reward_label_ar: milestone.rewardLabelAr,
    reward_label_en: milestone.rewardLabelEn,
    title_ar: `وصول ${cleanName} إلى ${milestone.threshold} عملة ذهبية`,
    body_ar: `أصبح رصيد العميل ${coins} عملة ذهبية — مؤهل لـ ${milestone.rewardLabelAr}.`,
    title_en: `${cleanName} reached ${milestone.threshold} Gold Coins`,
    body_en: `User now has ${coins} Gold Coins — eligible for ${milestone.rewardLabelEn}.`,
    route: `/admin/users/${uid}`,
    acknowledged: false,
    created_at: nowTs,
  };
}

module.exports = {
  COIN_MILESTONE_THRESHOLDS,
  detectNewlyCrossedCoinMilestones,
  coinMilestoneAlertDocId,
  buildCoinMilestoneAlertDoc,
};
