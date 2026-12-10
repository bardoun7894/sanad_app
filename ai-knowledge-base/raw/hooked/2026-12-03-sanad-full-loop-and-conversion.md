# Hooked Post-Build Behavioral & Conversion Audit — Sanad Therapy (`1.1.0+102`)

**Date:** 2026-12-03
**Branch:** `feat/2026-12-update-redesign` (`089bbf0`)
**Scope:** Full post-implementation audit of Sanad Therapy's live habit loop, new Dec 2026 features (Monthly Challenges, 10h Server Timer, Gold Coin Wallet, 3-Tier Monthly Badges, Dual-Tab Community, YouTube Shorts Reels, My Journal `مذكرتي`), external notification triggers, and subscription conversion funnel.
**Prior Art:** Supersedes & validates the pre-build strategy at `ai-knowledge-base/raw/hooked/2026-11-30-sanad-streaks-badges-gamification.md`.

---

## 1. Hooked Strategy Summary

Sanad Therapy is an Arabic-first mental wellbeing and coaching companion whose ethical engagement thesis is **calm self-efficacy over compulsive dopamine**: when a user feels an internal trigger (stress, evening overwhelm, loneliness, or desire for daily structure), Sanad offers an effortless ≤30-second micro-action (one-tap mood log or tapping `بدء التحدي` on today's challenge), returns a grounded variable reward (personalized mood recommendations, a 10h-verified Sanad Gold Coin + 30-day badge arc, empathetic community warmth, or finite Reels), and captures a lightweight investment (private `مذكرتي` entry, badge privacy/equip choice, or reflection) that makes tomorrow's session more personal — driving natural trust-based conversion into coaching sessions and subscriptions without shame, fake urgency, or core-habit paywalls.

---

## 2. Core User Personas and Internal Triggers

| Persona | Who They Are | Internal Trigger (Emotion) | Moment They Reach for Sanad |
|---|---|---|---|
| **1. The Quietly Overwhelmed Professional** | 25–38, working long hours, burnout/anxiety, hesitant to book therapy on Day 1 | Mid-day tension, racing thoughts, evening exhaustion | Commute, lunch break, or 10 PM wind-down |
| **2. The Consistency Seeker** | 20–35, wants gentle daily habits (breath, boundaries, gratitude) to steady mood | Desire for self-mastery, fear of drifting back to chaos | Morning coffee (08:00–10:00) and evening wrap-up (20:00–22:00) |
| **3. The Reluctant Sharer** | 22–40, carries unspoken relationship or emotional weight, avoids public social media | Loneliness, need to feel understood without judgment | Quiet evenings when mainstream feeds feel draining |
| **4. The Active Session Client** | Considering or already attending coaching/therapy sessions | Pre-session prep or between-session homework accountability | 2–5 days between booked sessions |

---

## 3. External Triggers (Ethical, Time-Aware, Capped)

| Channel | Trigger Event | Local Time Window | Frequency Cap | Opt-Out Path | Current Status in `1.1.0+102` |
|---|---|---|---|---|---|
| **In-App Home** | Mood Selector + Daily Challenge Card | Always visible on open | 1 mood row + 1 challenge card | Dismissible/skippable | Built (`home_screen.dart:417-447`), but Challenge Card sits below Book Therapist card |
| **Push (10h Ready)** | `sendChallengeReadyNotifications` | `started_at + 10h` (quiet hours 22:00–07:59 respected) | Max 1 per started challenge | Profile → `التذكيرات اليومية` | **GAP:** Backend does not check `notifications_enabled` / `daily_reminders` opt-out (`monthlyGamificationHandlers.js:474-509`) |
| **Push (Month-End Badge)** | `evaluateMonthlyBadges` | Day 1, 00:05 UTC | Max 1/month | Profile → `الإشعارات` | Built (`monthlyGamificationHandlers.js:351-453`), has `!` in title |
| **Push (Community)** | Comments, batched reactions, official Sanad posts | Real-time comments; hourly reaction digest; daytime broadcasts | Hourly digest per post | Profile → `الإشعارات` | **GAP:** `communityNotificationHandlers.js:16` reads `users/{uid}.fcm_token` instead of `user_fcm_tokens/{uid}` and skips opt-out check |
| **Push (Morning Anchor)** | Daily challenge morning invite | User `reminder_time` (default 09:00 local) | Max 1/day | Profile → `التذكيرات اليومية` | **MISSING** in `functions/` |
| **Push (Comeback D7/D14)** | Gentle non-shame re-entry | 19:00 local; D3 silent, D7 gentle, D14 article angle, D30 stop | Max 2 total after lapse | Profile → `الإشعارات` | **MISSING** in `functions/` |

---

## 4. Easiest First Action per Trigger (`B = MAP`, ≤30s)

- **Morning Anchor / Home Open →** 1 tap on any of the 6 vivid Soft-Glass moods (`mood_selector.dart`), or 1 tap on `بدء التحدي` (`daily_challenge_card.dart:464`). Both take <5 seconds.
- **10h Ready Push →** Deep-links to `/` → tap confirmation checkbox (plus `مذكرتي` deep-link when required) → tap `إتمام التحدي` (<15 seconds).
- **Community Comment / Official Post Push →** Deep-links directly to `/community?postId=...&tab=official` (`community_screen.dart`) → 1-tap vector reaction or optimistic reply (<20 seconds).
- **Reels Header Shortcut / Home Strip →** 1 tap opens vertical player (`reels_player_screen.dart`) with finite playlist + calm anti-doomscroll end card (`ReelsEndCard`).
- **Month-End Badge Push →** Deep-links to `/badges` (`badge_cabinet_screen.dart`) → 1-tap equip/hide toggle.

---

## 5. Variable Rewards That Feel Meaningful (SDT-Mapped)

| Reward Type | SDT Need | Concrete Sanad Implementation | Risk / Audit Finding |
|---|---|---|---|
| **Reward of the Self (Mastery)** | Competence | 10h server-verified challenge completion → `+1` Sanad Gold Coin with 3D coin-flip animation (`coin_reward_dialog.dart`), 30-day progress toward Bronze/Silver/Gold frames (`badge_cabinet_screen.dart`), on-device monthly Journal insights (`journal_insights_screen.dart`) | **P0 Phantom Reward Risk:** `sanad_wallet_screen.dart:97-136` shows reachable 15 / 30 / 60 coin discount bars with *"Soon you will be able to redeem..."* and no claim button |
| **Reward of the Tribe (Relatedness)** | Relatedness | Dual-tab Community (`مشاركات الأعضاء` / `من سند ثيرابي`), 6 zero-emoji empathetic reactions, instant optimistic comments, verified official Sanad replies, opt-in badge visibility toggle (`setBadgeVisibility`) | Solid & ethical; zero public shame leaderboards |
| **Reward of the Hunt (Discovery)** | Autonomy | Mood-based recommendations (`moodBasedRecommendationsProvider`), 31-day curated weekly arcs (grounding → clarity → boundaries → gratitude), finite YouTube Shorts Reels with anti-doomscroll end card | Strong; anti-doomscroll end card prevents infinite-scroll trap |

---

## 6. Investment Actions (Stored Value Loading the Next Loop)

1. **Daily Challenge Commitment (`startDailyChallenge`):** Locks a calm 10-hour intention that pulls the user back organically in the evening.
2. **Private Journal (`مذكرتي`):** Encrypted Hive entries with mood tags + daily prompts feed both the **Monthly Insights donut** and **Time Capsule** ("on this day" recall).
3. **Badge Identity & Privacy (`equipMonthlyBadge`, `setBadgeVisibility`):** Users build a permanent monthly shelf and choose whether their frame is public or private.
4. **Gold Coin Accumulation (`gold_coins` + `wallet_transactions`):** Every verified daily step builds stored value toward coaching/session perks.

---

## 7. Habit Loops (Daily, Monthly, Comeback)

- **Daily Loop (Two-Beat):** Morning tap (`بدء التحدي` or Mood log) → 10h real-world practice → Evening push → Honest checkbox (+ optional `مذكرتي` reflection) → Gold Coin reward + monthly bar progress.
- **Monthly Loop:** Bronze (50%) → Silver (66%) → Gold (100%) → Day-1 auto-evaluation (`evaluateMonthlyBadges`) → Celebration modal + shareable privacy-safe card.
- **Comeback Loop (Not Yet Scheduled):** D3 silent → D7 gentle check-in (`تحدٍّ هادئ بانتظارك متى كنت مستعداً.`) → D14 calm article/exercise angle → D30 full stop (zero guilt spam).

---

## 8. Per-Surface App-Aware Audit (`1.1.0+102`)

### Home Screen & Daily Challenge Card
- **Hooked stage:** External Trigger + Action
- **Working:** Mood Selector (`mood_selector.dart`) is vivid, tactile, and 1-tap; `DailyChallengeCard` (`daily_challenge_card.dart`) implements 10h server lock, optional `مذكرتي` deep-link gate, self-confirmation checkbox, and Gold Coin preview cleanly.
- **Missing or weak:** `_BookTherapistPrimaryCard` (`home_screen.dart:426-432`) sits *above* `DailyChallengeCard` (`home_screen.dart:437`), pushing the primary daily habit below the fold on standard mobile viewports. Also `_maybeShowNudge()` fires on **first** `AppLifecycleState.resumed` (`home_screen.dart:102-104`) before the user has received any value.
- **Ethics check:** **VIOLATION (P0 — Paywall before first value)** on `home_screen.dart:102-104` + `subscription_nudge_service.dart:25-32`.
- **One ethical improvement:** Gate `_maybeShowNudge()` on ≥1 completed value action (mood log, challenge start/complete, or ≥15m active session) + move `DailyChallengeCard` above `_BookTherapistPrimaryCard`. Owner: `frontend-engineer`.
- **Citations:** `lib/features/home/home_screen.dart:100-106`, `129-148`, `417-447`; `lib/features/subscription/services/subscription_nudge_service.dart:25-32`.

### Gold Coin Wallet & Coin Reward Celebration
- **Hooked stage:** Variable Reward (Self / Mastery) + Investment
- **Working:** Server-authoritative coin crediting (`monthlyGamificationHandlers.js:236-248`), locked Firestore rules (`firestore.rules`), smooth 3D coin-flip animation respecting `reduceMotion` (`coin_reward_dialog.dart:79-83`), clean wallet ledger (`sanad_wallet_screen.dart:206-246`).
- **Missing or weak:** `sanad_wallet_screen.dart:97-136` displays 15 / 30 / 60 coin discount milestones with progress bars but zero redemption action (*"Soon you will be able to redeem..."*). Also `coin_reward_dialog.dart:297-298` uses exclamation marks (`أحسنت!`, `Well Done!`).
- **Ethics check:** **PASS (ethics)**, **WARN (Zero Phantom Rewards principle)** — users hitting 15 coins need either a real 1-tap claim action (e.g., WhatsApp booking discount claim with verified coin balance) or an explicit "Preview — rates confirmed soon" badge without fake unlockability.
- **One ethical improvement:** Wire a 1-tap WhatsApp/Support discount claim button once `goldCoins >= coinsRequired` (after confirming exact % with Mohaned on Friday) and remove `!` in `coin_reward_dialog.dart:297-298`. Owner: `frontend-engineer`.
- **Citations:** `lib/features/gamification/screens/sanad_wallet_screen.dart:97-136`; `lib/features/gamification/widgets/coin_reward_dialog.dart:296-312`.

### Monthly Badges & Streaks
- **Hooked stage:** Variable Reward (Self) + Investment
- **Working:** Unified server ledger (`gamification/summary`), privacy-respecting badge public/private toggle (`setBadgeVisibility`, `badge_cabinet_screen.dart`), zero shame copy, zero paywalled streak rescues.
- **Missing or weak:** Day-1 badge push uses exclamation marks (`monthlyGamificationHandlers.js:428-429`). Strict 100% Gold has no earned grace day yet (pending Friday client sign-off).
- **Ethics check:** **PASS** (minor §9 voice polish on `!`).
- **One ethical improvement:** Rewrite badge push titles to calm declarative phrasing without `!` (`حصلت على شارة ... لشهر ...` / `You earned the ... badge`). Owner: `backend-engineer`.
- **Citations:** `functions/lib/monthlyGamificationHandlers.js:428-431`; `lib/features/gamification/screens/badge_cabinet_screen.dart`.

### Reels (Short Videos + YouTube Shorts)
- **Hooked stage:** Variable Reward (Hunt)
- **Working:** Smooth vertical `PageView`, 3-controller memory pool, YouTube Shorts `UUSH` auto-sync (`youtube_shorts_feed_service.dart`), lifecycle pause, and a dedicated finite **`ReelsEndCard`** (`reels_player_screen.dart:179`) that breaks doomscrolling and routes to Exercises.
- **Missing or weak:** Currently the channel's `UUSH` Shorts tab has 1 live Short (`RKl28WPX3Cs`); adding 5–10 Shorts or CMS clips will make the swipe loop shine for Friday's demo.
- **Ethics check:** **PASS** (finite feed + calm end-card — exemplary anti-doomscroll implementation).
- **One ethical improvement:** Add an optional 1-tap "Save / Reflect in مذكرتي" investment CTA on `ReelsEndCard` to turn passive watching into an investment action. Owner: `frontend-engineer`.
- **Citations:** `lib/features/reels/screens/reels_player_screen.dart:140-185`; `lib/features/reels/services/youtube_shorts_feed_service.dart:14-72`.

### Community (Dual-Tab Facebook-Style Redesign)
- **Hooked stage:** Variable Reward (Tribe) + Investment
- **Working:** Clean `مشاركات الأعضاء` (text-only) / `من سند ثيرابي` (visual official posts) split, instant optimistic comments, 6 zero-emoji reactions, deep-link routing (`?postId=&tab=official`), hourly reaction digest capping (`communityNotificationHandlers.js`).
- **Missing or weak:** `communityNotificationHandlers.js:15-17` reads `users/{uid}.fcm_token` instead of `user_fcm_tokens/{uid}` (the collection used by `functions/index.js:52`), and never checks `notifications_enabled`.
- **Ethics check:** **VIOLATION (P0 — Opt-out ignored)** on `communityNotificationHandlers.js:13-31`.
- **One ethical improvement:** Reuse the `user_fcm_tokens/{uid}` token loader + respect `users/{uid}.notifications_enabled !== false` before pushing. Owner: `backend-engineer`.
- **Citations:** `functions/lib/communityNotificationHandlers.js:13-31`; `lib/features/community/community_screen.dart:375`.

### My Journal (`مذكرتي`)
- **Hooked stage:** Investment + Variable Reward (Self)
- **Working:** Private encrypted Hive storage, 4-digit PIN + biometric + background auto-lock (`journal_gate.dart`), `<3` low-data guard + Exercises CTA deep-link (`journal_insights_screen.dart`), monthly+yearly Time Capsule, account-deletion wipe (`profile_screen.dart:471`).
- **Missing or weak:** Voice-to-Text (`تفريغ صوتي`) & Forgot PIN recovery still awaiting client vendor/UX decision (Spec 006).
- **Ethics check:** **PASS**.
- **One ethical improvement:** Surface a subtle post-challenge prompt ("دوّن جملة سريعة في مذكرتي") when a challenge doesn't already mandate a journal visit. Owner: `frontend-engineer`.
- **Citations:** `lib/features/journal/screens/journal_gate.dart`; `lib/features/journal/screens/journal_insights_screen.dart`; `lib/features/profile/profile_screen.dart:471-472`.

### Notifications & Backend Push Dispatch
- **Hooked stage:** External Trigger
- **Working:** Quiet hours enforced on 10h challenge ready (`monthlyGamificationHandlers.js:480`), deep-link payloads unified (`action_route` + `route`), pre-expiry subscription reminders (`remindExpiringSubscriptions` at 7/3/1 days — ethical!).
- **Missing or weak:**
  1. **Opt-out toggles ignored:** `sendNotificationToUser` (`functions/index.js:42-69`), `sendChallengeReadyNotifications` (`monthlyGamificationHandlers.js:474-509`), and `sendUserFcm` (`communityNotificationHandlers.js:13-31`) never check `notifications_enabled === false` or `daily_reminders === false`.
  2. **Mild loss-aversion / urgency copy:** `functions/index.js:2722` (`جدّد الآن حتى لا تفقد ميزاتك.`), `functions/index.js:2819-2821` (raw emojis `🤍`, `👇`, `"فوراً"`, hardcoded `"معالجك"`).
  3. **No Morning Challenge Anchor or D7/D14 Comeback job.**
- **Ethics check:** **VIOLATION (P0 — Opt-out not enforced on backend; P1 — loss-aversion/emoji copy in legacy jobs)**.
- **One ethical improvement:** Enforce `notifications_enabled` + `daily_reminders` flags centrally in push dispatch, fix `communityNotificationHandlers.js` token lookup, and calm down lines `2722` & `2819-2821`. Owner: `backend-engineer`.
- **Citations:** `functions/index.js:42-69`, `2720-2726`, `2818-2823`; `functions/lib/monthlyGamificationHandlers.js:428-431`, `474-509`; `functions/lib/communityNotificationHandlers.js:13-31`.

### Billing / Subscription & Cancel Flow
- **Hooked stage:** Conversion surface
- **Working:** Core daily habits (Mood, Challenges, Badges, Journal, Community, Reels) remain **100% free** (excellent!). Cancel path in `subscription_screen.dart:536-649` is **2 taps** (`Cancel Subscription` → confirm dialog clearly stating `"keeps access until {date}"`, zero sunk-cost guilt!). Pre-expiry reminders fire before lapse (`remindExpiringSubscriptions`).
- **Missing or weak:**
  1. `HomeScreen` pops `SubscriptionNudgeSheet` on first app resume before value (`home_screen.dart:102-104`).
  2. `SubscriptionNudgeSheet` shows matched therapist (good!) but doesn't show transparent starting price or social proof (session count / rating).
- **Ethics check:** **PASS on cancel flow & core-habit freedom**; **VIOLATION (P0)** on Minute-0 resume nudge trigger.
- **One ethical improvement:** Delay `SubscriptionNudgeSheet` until after first earned value (≥1 mood log or ≥1 challenge interaction, and ≥15m or Day 2+) and display the matched therapist's verified rating/sessions cleanly. Owner: `frontend-engineer`.
- **Citations:** `lib/features/subscription/screens/subscription_screen.dart:536-649`; `lib/features/subscription/widgets/subscription_nudge_sheet.dart:67-163`; `lib/features/home/home_screen.dart:100-148`.

---

## 9. Conversion Gap Analysis & Prioritized Punch List (P0 / P1 / P2)

| # | Priority | Finding | Concrete Fix | Owner | Citation |
|---|---|---|---|---|---|
| **1** | **P0** | Profile `notifications_enabled` & `daily_reminders` opt-out switches are saved to Firestore but ignored by backend FCM senders | Check user prefs before sending in `sendNotificationToUser`, `sendChallengeReadyNotifications`, and `sendUserFcm`; also fix `communityNotificationHandlers.js` to read `user_fcm_tokens/{uid}` | `backend-engineer` | `functions/index.js:45-56`, `functions/lib/monthlyGamificationHandlers.js:474-509`, `functions/lib/communityNotificationHandlers.js:15-17` |
| **2** | **P0** | `SubscriptionNudgeSheet` can fire on the very first app resume (Minute 0) before the user completes a single mood log or challenge | Require a real value signal (e.g. ≥1 mood log or ≥1 challenge started/completed, or first-install grace ≥24h) inside `_maybeShowNudge` / `SubscriptionNudgeService` | `frontend-engineer` | `lib/features/home/home_screen.dart:100-148`, `lib/features/subscription/services/subscription_nudge_service.dart:25-32` |
| **3** | **P0** | Gold Coin Wallet displays reachable 15/30/60 coin discount bars with no claim button (Phantom Reward risk) | Confirm exact discount % with Mohaned on Friday, then add a 1-tap verified discount claim action (or mark clearly as preview until active) | `frontend-engineer` + Client | `lib/features/gamification/screens/sanad_wallet_screen.dart:97-136` |
| **4** | **P1** | `DailyChallengeCard` sits below `_BookTherapistPrimaryCard` on Home, pushing the primary habit trigger below the fold | Move `DailyChallengeCard` directly below `MoodSelector` (above `_BookTherapistPrimaryCard`) | `frontend-engineer` | `lib/features/home/home_screen.dart:417-447` |
| **5** | **P1** | Legacy expiry & trial messages have mild loss-aversion (`حتى لا تفقد ميزاتك`), raw emojis (`🤍`, `👇`), `"فوراً"`, and `!` in badge/coin copy | Rewrite copy to calm Hooked §9 voice (no `!`, no loss-aversion, zero raw emojis, coaching-neutral wording) | `backend-engineer` + `frontend-engineer` | `functions/index.js:2722`, `2819-2821`; `functions/lib/monthlyGamificationHandlers.js:428-429`; `lib/features/gamification/widgets/coin_reward_dialog.dart:297-298` |
| **6** | **P1** | Missing Morning Challenge Anchor push (respecting `reminder_time` + `daily_reminders`) and shame-free D7/D14/D30 comeback job | Add scheduled Cloud Functions honoring timezone, quiet hours, frequency caps, and opt-outs | `backend-engineer` | `functions/lib/monthlyGamificationHandlers.js` |
| **7** | **P2** | `SubscriptionNudgeSheet` lacks price transparency & subtle social proof (e.g., specialist rating / sessions) | Surface specialist rating badge on `_TherapistRow` and transparent starting price line | `frontend-engineer` | `lib/features/subscription/widgets/subscription_nudge_sheet.dart:92-121` |
| **8** | **P2** | `ReelsEndCard` ends cleanly but doesn't capture an investment action | Add secondary 1-tap CTA to jot a takeaway in `مذكرتي` alongside Exercises | `frontend-engineer` | `lib/features/reels/screens/reels_player_screen.dart:156-161` |

---

## 10. Notification Strategy (Post-Audit Copy Standard)

| Event | Timing | GOOD Copy (AR / EN) | BAD Copy (Avoid) | Metric |
|---|---|---|---|---|
| **Morning Challenge** | User `reminder_time` (default 09:00 local) | AR: `تحدّي اليوم جاهز. خطوة هادئة لبدء يومك.`<br>EN: `Today's challenge is ready. One calm step.` | `لا تفوّت التحدي وإلا ستخسر سلسلتك!` | Challenge Start Rate |
| **10h Ready Cue** | `started_at + 10h` (quiet hours 22:00–07:59) | AR: `مضت 10 ساعات على تحدّيك. يمكنك تأكيد إنجازك الآن.`<br>EN: `10 hours have passed. Ready to confirm today's step?` | `بقي ساعتان فقط قبل فوات الأوان!` | 10h Completion % |
| **Month-End Badge** | Day 1, 09:00 local | AR: `حصلت على شارة الملتزم النفسي لشهر ديسمبر.`<br>EN: `You earned December's Silver Achiever badge.` | `مبارك! افتح الآن قبل اختفاء الجائزة!` | Cabinet Open + Share |
| **Pre-Expiry Renewal** | 7d / 3d / 1d before expiry | AR: `ينتهي اشتراكك خلال 3 أيام. يمكنك التجديد متى شئت.`<br>EN: `Your plan ends in 3 days. Renew anytime to continue.` | `جدّد الآن حتى لا تفقد ميزاتك!` | Renewal % |
| **D7 Comeback** | 7 days inactive, 19:00 local | AR: `خطوة هادئة بانتظارك متى كنت مستعداً.`<br>EN: `A quiet step is here whenever you feel ready.` | `تغيّبت أسبوعاً! عُد الآن` | D14 Reactivation |

---

## 11. Manipulation & Burnout Mitigations

- **Zero Shame / Zero Exclamation Push Policy:** Enforced via automated diff grep against the 7 banned patterns before every release.
- **Real Opt-Out Enforcement:** Backend checks `notifications_enabled` and `daily_reminders` before every FCM send (P0 fix #1).
- **Zero Doomscrolling:** `ReelsPlayerScreen` ends with `ReelsEndCard` instead of infinite autoplay.
- **No Core-Habit Paywall:** Challenges, Gold Coins, Badges, Mood tracking, Community, Reels, and Journal stay free; coaching sessions and deeper support drive conversion after trust is built.
- **2-Tap Honest Cancel:** Preserves paid access until `expiryDate` with clear confirmation copy (`subscription_screen.dart:585-650`).

---

## 12. Phased Roadmap & Target Metrics

- **Immediate Pre-Friday Polish (P0 #1, #2 + P1 #4, #5 — ~1–2 hours):** Fix backend opt-out enforcement + `communityNotificationHandlers` FCM token lookup, gate Minute-0 subscription nudge behind first earned value, put `DailyChallengeCard` above the fold, clean up legacy copy/emojis/`!`.
- **Post-Friday Sign-Off (P0 #3 + P1 #6 — ~2–3 hours):** Wire verified Gold Coin discount claim once Mohaned confirms exact % tiers, add Morning Challenge Anchor + D7/D14/D30 shame-free comeback scheduled functions.
- **V2 (P2 #7, #8):** Add specialist rating/price clarity on nudge sheet + `مذكرتي` reflection shortcut on `ReelsEndCard`.
- **Target Metrics:** D1 Challenge Start ≥60% · 10h Completion ≥55% · D7 Retention ≥30% · Free→Booking/Paid Conversion lift +20–35% after removing Minute-0 paywall friction · Notification opt-out rate <5%.

---

## Ethics Self-Check

| Check | Verdict |
|---|---|
| No shame language in any copy example | **PASS** |
| No fake urgency / scarcity | **PASS** (flagged legacy `functions/index.js:2722` & `2821` in P1 #5) |
| No infinite-scroll recommendations | **PASS** (`ReelsEndCard` verified) |
| No loss-aversion-as-primary-mechanic | **PASS** (flagged `functions/index.js:2722` in P1 #5) |
| No sunk-cost guilt in cancel flow | **PASS** (`subscription_screen.dart:585-650` verified) |
| Paywall is NOT on the core daily habit | **PASS** (flagged Minute-0 resume nudge in P0 #2) |
| Cancel path is ≤2 taps | **PASS** (2 taps verified) |
| Every reward maps to autonomy, competence, or relatedness (SDT) | **PASS** (flagged Wallet redemption in P0 #3) |
| Every notification has a time-of-day, frequency cap, opt-out | **VIOLATION → P0 #1** (`notifications_enabled` / `daily_reminders` not enforced on backend dispatch yet) |
| Comeback loop after D7 does NOT use guilt | **PASS** (spec'd in §10, scheduled job in P1 #6) |

---

## Implementation Log (Improve Mode — 2026-12-03)

| Punch Item | Priority | Status | Files Changed | Verification |
|---|---|---|---|---|
| #1 Backend opt-out enforcement (`notifications_enabled`, `daily_reminders`, `mood_reminders`) + canonical `user_fcm_tokens` lookup in community notifications + `actionRoute` forwarding in `onNotificationCreated` | P0 | **Implemented** | `functions/lib/hookedRetention.js`, `functions/index.js`, `functions/lib/communityNotificationHandlers.js`, `functions/lib/monthlyGamificationHandlers.js`, `functions/test/hookedRetention.test.js`, `functions/package.json` | `npm --prefix functions test` (197/197 passed) |
| #2 Gate `SubscriptionNudgeService` behind earned value + 15-min initial grace window + 24h cooldown (and resilient Hive access) | P0 | **Implemented** | `lib/features/subscription/services/subscription_nudge_service.dart`, `lib/features/home/home_screen.dart`, `test/features/subscription/hooked_nudge_and_loop_test.dart` | `flutter analyze` (0 issues), `flutter test` (108/108 passed) |
| #3 Gold Coin Wallet redemption button | P0 | **Deferred** | — | Waiting on Mohaned's confirmation of exact discount tiers during Friday/Saturday walkthrough |
| #4 Move `DailyChallengeCard` above the fold right beneath `MoodSelector` | P1 | **Implemented** | `lib/features/home/home_screen.dart` | `flutter analyze` (0 issues), Home tests passed |
| #5 Clean legacy loss-aversion copy, urgency words, raw emojis (`🤍`, `👇`), and `!` in push & reward headlines | P1 | **Implemented** | `functions/index.js`, `functions/lib/monthlyGamificationHandlers.js`, `lib/features/gamification/widgets/coin_reward_dialog.dart` | §8.4 ethics diff grep: **CLEAN**; automated §9 test assertions passed |
| #6 Morning Challenge Anchor (`sendMorningChallengeReminders`) + Shame-Free Comeback Ladder (`sendGentleComebackNudges`: D7 gentle → D14 article → D30 stop) | P1 | **Implemented** | `functions/lib/hookedRetention.js`, `functions/lib/hookedRetentionHandlers.js`, `functions/index.js`, `functions/test/hookedRetention.test.js` | `npm --prefix functions test` (197/197 passed) |
| #7 Specialist review-count proof on `SubscriptionNudgeSheet` | P2 | **Implemented** | `lib/features/subscription/widgets/subscription_nudge_sheet.dart` | `flutter analyze` (0 issues) |
| #8 `ReelsEndCard` My Journal (`تدوين فكرة في مذكرتي`) investment CTA | P2 | **Implemented** | `lib/features/reels/screens/reels_player_screen.dart`, `test/features/subscription/hooked_nudge_and_loop_test.dart` | Widget test passed |

- **Post-implementation Ethics Self-Check:** All 10 checks **PASS** (P0 #1 violation resolved; diff grep across `functions/` & `lib/` returned zero banned EN/AR manipulation patterns, zero emojis, and zero `!` in push/reward copy).
