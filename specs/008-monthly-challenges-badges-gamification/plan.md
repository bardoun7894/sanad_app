# Implementation Plan: Spec 008 — Monthly Challenges, 10-Hour Verification & Badge System

**Branch:** `feat/2026-12-update-redesign` | **Date:** 2026-11-30 | **Priority:** P1 — Big Update #1 (Weeks 1–2)
**Specs:** [`spec.md`](./spec.md) · [`monthly-gamification-plan.md`](./monthly-gamification-plan.md) · [`SOUND-AND-MOTION.md`](../012-soft-glass-ui-redesign/SOUND-AND-MOTION.md)

---

## 1. Architecture & Single Source of Truth

Sanad currently splits streak/challenge state across `lib/features/engagement/` (`challenge_provider.dart`, `streak_provider.dart`) and `lib/features/gamification/` (`gamification_repository.dart`), which causes Home and Profile to disagree and permits client-side instant completions.

Spec 008 introduces ONE **server-authoritative gamification ledger** powered by Node.js 22 Cloud Functions (`functions/lib/monthlyGamification.js` + exports in `functions/index.js`), read by a unified Riverpod provider (`monthlyGamificationProvider`) consumed by Home, Profile, Badge Cabinet, and Community avatar rings.

---

## 2. Backend Design (`functions/` + `firestore.rules` + `firestore.indexes.json`)

### A. Pure Logic Module: `functions/lib/monthlyGamification.js`
Isolate pure, unit-testable functions (matching existing `functions/lib/` pattern):
1. `getDaysInMonth(monthKey)` — exact leap-year aware count (`28`, `29`, `30`, `31`).
2. `computeBadgeTier(completedDays, totalDaysInMonth)`:
   - `ratio = completedDays / totalDaysInMonth`
   - `completedDays >= totalDaysInMonth` → `'gold'` (`100%`)
   - `ratio >= 0.66` → `'silver'` (`66%` to `< 100%`)
   - `ratio >= 0.50` → `'bronze'` (`50%` to `< 66%`)
   - `< 0.50` → `null` (no badge awarded)
3. `evaluateCompletionWindow(startedAtMs, serverNowMs)`:
   - Reject if `serverNowMs < startedAtMs + 10 * 3600 * 1000` (`failed-precondition`, returns `remainingSeconds`).
   - Reject if `serverNowMs > startedAtMs + 24 * 3600 * 1000` (`deadline-exceeded`, expired window).
   - Otherwise valid; credits the `date_key` of `started_at` in the user's IANA timezone.
4. `computeNextStreak(lastDateKey, newDateKey, currentStreak, longestStreak)` — idempotent calendar-day delta calculation.
5. `resolveChallengeForDate(dateKey, activeChallenges)` — prefers exact `scheduled_date == dateKey`, falls back to deterministic `dayOfMonth` mapping (`order == day` or `(day - 1) % activeChallenges.length`).

### B. Cloud Functions Exports (`functions/index.js`)
1. `startDailyChallenge` (`onCall`):
   - Validates `context.auth.uid`, reads user timezone (default `'Africa/Khartoum'`), resolves today's challenge.
   - Creates `users/{uid}/monthly_challenge_logs/{YYYY-MM-DD}` via transaction if absent (`status: 'started'`, `started_at: serverTimestamp()`, `unlock_at: Timestamp(now + 10h)`, `ready_notified: false`).
   - Idempotent: if already started/completed today, returns existing log.
2. `completeDailyChallenge` (`onCall`):
   - Runs Firestore transaction checking `evaluateCompletionWindow(log.started_at, Date.now())`.
   - Marks log `status: 'completed'`, `completed_at: serverTimestamp()`.
   - Recomputes `current_month_completed` cleanly, updates `users/{uid}/gamification/summary` atomically, and mirrors `current_streak` for legacy widgets if needed.
3. `equipMonthlyBadge` (`onCall`):
   - Verifies ownership of `users/{uid}/monthly_badges/{monthKey}` (or `monthKey == null` to clear).
   - Updates `users/{uid}/gamification/summary.equipped_badge` AND lightweight mirror `users/{uid}.equipped_badge_tier` (used by Community post/comment avatar rings).
4. `markBadgeCelebrated` (`onCall`):
   - Sets `users/{uid}/monthly_badges/{monthKey}.celebrated_at = serverTimestamp()`.
5. `evaluateMonthlyBadges` (Scheduled hourly on days 1–2 of month):
   - Iterates active users whose local clock has crossed `00:00` on Day 1 of the new month and have no `monthly_badges/{closingMonthKey}` marker.
   - Evaluates tier, writes immutable badge doc (or `evaluated_months` marker if `< 50%` so it never re-evaluates), auto-equips earned tier without ever stripping an earlier badge when `< 50%`, and creates a top-level `notifications/{id}` doc + FCM push (`route: '/badges'`).
6. `sendChallengeReadyNotifications` (Scheduled every 15 min):
   - Collection-group query on `monthly_challenge_logs` where `status == 'started' && ready_notified == false && unlock_at <= now`.
   - Respects quiet hours (`22:00–08:00` local) and user `daily_reminders_enabled`, sends calm FCM copy, sets `ready_notified: true`.

