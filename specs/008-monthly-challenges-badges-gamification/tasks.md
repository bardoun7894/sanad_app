# Tasks: Spec 008 — Monthly Challenges, 10-Hour Verification & Badge System

**Branch:** `feat/2026-12-update-redesign` | **Target:** Weeks 1–2 (P1 — Big Update #1)
**Plan:** [`plan.md`](./plan.md) | **31-Day Calendar:** [`monthly-gamification-plan.md`](./monthly-gamification-plan.md)

---

## Phase 1: Backend Ledger, Cloud Functions & Security Rules

- [ ] **T008-1** Create `functions/lib/monthlyGamification.js` implementing `getDaysInMonth`, `computeBadgeTier`, `evaluateCompletionWindow` (10h lock / 24h expiry), `computeNextStreak`, and `resolveChallengeForDate`.
- [ ] **T008-2** Write comprehensive unit tests in `functions/test/monthlyGamification.test.js` covering 28/29/30/31-day thresholds, clock-tamper rejection (<10h), cross-midnight 24h grace window, and streak idempotency.
- [ ] **T008-3** Export `startDailyChallenge`, `completeDailyChallenge`, `equipMonthlyBadge`, and `markBadgeCelebrated` callables in `functions/index.js`.
- [ ] **T008-4** Export scheduled functions `evaluateMonthlyBadges` (timezone-aware month-end auto-award + auto-equip + gentle FCM) and `sendChallengeReadyNotifications` (10h-ready push respecting 22:00–08:00 quiet hours) in `functions/index.js`.
- [ ] **T008-5** Lock `monthly_challenge_logs`, `monthly_badges`, `gamification/summary`, and `users.equipped_badge_tier` in `firestore.rules`; add collection-group index in `firestore.indexes.json`; write rules tests in `functions/test/gamificationRules.test.js`.
- [ ] **T008-6** Create idempotent 31-day AR/EN seeder `functions/scripts/seed_monthly_challenges.js` from [`monthly-gamification-plan.md`](./monthly-gamification-plan.md) and update `lib/features/admin/screens/cms/challenges_management_screen.dart` to support `scheduled_date`, `week_arc`, and `order`.

## Phase 2: Mobile Data Layer & Unified Streak Source

- [ ] **T008-7** Add immutable models (`monthly_challenge_log.dart`, `monthly_badge.dart`, `gamification_summary.dart`) under `lib/features/gamification/models/`.
- [ ] **T008-8** Create `monthly_gamification_repository.dart` and `monthly_gamification_provider.dart` streaming `gamification/summary`, current-month logs, and badge archive, plus callable invocations.
- [ ] **T008-9** Migrate Home (`greeting_header.dart` / `progress_insights_row.dart`) and Profile (`profile_screen.dart` 4-stat bar) to read `monthlyGamificationProvider` as the single source of truth (eliminating Home vs Profile streak mismatch).

## Phase 3: Bespoke Vector Assets, Avatar Frames & 10-Hour Challenge Card

- [ ] **T008-10** Create zero-emoji bespoke SVG vector crests under `assets/icons/soft_glass/` (`crest_gold.svg`, `crest_silver.svg`, `crest_bronze.svg`, `clasp_gold.svg`, `clasp_silver.svg`, `clasp_bronze.svg`).
- [ ] **T008-11** Build `lib/features/gamification/widgets/badge_avatar_frame.dart` (Soft-Glass metallic ring, 4.5s specular sheen honoring `disableAnimations`, vector medal clasp) and wire into Profile header, Home header, and non-anonymous Community posts.
- [ ] **T008-12** Upgrade `lib/features/home/widgets/daily_challenge_card.dart` with server-synced 10-hour radial progress ring (`M5`), SVG checkmark draw-in (`M8`), calm acoustics (`tap`, `unlock`, `complete`), and clear Arabic/English lock tooltip.

## Phase 4: Badge Cabinet, Day-1 Celebration Modal & Share Card

- [ ] **T008-13** Build `lib/features/gamification/screens/badge_cabinet_screen.dart` (Soft-Glass hero, BiDi progress bar, interactive 28–31 day monthly arc grid, 3 tier crests, historical archive with manual equip) and register `/badges` in `app_routes.dart`, `user_router.dart`, and `notification_routing.dart`.
- [ ] **T008-14** Add prominent `بيانات التحديات والشارات` / `خزينة الأوسمة` entry card in `lib/features/profile/profile_screen.dart`.
- [ ] **T008-15** Build `lib/features/gamification/widgets/monthly_celebration_modal.dart` (rotating golden halo + rising light motes `M10`, `celebrate` cue, 1-tap equip, `markBadgeCelebrated` on dismiss) and hook trigger on app startup/resume.
- [ ] **T008-16** Implement `lib/features/gamification/services/badge_share_service.dart` (branded PNG capture via `RepaintBoundary` + `share_plus`, zero private info, iOS `CoachingWording` compliant).
- [ ] **T008-17** Add AR/EN/FR localization strings (with authentic CLDR Arabic plurals) in `lib/core/l10n/app_strings*.dart` and iOS rules in `coaching_wording.dart`.

## Phase 5: Verification Gate

- [ ] **T008-18** Write Flutter unit + widget tests (`test/features/gamification/`) and run `node --test functions/test/monthlyGamification.test.js`, `flutter test test/features/gamification/`, and `flutter analyze`.
