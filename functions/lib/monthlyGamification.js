'use strict';

const TEN_HOURS_MS = 10 * 60 * 60 * 1000;
const TWENTY_FOUR_HOURS_MS = 24 * 60 * 60 * 1000;

/**
 * Returns the exact number of calendar days (28, 29, 30, or 31) for a
 * `YYYY-MM` string (handles leap years accurately).
 */
function getDaysInMonth(yearMonth) {
  const m = /^(\d{4})-(\d{2})$/.exec(String(yearMonth || ''));
  if (!m) {
    throw new Error(`Invalid yearMonth format: ${yearMonth}`);
  }
  const year = Number(m[1]);
  const month = Number(m[2]); // 1..12
  if (month < 1 || month > 12) {
    throw new Error(`Invalid month number in yearMonth: ${yearMonth}`);
  }
  return new Date(Date.UTC(year, month, 0)).getUTCDate();
}

/**
 * Computes the monthly badge tier per client PDF:
 *   - 100% (completedDays >= totalDays): 'gold' (بطل الشهر / Gold Master)
 *   - 66% to <100%:                      'silver' (الملتزم النفسي / Silver Achiever)
 *   - 50% to <66%:                       'bronze' (خطوة السند / Bronze Progress)
 *   - <50%:                              null (no badge)
 */
function computeBadgeTier(completedDays, totalDays) {
  const done = Math.max(0, Math.floor(Number(completedDays) || 0));
  const total = Math.max(1, Math.floor(Number(totalDays) || 30));
  const pct = (done / total) * 100;

  let tier = null;
  if (done >= total) {
    tier = 'gold';
  } else if (pct >= 66) {
    tier = 'silver';
  } else if (pct >= 50) {
    tier = 'bronze';
  }

  return {
    tier,
    completedDays: Math.min(done, total),
    totalDays: total,
    completionPct: Math.min(100, Math.round(pct * 10) / 10),
  };
}

/**
 * Completion lock length in ms for a challenge, driven by the admin
 * dashboard's `duration_minutes`. Falls back to 10 hours when unset, and is
 * capped at 23 hours so it always opens inside the 24-hour window.
 */
function resolveLockMs(durationMinutes) {
  const minutes = Number(durationMinutes);
  if (!Number.isFinite(minutes) || minutes <= 0) return TEN_HOURS_MS;
  return Math.min(Math.round(minutes * 60 * 1000), 23 * 60 * 60 * 1000);
}

/**
 * Server-authoritative verification gate + 24-hour completion grace window.
 * Rejects clock-tampering attempts where elapsed server time < lockMs.
 */
function evaluateCompletionWindow({ startedAtMs, nowMs, lockMs = TEN_HOURS_MS }) {
  const start = Number(startedAtMs);
  const now = Number(nowMs);
  const lock = Number.isFinite(Number(lockMs)) && Number(lockMs) >= 0
    ? Number(lockMs)
    : TEN_HOURS_MS;
  if (!Number.isFinite(start) || !Number.isFinite(now)) {
    return { ok: false, reason: 'invalid_timestamp', remainingMs: lock };
  }

  const elapsedMs = now - start;
  const unlockAtMs = start + lock;
  const expiresAtMs = start + TWENTY_FOUR_HOURS_MS;

  if (elapsedMs < lock) {
    return {
      ok: false,
      reason: 'locked_10h',
      elapsedMs: Math.max(0, elapsedMs),
      remainingMs: Math.max(0, unlockAtMs - now),
      unlockAtMs,
      expiresAtMs,
    };
  }

  if (elapsedMs > TWENTY_FOUR_HOURS_MS) {
    return {
      ok: false,
      reason: 'expired_24h',
      elapsedMs,
      remainingMs: 0,
      unlockAtMs,
      expiresAtMs,
    };
  }

  return {
    ok: true,
    reason: 'eligible',
    elapsedMs,
    remainingMs: 0,
    unlockAtMs,
    expiresAtMs,
  };
}

/**
 * Parses a `YYYY-MM-DD` UTC date string into an epoch day index.
 */
function dateKeyToDayIndex(dateKey) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(dateKey || ''));
  if (!m) return null;
  const utcMs = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
  return Math.floor(utcMs / (24 * 60 * 60 * 1000));
}

