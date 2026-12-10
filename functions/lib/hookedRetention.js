'use strict';

/**
 * Pure behavioral retention & opt-out helpers implementing the Hooked ethical
 * guardrails (audit: ai-knowledge-base/raw/hooked/2026-12-03-sanad-full-loop-and-conversion.md).
 *
 * All copy follows Hooked §9 voice rules:
 * - Calm, supportive, second-person present tense
 * - <= 12 words for push notifications
 * - Zero exclamation marks, zero shame, zero fake urgency, zero raw emojis
 */

const { isWithinQuietHours } = require('./monthlyGamification');

const CRITICAL_ALWAYS_DELIVER_TYPES = new Set([
  'crisis',
  'emergency',
  'incoming_call',
  'call',
]);

const DAILY_REMINDER_TYPES = new Set([
  'challenge_ready',
  'morning_challenge',
  'daily_challenge',
]);

const MOOD_REMINDER_TYPES = new Set([
  'mood_reminder',
]);

/**
 * Returns true if the user's Firestore notification preferences allow sending
 * an FCM push for the given notification `type`.
 *
 * Defaults to true when preference fields are absent (backward compatible with
 * legacy user docs created before settings were added).
 */
function shouldDeliverPush(userData, notificationType) {
  const type = String(notificationType || 'general').trim().toLowerCase();
  if (CRITICAL_ALWAYS_DELIVER_TYPES.has(type)) {
    return true;
  }

  const data = userData || {};
  if (data.notifications_enabled === false) {
    return false;
  }

  if (DAILY_REMINDER_TYPES.has(type) && data.daily_reminders === false) {
    return false;
  }

  if (MOOD_REMINDER_TYPES.has(type) && data.mood_reminders === false) {
    return false;
  }

  return true;
}

/**
 * Extracts all valid unique FCM registration tokens for a user, checking the
 * canonical `user_fcm_tokens/{uid}.tokens[]` structure first and falling back
 * to legacy `users/{uid}.fcm_token`.
 */
function extractUserFcmTokens(tokenDocData, userDocData) {
  const tokens = new Set();

  if (tokenDocData && Array.isArray(tokenDocData.tokens)) {
    for (const entry of tokenDocData.tokens) {
      const tok = typeof entry === 'string' ? entry : entry && entry.token;
      if (tok && typeof tok === 'string' && tok.trim().length > 0) {
        tokens.add(tok.trim());
      }
    }
  }

  if (
    userDocData &&
    typeof userDocData.fcm_token === 'string' &&
    userDocData.fcm_token.trim().length > 0
  ) {
    tokens.add(userDocData.fcm_token.trim());
  }

  return Array.from(tokens);
}

/**
 * Parses a `"HH:MM"` reminder time string into a 0..23 hour integer.
 * Falls back to 9 (09:00 local) if invalid or missing.
 */
function parseReminderHour(reminderTime) {
  if (typeof reminderTime !== 'string') return 9;
  const match = reminderTime.trim().match(/^(\d{1,2}):(\d{2})$/);
  if (!match) return 9;
  const hour = Number(match[1]);
  if (!Number.isInteger(hour) || hour < 0 || hour > 23) return 9;
  return hour;
}

/**
 * Determines whether a user should receive today's gentle morning challenge
 * anchor notification during the current local hour.
 */
function shouldSendMorningChallenge({
  userData,
  localHour,
  todayKey,
  hasTodayLog,
}) {
  if (!shouldDeliverPush(userData, 'morning_challenge')) return false;
  if (isWithinQuietHours(localHour)) return false;
  if (hasTodayLog) return false;

  const data = userData || {};
  if (data.last_morning_challenge_date === todayKey) return false;

  const preferredHour = parseReminderHour(data.reminder_time);
  return localHour === preferredHour;
}

function buildMorningChallengeCopy() {
  return {
    title: 'تحدّي اليوم جاهز',
    title_en: "Today's challenge is ready",
    body: 'خطوة هادئة لبدء يومك عندما تكون مستعداً.',
    body_en: 'One calm step to begin whenever you are ready.',
    type: 'morning_challenge',
    action_route: '/',
    route: '/',
  };
}

/**
 * Evaluates the ethical Hooked comeback ladder:
 * - D0..D6: silent (respect natural rest)
 * - D7..D13: gentle challenge invite ('d7')
 * - D14..D29: different angle — calm article/reading ('d14')
 * - D30+: hard stop (zero guilt spam)
 */
function evaluateComebackStage({
  daysInactive,
  lastStageSent,
  userData,
}) {
  if (!shouldDeliverPush(userData, 'comeback')) return null;
  if (!Number.isFinite(daysInactive) || daysInactive < 7 || daysInactive >= 30) {
    return null;
  }

  if (daysInactive >= 14) {
    if (lastStageSent === 'd14') return null;
    return 'd14';
  }

  if (lastStageSent === 'd7' || lastStageSent === 'd14') return null;
  return 'd7';
}

function buildComebackCopy(stage) {
  if (stage === 'd14') {
    return {
      title: 'قراءة هادئة لدقيقتين',
      title_en: 'A two-minute calm read',
      body: 'مقال قصير لاستعادة الهدوء متى أردت.',
      body_en: 'A short article for steadier focus whenever you like.',
      type: 'comeback_d14',
      action_route: '/blog',
      route: '/blog',
    };
  }
  return {
    title: 'مساحتك الهادئة بانتظارك',
    title_en: 'Your calm space is here',
    body: 'خطوة صغيرة تكفي اليوم متى كنت مستعداً.',
    body_en: 'One small step is here whenever you feel ready.',
    type: 'comeback_d7',
    action_route: '/',
    route: '/',
  };
}

module.exports = {
  CRITICAL_ALWAYS_DELIVER_TYPES,
  DAILY_REMINDER_TYPES,
  MOOD_REMINDER_TYPES,
  shouldDeliverPush,
  extractUserFcmTokens,
  parseReminderHour,
  shouldSendMorningChallenge,
  buildMorningChallengeCopy,
  evaluateComebackStage,
  buildComebackCopy,
};
