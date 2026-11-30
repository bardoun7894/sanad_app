# Feature Specification: Monthly Challenges, 10-Hour Verification & Badge System

**Feature Branch**: `feat/2026-12-update-redesign` (Spec `008`)
**Created**: 2026-11-30
**Status**: Draft — Planned (Priority P1 — Big Update #1, Weeks 1–2)
**Input**: Client PDF Item 1 + Pages 1–4 (`نظام الأوسمة الشهرية وآلية التحقق`), Voice Note `105166`, plus Hooked & Uplevel Gamification Research ([`2026-11-30-sanad-streaks-badges-gamification.md`](../../ai-knowledge-base/raw/hooked/2026-11-30-sanad-streaks-badges-gamification.md)).
**Companion Plans**: Full 31-Day Calendar & Weekly Arcs ([`monthly-gamification-plan.md`](./monthly-gamification-plan.md)) · Sound & Motion System ([`SOUND-AND-MOTION.md`](../012-soft-glass-ui-redesign/SOUND-AND-MOTION.md)).

---

## Overview & Design Goals

Replace Sanad's current single-challenge, instant-tap, dual-store streak system with a **server-authoritative monthly challenge & badge engine** that:
1. Unifies Home and Profile streak/progress metrics onto a single canonical backend source of truth (fixing the current Home `1 يوم` vs Profile `0 أيام` discrepancy).
2. Prevents meaningless tapping via the **10-hour real-world verification timer** (`بدء التحدي` → wait 10h server-verified → `تم الإنجاز`).
3. Automatically evaluates monthly completion at month-end midnight and awards one of 3 tiered badges:
   - **Gold Master Badge (`شارة بطل الشهر`)**: `100%` of month's challenges (e.g., 30/30 or 31/31 days)
   - **Silver Achiever Badge (`شارة الملتزم النفسي`)**: `66%` to `< 100%` (e.g., 20–29 of 30 days)
   - **Bronze Progress Badge (`شارة خطوة السند`)**: `50%` to `< 66%` (e.g., 15–19 of 30 days)
   - **No Badge**: `< 50%`
4. Auto-equips the earned badge as a **Soft Glassmorphic Avatar Frame Overlay + hanging medal icon** on the user's profile, archives all past badges in the **Badge Cabinet (`خزينة الأوسمة` / `بيانات التحديات والشارات`)**, and welcomes eligible users on Day 1 of the new month with a **Glassmorphic Celebration Modal** with 1-tap equip and celebratory image sharing.

---

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Start Today's Challenge & 10-Hour Verified Completion (Priority: P1)

A user opens the Home screen, reads today's daily challenge, and taps **`بدء التحدي`** (`Start Challenge`). The system records a server timestamp (`started_at`) and switches the CTA to a calm live countdown showing remaining time until 10 hours have passed. Once `>= 10 hours` have elapsed (and within a 24-hour window so late-afternoon starters aren't punished by midnight!), **`تم الإنجاز`** (`Mark Complete`) activates. Tapping it verifies eligibility server-side, increments monthly progress & streak, and displays a subtle completion confirmation.

**Independent Test**: Call `startDailyChallenge` → verify button is disabled with live countdown → attempt direct client write or premature callable call (<10h) and confirm server rejects with `failed-precondition` → advance test clock 10h → call `completeDailyChallenge` → confirm monthly counter increments by 1 and streak updates identically on Home and Profile.

**Acceptance Scenarios**:
1. **Given** today's challenge has not been started, **When** user taps `بدء التحدي`, **Then** callable `startDailyChallenge` creates `users/{uid}/monthly_challenge_logs/{YYYY-MM-DD}` with `status: "started"`, `started_at: serverTimestamp()`, and `unlock_at: started_at + 10h`.
2. **Given** `now < unlock_at`, **When** user views the challenge card, **Then** `تم الإنجاز` is disabled, displays remaining `HH:MM`, and tapping/info icon explains: *«يتفعّل زر الإنجاز بعد مرور 10 ساعات من البدء لضمان التطبيق الفعلي»*.
3. **Given** `now >= unlock_at` (and within 24h of `started_at`), **When** user taps `تم الإنجاز`, **Then** callable `completeDailyChallenge` verifies `serverNow - started_at >= 10h`, marks the day `completed` idempotently, updates `users/{uid}/gamification/summary` atomically, and triggers optional 10h-ready push cancellation.
4. **Given** a user tampers with device clock (+12h), **When** calling `completeDailyChallenge`, **Then** Cloud Function rejects using server time (`Date.now()`) and returns exact `remainingSeconds`.

---

### User Story 2 - Automated Month-End Badge Evaluation & Auto-Equip (Priority: P1)

At month-end midnight (scheduled Cloud Function running hourly across user timezone offsets, idempotent per `(uid, YYYY-MM)`), the backend counts completed days in the closing calendar month against total days in that month (`28`/`29`/`30`/`31`), assigns the earned tier (`gold` / `silver` / `bronze` / `none`), writes an immutable badge doc in `users/{uid}/monthly_badges/{YYYY-MM}`, and auto-equips it onto `users/{uid}.equipped_badge`.