/**
 * Computes next unified streak count (single source of truth for Home & Profile).
 * Idempotent when called again for the same `todayDate`.
 */
function computeNextStreak({
  lastCompletedDate,
  todayDate,
  currentStreak = 0,
  longestStreak = 0,
}) {
  const cur = Math.max(0, Math.floor(Number(currentStreak) || 0));
  const best = Math.max(cur, Math.floor(Number(longestStreak) || 0));

  if (!lastCompletedDate) {
    return {
      currentStreak: 1,
      longestStreak: Math.max(best, 1),
      lastCompletedDate: todayDate,
      changed: true,
    };
  }

  if (lastCompletedDate === todayDate) {
    return {
      currentStreak: cur || 1,
      longestStreak: Math.max(best, cur || 1),
      lastCompletedDate,
      changed: false,
    };
  }

  const prevIdx = dateKeyToDayIndex(lastCompletedDate);
  const todayIdx = dateKeyToDayIndex(todayDate);
  if (prevIdx !== null && todayIdx !== null && todayIdx - prevIdx === 1) {
    const next = cur + 1;
    return {
      currentStreak: next,
      longestStreak: Math.max(best, next),
      lastCompletedDate: todayDate,
      changed: true,
    };
  }

  return {
    currentStreak: 1,
    longestStreak: Math.max(best, 1),
    lastCompletedDate: todayDate,
    changed: true,
  };
}

/**
 * Returns true during calm quiet hours (22:00 - 07:59 local time).
 */
function isWithinQuietHours(localHour) {
  const h = ((Number(localHour) % 24) + 24) % 24;
  return h >= 22 || h < 8;
}

/**
 * Formats a JS Date in UTC (or offset minutes) to `YYYY-MM-DD` and `YYYY-MM`.
 */
function formatLocalDateKeys(date, tzOffsetMinutes = 0) {
  const shifted = new Date(date.getTime() + (Number(tzOffsetMinutes) || 0) * 60000);
  const y = shifted.getUTCFullYear();
  const m = String(shifted.getUTCMonth() + 1).padStart(2, '0');
  const d = String(shifted.getUTCDate()).padStart(2, '0');
  return {
    dateKey: `${y}-${m}-${d}`,
    yearMonth: `${y}-${m}`,
    localHour: shifted.getUTCHours(),
  };
}

/**
 * Given `YYYY-MM`, returns the previous calendar month `YYYY-MM`.
 */
function getPreviousYearMonth(yearMonth) {
  const m = /^(\d{4})-(\d{2})$/.exec(String(yearMonth || ''));
  if (!m) throw new Error(`Invalid yearMonth: ${yearMonth}`);
  let year = Number(m[1]);
  let month = Number(m[2]) - 1;
  if (month < 1) {
    month = 12;
    year -= 1;
  }
  return `${year}-${String(month).padStart(2, '0')}`;
}

/**
 * Badge metadata (Arabic & English) with zero emojis.
 */
function getBadgeMetadata(tier) {
  switch (tier) {
    case 'gold':
      return {
        tier: 'gold',
        titleAr: 'بطل الشهر',
        titleEn: 'Gold Master',
        asset: 'assets/icons/soft_glass/badge_gold.svg',
      };
    case 'silver':
      return {
        tier: 'silver',
        titleAr: 'الملتزم النفسي',
        titleEn: 'Silver Achiever',
        asset: 'assets/icons/soft_glass/badge_silver.svg',
      };
    case 'bronze':
      return {
        tier: 'bronze',
        titleAr: 'خطوة السند',
        titleEn: 'Bronze Progress',
        asset: 'assets/icons/soft_glass/badge_bronze.svg',
      };
    default:
      return null;
  }
}

module.exports = {
  TEN_HOURS_MS,
  TWENTY_FOUR_HOURS_MS,
  getDaysInMonth,
  computeBadgeTier,
  evaluateCompletionWindow,
  resolveLockMs,
  computeNextStreak,
  isWithinQuietHours,
  formatLocalDateKeys,
  getPreviousYearMonth,
  getBadgeMetadata,
};
