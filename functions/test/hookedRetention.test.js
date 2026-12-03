'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  shouldDeliverPush,
  extractUserFcmTokens,
  parseReminderHour,
  shouldSendMorningChallenge,
  buildMorningChallengeCopy,
  evaluateComebackStage,
  buildComebackCopy,
} = require('../lib/hookedRetention');

const BANNED_PATTERN =
  /don't lose|missed yesterday|falling behind|only \d+ (spots?|left|hours?)|act now|limited time|are you sure|you'll lose|come so far|لا تخسر|لا تفوّت|لا تفوت|ستخسر|في خطر|فوراً|!/i;

test('shouldDeliverPush enforces notifications_enabled and daily_reminders opt-outs', () => {
  assert.equal(shouldDeliverPush({}, 'challenge_ready'), true);
  assert.equal(
    shouldDeliverPush({ notifications_enabled: false }, 'challenge_ready'),
    false
  );
  assert.equal(
    shouldDeliverPush({ notifications_enabled: false }, 'community_comment'),
    false
  );
  assert.equal(
    shouldDeliverPush({ notifications_enabled: true, daily_reminders: false }, 'challenge_ready'),
    false
  );
  assert.equal(
    shouldDeliverPush({ notifications_enabled: true, daily_reminders: false }, 'morning_challenge'),
    false
  );
  // Community notifications still deliver if only daily_reminders is disabled.
  assert.equal(
    shouldDeliverPush({ notifications_enabled: true, daily_reminders: false }, 'community_comment'),
    true
  );
  // Crisis/incoming call always deliver even if general notifications are muted.
  assert.equal(
    shouldDeliverPush({ notifications_enabled: false }, 'emergency'),
    true
  );
  assert.equal(
    shouldDeliverPush({ notifications_enabled: false }, 'incoming_call'),
    true
  );
});

test('extractUserFcmTokens merges canonical user_fcm_tokens array and legacy fcm_token without duplicates', () => {
  const tokens = extractUserFcmTokens(
    {
      tokens: [
        { token: 'tok-a' },
        { token: 'tok-b' },
        { token: '' },
        { token: 'tok-a' },
      ],
    },
    { fcm_token: 'tok-legacy' }
  );
  assert.deepEqual(tokens, ['tok-a', 'tok-b', 'tok-legacy']);

  assert.deepEqual(extractUserFcmTokens(null, { fcm_token: 'only-legacy' }), [
    'only-legacy',
  ]);
  assert.deepEqual(extractUserFcmTokens(null, null), []);
});

test('parseReminderHour parses valid HH:MM and defaults safely to 9', () => {
  assert.equal(parseReminderHour('08:30'), 8);
  assert.equal(parseReminderHour('19:00'), 19);
  assert.equal(parseReminderHour('invalid'), 9);
  assert.equal(parseReminderHour(null), 9);
});

test('shouldSendMorningChallenge respects reminder_time, quiet hours, dedupe, opt-out, and existing log', () => {
  const baseUser = {
    notifications_enabled: true,
    daily_reminders: true,
    reminder_time: '09:00',
  };

  assert.equal(
    shouldSendMorningChallenge({
      userData: baseUser,
      localHour: 9,
      todayKey: '2026-12-03',
      hasTodayLog: false,
    }),
    true
  );

  // Wrong hour
  assert.equal(
    shouldSendMorningChallenge({
      userData: baseUser,
      localHour: 11,
      todayKey: '2026-12-03',
      hasTodayLog: false,
    }),
    false
  );

  // Already started/completed today
  assert.equal(
    shouldSendMorningChallenge({
      userData: baseUser,
      localHour: 9,
      todayKey: '2026-12-03',
      hasTodayLog: true,
    }),
    false
  );

  // Already sent morning push today
  assert.equal(
    shouldSendMorningChallenge({
      userData: { ...baseUser, last_morning_challenge_date: '2026-12-03' },
      localHour: 9,
      todayKey: '2026-12-03',
      hasTodayLog: false,
    }),
    false
  );

  // Quiet hours
  assert.equal(
    shouldSendMorningChallenge({
      userData: { ...baseUser, reminder_time: '23:00' },
      localHour: 23,
      todayKey: '2026-12-03',
      hasTodayLog: false,
    }),
    false
  );

  // Opted out
  assert.equal(
    shouldSendMorningChallenge({
      userData: { ...baseUser, daily_reminders: false },
      localHour: 9,
      todayKey: '2026-12-03',
      hasTodayLog: false,
    }),
    false
  );
});

test('evaluateComebackStage follows ethical D3 silent -> D7 gentle -> D14 article -> D30 stop ladder', () => {
  const optedIn = { notifications_enabled: true };

  // D0-D6 silent
  assert.equal(evaluateComebackStage({ daysInactive: 3, lastStageSent: null, userData: optedIn }), null);
  assert.equal(evaluateComebackStage({ daysInactive: 6, lastStageSent: null, userData: optedIn }), null);

  // D7 gentle
  assert.equal(evaluateComebackStage({ daysInactive: 7, lastStageSent: null, userData: optedIn }), 'd7');
  assert.equal(evaluateComebackStage({ daysInactive: 10, lastStageSent: 'd7', userData: optedIn }), null);

  // D14 calm article
  assert.equal(evaluateComebackStage({ daysInactive: 14, lastStageSent: 'd7', userData: optedIn }), 'd14');
  assert.equal(evaluateComebackStage({ daysInactive: 20, lastStageSent: 'd14', userData: optedIn }), null);

  // D30+ hard stop (zero guilt spam)
  assert.equal(evaluateComebackStage({ daysInactive: 30, lastStageSent: null, userData: optedIn }), null);
  assert.equal(evaluateComebackStage({ daysInactive: 90, lastStageSent: 'd7', userData: optedIn }), null);

  // Opt-out respected
  assert.equal(
    evaluateComebackStage({ daysInactive: 7, lastStageSent: null, userData: { notifications_enabled: false } }),
    null
  );
});

test('Hooked generated push copy passes §9 voice rules (<=12 words, no exclamation marks, no banned patterns)', () => {
  const samples = [
    buildMorningChallengeCopy(),
    buildComebackCopy('d7'),
    buildComebackCopy('d14'),
  ];

  for (const s of samples) {
    for (const text of [s.title, s.title_en, s.body, s.body_en]) {
      assert.equal(BANNED_PATTERN.test(text), false, `Banned pattern in: ${text}`);
      const wordCount = text.trim().split(/\s+/).length;
      assert.ok(wordCount <= 12, `Push copy exceeds 12 words (${wordCount}): ${text}`);
    }
    assert.ok(s.action_route.startsWith('/'));
  }
});
