'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  TEN_HOURS_MS,
  TWENTY_FOUR_HOURS_MS,
  getDaysInMonth,
  computeBadgeTier,
  evaluateCompletionWindow,
  resolveLockMs,
  computeNextStreak,
  isWithinQuietHours,
  getPreviousYearMonth,
} = require('../lib/monthlyGamification');

test('getDaysInMonth handles 28, 29 (leap), 30, and 31 day months', () => {
  assert.equal(getDaysInMonth('2026-02'), 28);
  assert.equal(getDaysInMonth('2028-02'), 29);
  assert.equal(getDaysInMonth('2026-04'), 30);
  assert.equal(getDaysInMonth('2026-12'), 31);
});

test('computeBadgeTier enforces exact 100% / 66% / 50% thresholds across month lengths', () => {
  // 30-day month
  assert.equal(computeBadgeTier(30, 30).tier, 'gold');
  assert.equal(computeBadgeTier(29, 30).tier, 'silver');
  assert.equal(computeBadgeTier(20, 30).tier, 'silver'); // 66.7%
  assert.equal(computeBadgeTier(19, 30).tier, 'bronze'); // 63.3%
  assert.equal(computeBadgeTier(15, 30).tier, 'bronze'); // 50.0%
  assert.equal(computeBadgeTier(14, 30).tier, null); // 46.7%

  // 31-day month
  assert.equal(computeBadgeTier(31, 31).tier, 'gold');
  assert.equal(computeBadgeTier(21, 31).tier, 'silver'); // 67.7%
  assert.equal(computeBadgeTier(20, 31).tier, 'bronze'); // 64.5%
  assert.equal(computeBadgeTier(16, 31).tier, 'bronze'); // 51.6%
  assert.equal(computeBadgeTier(15, 31).tier, null); // 48.4%

  // 28-day Feb
  assert.equal(computeBadgeTier(28, 28).tier, 'gold');
  assert.equal(computeBadgeTier(19, 28).tier, 'silver'); // 67.9%
  assert.equal(computeBadgeTier(14, 28).tier, 'bronze'); // 50.0%
  assert.equal(computeBadgeTier(13, 28).tier, null);
});

test('evaluateCompletionWindow blocks clock-tamper <10h, allows 10h..24h, expires >24h', () => {
  const start = Date.UTC(2026, 11, 1, 8, 0, 0);

  // Immediately after starting -> locked
  const tooEarly = evaluateCompletionWindow({ startedAtMs: start, nowMs: start + 1000 });
  assert.equal(tooEarly.ok, false);
  assert.equal(tooEarly.reason, 'locked_10h');
  assert.equal(tooEarly.remainingMs, TEN_HOURS_MS - 1000);

  // 9h 59m 59s -> still locked
  const almostThere = evaluateCompletionWindow({
    startedAtMs: start,
    nowMs: start + TEN_HOURS_MS - 1000,
  });
  assert.equal(almostThere.ok, false);
  assert.equal(almostThere.reason, 'locked_10h');

  // Exactly 10h -> unlocked
  const exact = evaluateCompletionWindow({ startedAtMs: start, nowMs: start + TEN_HOURS_MS });
  assert.equal(exact.ok, true);
  assert.equal(exact.reason, 'eligible');

  // Cross-midnight grace (e.g. started 20:00, completed 12h later at 08:00 next day) -> allowed
  const crossMidnight = evaluateCompletionWindow({
    startedAtMs: start,
    nowMs: start + 12 * 60 * 60 * 1000,
  });
  assert.equal(crossMidnight.ok, true);

  // After 24h -> expired
  const expired = evaluateCompletionWindow({
    startedAtMs: start,
    nowMs: start + TWENTY_FOUR_HOURS_MS + 1000,
  });
  assert.equal(expired.ok, false);
  assert.equal(expired.reason, 'expired_24h');
});

test('computeNextStreak is idempotent same-day, increments consecutive, resets on gap', () => {
  const first = computeNextStreak({
    lastCompletedDate: null,
    todayDate: '2026-12-01',
    currentStreak: 0,
    longestStreak: 0,
  });
  assert.equal(first.currentStreak, 1);
  assert.equal(first.longestStreak, 1);

  const dup = computeNextStreak({
    lastCompletedDate: '2026-12-01',
    todayDate: '2026-12-01',
    currentStreak: 1,
    longestStreak: 5,
  });
  assert.equal(dup.currentStreak, 1);
  assert.equal(dup.changed, false);

  const nextDay = computeNextStreak({
    lastCompletedDate: '2026-12-01',
    todayDate: '2026-12-02',
    currentStreak: 5,
    longestStreak: 5,
  });
  assert.equal(nextDay.currentStreak, 6);
  assert.equal(nextDay.longestStreak, 6);

  const afterGap = computeNextStreak({
    lastCompletedDate: '2026-12-02',
    todayDate: '2026-12-05',
    currentStreak: 6,
    longestStreak: 6,
  });
  assert.equal(afterGap.currentStreak, 1);
  assert.equal(afterGap.longestStreak, 6);
});

test('quiet hours and previous month helpers work accurately', () => {
  assert.equal(isWithinQuietHours(23), true);
  assert.equal(isWithinQuietHours(2), true);
  assert.equal(isWithinQuietHours(8), false);
  assert.equal(isWithinQuietHours(21), false);
  assert.equal(getPreviousYearMonth('2026-01'), '2025-12');
  assert.equal(getPreviousYearMonth('2026-12'), '2026-11');
});

test('resolveLockMs follows dashboard duration_minutes with 10h fallback and 23h cap', () => {
  assert.equal(resolveLockMs(60), 60 * 60 * 1000);
  assert.equal(resolveLockMs('15'), 15 * 60 * 1000);
  assert.equal(resolveLockMs(0), TEN_HOURS_MS);
  assert.equal(resolveLockMs(null), TEN_HOURS_MS);
  assert.equal(resolveLockMs('abc'), TEN_HOURS_MS);
  assert.equal(resolveLockMs(5000), 23 * 60 * 60 * 1000);
});

test('evaluateCompletionWindow honours a custom lockMs', () => {
  const start = Date.UTC(2026, 11, 7, 8, 0, 0);
  const lockMs = resolveLockMs(60);
  const early = evaluateCompletionWindow({ startedAtMs: start, nowMs: start + 59 * 60000, lockMs });
  assert.equal(early.ok, false);
  assert.equal(early.reason, 'locked_10h');
  assert.equal(early.remainingMs, 60000);
  assert.equal(early.unlockAtMs, start + lockMs);
  const ready = evaluateCompletionWindow({ startedAtMs: start, nowMs: start + lockMs, lockMs });
  assert.equal(ready.ok, true);
});