**Independent Test**: Seed 3 test users with 30/30, 20/30, 15/30, and 14/30 completed days in a 30-day month → run evaluation job → verify Gold, Silver, Bronze, and None awards respectively, verify `equipped_badge` auto-set for the first 3, and verify re-running the job is a no-op.

**Acceptance Scenarios**:
1. **Given** a 30-day month with `30` completions (`100%`), **When** month-end job runs, **Then** `gold` (`شارة بطل الشهر` / `Gold Master Badge`) is awarded and auto-equipped.
2. **Given** `20` completions in a 30-day month (`66.67%`), **When** job runs, **Then** `silver` (`شارة الملتزم النفسي` / `Silver Achiever Badge`) is awarded and auto-equipped.
3. **Given** `15` completions in a 30-day month (`50.0%`), **When** job runs, **Then** `bronze` (`شارة خطوة السند` / `Bronze Progress Badge`) is awarded and auto-equipped.
4. **Given** `14` completions (`46.67%`), **When** job runs, **Then** NO badge is created for that month and any previously equipped badge remains untouched (never stripped punitively).

---

### User Story 3 - Badge Cabinet (`خزينة الأوسمة` / `بيانات التحديات والشارات`) & Manual Equip (Priority: P1)

Inside the Profile screen, a prominent entry tile (`بيانات التحديات والشارات` / `خزينة الأوسمة`) opens a dedicated bilingual Soft-Glass screen displaying:
- Current month progress card (e.g., `24/30 يوماً — تبقّى 6 أيام للذهبية`, visual progress bar, completion %, completed vs remaining counters, and calendar mini-grid).
- All 3 monthly badge tiers (`خطوة السند 50%+`, `الملتزم النفسي 66%+`, `بطل الشهر 100%`) showing locked/unlocked states.
- Archive list of all previously earned monthly badges (e.g., `يوليو 2026 — بطل الشهر`), where tapping any earned badge lets the user manually equip/pin it onto their profile avatar (or unequip).

**Independent Test**: Open Profile → tap `بيانات التحديات والشارات` → verify current month progress matches Firestore log count → tap a historical Silver badge → confirm Profile avatar frame immediately switches to Silver and persists after reload.

---

### User Story 4 - Day-1 Glassmorphic Celebration Modal & Social Share Card (Priority: P2)

When an eligible user opens the app on or after Day 1 of the new month (with an uncelebrated badge where `celebrated_at == null`), a Soft-Glass Celebration Modal appears with the earned badge art, congrats message, and two buttons:
1. **`تعليق الشارة بالبروفايل`** (`Equip Badge on Profile`) — confirms/pins the glowing soft-glass ring + medal badge onto their avatar.
2. **`مشاركة الإنجاز`** (`Share Achievement`) — renders a high-resolution branded celebratory PNG card (Arabic or English per app locale, zero private health info) and opens the native OS share sheet with Sanad app link.

**Independent Test**: Set `celebrated_at: null` on a user's earned monthly badge → launch app → verify modal appears once → tap Share and confirm PNG image + share text with Sanad link opens system share sheet → relaunch app and confirm modal does NOT reappear.

---

### User Story 5 - Avatar Frame Overlay Across Profile & Community (Priority: P2)

Equipped badges render a refined, non-gaudy Soft Glassmorphic Ring around the user's avatar plus a crisp hanging medal icon (Gold/Silver/Bronze) in:
- Profile header (`ProfileScreen`)
- Home header avatar
- Non-anonymous Community posts/comments (`CommunityScreen`, respecting anonymity when `is_anonymous == true`!)

---

## Data Contract & Architecture (Single Source of Truth)

### Firestore Schema (Server-Written, Client Read-Only)

1. **`daily_challenges/{challengeId}`** (Admin CMS managed — existing collection extended):
   - `title`, `title_en`, `description`, `description_en`, `is_active`, `order`
   - **New:** `scheduled_date` (`"YYYY-MM-DD"`, optional — if set for today, takes priority; otherwise cycles deterministically by day-of-month across active challenges so all 30/31 days always have a fresh challenge!).
2. **`users/{uid}/monthly_challenge_logs/{YYYY-MM-DD}`**:
   - `date_key`: `"2026-12-14"`
   - `month_key`: `"2026-12"`
   - `challenge_id`: `string`
   - `status`: `"started" | "completed"`
   - `started_at`: `Timestamp` (server)
   - `unlock_at`: `Timestamp` (`started_at + 10h`)
   - `completed_at`: `Timestamp | null` (server)
3. **`users/{uid}/monthly_badges/{YYYY-MM}`**:
   - `month_key`: `"2026-12"`
   - `tier`: `"gold" | "silver" | "bronze"`
   - `completed_days`: `number`
   - `total_days_in_month`: `number` (`28..31`)
   - `completion_percent`: `number` (`0..100`)
   - `awarded_at`: `Timestamp`
   - `celebrated_at`: `Timestamp | null`