### C. Firestore Rules & Indexes
- **`firestore.rules`:**
  - `users/{userId}/monthly_challenge_logs/{dateKey}`: `allow read: if isOwner(userId) || isAdmin(); allow write: if false;`
  - `users/{userId}/monthly_badges/{monthKey}`: `allow read: if isOwner(userId) || isAdmin(); allow write: if false;`
  - `users/{userId}/gamification/{docId}`: `allow read: if isOwner(userId) || isAdmin(); allow write: if false;`
  - On `users/{userId}` update rule: forbid non-admin clients from modifying `equipped_badge_tier`.
- **`firestore.indexes.json`:**
  - Collection-group composite index on `monthly_challenge_logs`: `(status ASC, ready_notified ASC, unlock_at ASC)`.

### D. 31-Day Bilingual Challenge Seeder
- Script `functions/scripts/seed_monthly_challenges.js` (idempotent by `day_index` 1–31) seeding all 31 AR/EN challenges from [`monthly-gamification-plan.md`](./monthly-gamification-plan.md) into `daily_challenges/{docId}` with `week_arc`, `title`, `title_en`, `description`, `description_en`, `order`, `is_active: true`.
- Update `lib/features/admin/screens/cms/challenges_management_screen.dart` to expose `scheduled_date`, `week_arc`, and `order` editing.

---

## 3. Mobile Design (`lib/features/gamification/` + `home/` + `profile/`)

1. **Models (`lib/features/gamification/models/`):**
   - `monthly_challenge_log.dart`, `monthly_badge.dart`, `gamification_summary.dart` (immutable, null-safe, with `remainingUnlockDuration` helper).
2. **Repository & Provider (`lib/features/gamification/`):**
   - `monthly_gamification_repository.dart`: Firestore streams for `gamification/summary`, current month's `monthly_challenge_logs`, and `monthly_badges` + `FirebaseFunctions` callable wrappers.
   - `monthly_gamification_provider.dart`: Unified Riverpod provider replacing split streak reads in `home_screen.dart` and `profile_screen.dart`.
3. **UI Components (Strict Zero-Emoji, Soft-Glass + `SanadSoundService` + `SanadMotion`):**
   - `lib/features/gamification/widgets/badge_avatar_frame.dart`: Soft-Glass Gold/Silver/Bronze ring + 4.5s specular sheen (`M6`) + bespoke SVG vector medal clasp (`assets/icons/soft_glass/crest_*.svg`). Reusable in Profile, Home header, and non-anonymous Community posts.
   - `lib/features/home/widgets/daily_challenge_card.dart`: Upgraded with 3 states (`Start` → `10h Radial Countdown M5` → `Mark Complete + Checkmark Draw-In M8`), live 1-second ticker synchronized to server `unlock_at`, and calm Acoustic cues (`tap`, `unlock`, `complete`).
   - `lib/features/gamification/screens/badge_cabinet_screen.dart` (route `/badges`, wired in `lib/routes/app_routes.dart` & `user_router.dart` & `notification_routing.dart`):
     - Equipped hero banner with live tier preview.
     - Current month progress bar (`<bdi>24/30</bdi> يوماً`) + 30/31-day calendar arc grid showing completed, today, and milestone markers (`15`/`20`/`30`).
     - 3 bespoke vector crest cards (Gold/Silver/Bronze) + historical monthly badge archive with 1-tap `equipMonthlyBadge`.
   - `lib/features/gamification/widgets/monthly_celebration_modal.dart`: Auto-opens once on app foreground when any earned badge has `celebrated_at == null`; features rotating golden halo + rising motes (`M10`), `celebrate` chime, `تعليق الشارة بالبروفايل`, and `مشاركة الإنجاز`.
   - `lib/features/gamification/services/badge_share_service.dart`: Captures a clean offscreen `RepaintBoundary` PNG celebration card (respecting `isAppleCoachingBuild` — `"Sanad"` on iOS, zero private medical info) and opens `share_plus`.

---

## 4. Verification & Test Plan

| Layer | Test Target | Key Assertions |
|---|---|---|
| Node Unit | `functions/test/monthlyGamification.test.js` | 28/29/30/31-day tier math (`100%`/`66%`/`50%`/`<50%`); 9h59m rejected; 10h00m accepted; 24h01m expired; leap-year Feb 29; idempotent streak update. |
| Firestore Rules | `functions/test/gamificationRules.test.js` | Client direct writes to `monthly_challenge_logs`, `monthly_badges`, `gamification/summary`, and `users.equipped_badge_tier` all DENIED; owner reads ALLOWED. |
| Flutter Unit | `test/features/gamification/monthly_gamification_test.dart` | Model parsing, Arabic CLDR plural formatting (`يوم واحد` / `يومان` / `3 أيام` / `15 يوماً`), BiDi ratio formatting, iOS `CoachingWording` compliance. |
| Flutter Widget | `test/features/gamification/badge_cabinet_widget_test.dart` | Countdown lock state, unlock transition, zero emojis, `disableAnimations` safe rendering, modal dismiss marks celebrated. |