4. **`users/{uid}/gamification/summary`** (Canonical counter — read by Home & Profile):
   - `current_streak`: `number`
   - `longest_streak`: `number`
   - `last_completed_date_key`: `string`
   - `current_month_key`: `string`
   - `current_month_completed`: `number`
   - `equipped_badge`: `{ month_key, tier } | null`
   - `timezone`: `string` (IANA, default `"Africa/Khartoum"` or device TZ saved on sync)
   - `updated_at`: `Timestamp`

### Cloud Functions (Backend `functions/`)
- `startDailyChallenge` (HTTPS Callable): Validates auth, creates/returns today's log with `started_at` + `unlock_at = +10h`, schedules/queues 10h-ready notification eligibility.
- `completeDailyChallenge` (HTTPS Callable): Validates `serverNow >= unlock_at` and `serverNow <= started_at + 24h`, atomically marks `completed` + updates `gamification/summary` streak & monthly counter.
- `equipMonthlyBadge` (HTTPS Callable): Validates user owns `monthly_badges/{monthKey}` (or `monthKey == null` to unequip), updates `gamification/summary.equipped_badge` and mirrors lightweight `equipped_badge_tier` on `users/{uid}` for Community avatar rings.
- `markBadgeCelebrated` (HTTPS Callable): Sets `celebrated_at = serverTimestamp()`.
- `evaluateMonthlyBadges` (Scheduled Cloud Function — hourly on 1st of month / timezone-offset aware): Idempotently computes closing month ratio, creates `monthly_badges/{YYYY-MM}`, auto-equips, and queues gentle FCM notification.
- `sendChallengeReadyNotifications` (Scheduled every 15 min): Sends gentle 10h-ready push once `unlock_at <= now`, respecting quiet hours (23:00–07:00 local) and user notification preferences.

### Firestore Security Rules (`firestore.rules`)
- `users/{uid}/monthly_challenge_logs/{doc}`: `allow read: if isOwner(userId) || isAdmin(); allow write: if false;` (Cloud Functions Admin SDK only!)
- `users/{uid}/monthly_badges/{doc}`: `allow read: if isOwner(userId) || isAdmin(); allow write: if false;`
- `users/{uid}/gamification/{doc}`: `allow read: if isOwner(userId) || isAdmin(); allow write: if false;`
- Prevent client writes to `equipped_badge_tier` on `users/{uid}`.

---

## Visual, Iconography & Motion Requirements (Bilingual AR/EN + iOS Compliance)

- **Strict Zero-Emoji Policy (`DESIGN-SOFT-GLASS.md §4`):** Never use raw system emojis (`🥇`, `🥈`, `🥉`, `🎉`, `🔥`) in badge cabinets, celebration modals, challenge timers, or profile headers. All badge emblems use **bespoke layered vector crests** (laurel/hexagonal Gold Master, faceted Silver Achiever, hammered Bronze Progress) rendered via SVG / Flutter `CustomPainter`.
- **Badge Frame Visuals (Soft-Glass — Calm, Never Garish):**
  - **Gold (`بطل الشهر` / `Gold Master`):** Warm champagne-gold frosted ring (`#E6B84C` → `#F6DC86`) with subtle 4px soft glow, periodic metallic specular sheen sweep (`4.5s`, opacity `0.28`), and bespoke gold star/laurel vector clasp.
  - **Silver (`الملتزم النفسي` / `Silver Achiever`):** Cool platinum-silver frosted ring (`#CBD5E1` → `#93C5FD` subtle blue tint) + faceted silver vector medal clasp.
  - **Bronze (`خطوة السند` / `Bronze Progress`):** Warm copper-amber frosted ring (`#D88A56` → `#E7B089`) + warm bronze vector clasp.
- **Purposeful Calm Motion (`DESIGN-SOFT-GLASS.md §5`):**
  - **10-Hour Verification Arc:** Smooth radial SVG/CustomPainter progress ring (`600ms`, `Curves.easeOutExpo`) with a single calm teal confirmation pulse when unlocking `تم الإنجاز`.
  - **Day-1 Celebration Modal:** Decelerated scale-fade entrance (`380ms`, `0.94 → 1.0`) over frosted backdrop with quiet upward light motes (zero loud confetti clutter).
  - **Reduced Motion:** Honor `MediaQuery.of(context).disableAnimations` across all sweeps, motes, and ring transitions.
- **iOS Policy Check:** Share card & titles use `"Sanad"` / `"سند"` (not `"Sanad Therapy"`) on iOS builds per `apple-policy-wording-split`.
- **Arabic Grammar (`arabic-ui`):** Use authentic CLDR plurals (`يوم واحد` / `يومان` / `3 أيام` / `15 يوماً`), BiDi-isolated ratios (`24/30`), and calm zero-shame copy passing all Hooked ethics gates.

---

## Open Decisions for End-of-Week Client Meeting

1. **Mid-month joiners:** Evaluate against full calendar month (30/31) for fairness (recommended) or prorated remaining days?
2. **Earned Grace/Rest Day (Uplevel Spec 027 pattern):** Offer 1 earned rest day per 7-day streak (non-purchasable) to prevent burnout, or keep Gold strictly 100% (30/30)?
3. **10h Window Across Midnight:** Confirm 24-hour completion window from `started_at` so starting at 5 PM still allows marking complete next morning after 10 hours.
