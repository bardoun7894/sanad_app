# Hooked Behavioral Audit & Gamification Research — Sanad Therapy (Streaks, Challenges & Monthly Badges)

**Date:** 2026-11-30
**Branch:** `feat/2026-12-update-redesign`
**Scope:** Sanad Therapy daily challenges, streaks, monthly badges (`تحديثات التطبيق.pdf` Item 1), community engagement loop (`Item 2`), and retention architecture — benchmarked against Uplevel X's battle-tested gamification specs (`026`, `027`, `044`, `059`, `gamification-audit-2026-07-26`).

---

## 1. Hooked Strategy Summary

Sanad Therapy is a mental wellbeing companion — its habit loop must cultivate **calm self-efficacy and psychological safety**, never compulsive guilt. Our ethical thesis adapts Nir Eyal's Hooked Model + Self-Determination Theory (Autonomy, Competence, Relatedness) to mental health: a gentle daily emotional cue (stress, evening wind-down, morning check-in) triggers a **≤30-second micro-action** (mood tap or starting today's wellness challenge), delivers a **meaningful variable reward** (AI reflection insight, community warmth, or visible 30-day progress toward a monthly badge), and invites a **lightweight investment** (completing the real-world challenge after 10 hours or logging a mood note) that enriches the user's personal wellness archive and equips their profile with earned monthly identity badges (Bronze 50% / Silver 66% / Gold 100%).

---

## 2. Core User Personas & Internal Triggers

| Persona | Who They Are | Internal Trigger (Emotion) | Moment They Reach for Sanad |
|---|---|---|---|
| **1. The Quietly Overwhelmed Professional** | 25–38, working long hours, burnout/anxiety symptoms, hesitant to book therapy immediately | Mid-day tension, racing thoughts, Sunday night dread | Commute, lunch break, or 10 PM scrolling in bed |
| **2. The Consistency Seeker** | 20–35, wants daily structure (gratitude, breathing, sleep hygiene) to rebuild emotional balance | Desire for self-mastery & fear of slipping back into old habits | Morning coffee (08:00–10:00) and evening wind-down (20:00–22:00) |
| **3. The Reluctant Sharer** | 22–40, feels isolated with personal/relationship stress, wants to feel heard without judgment | Loneliness, need for reassurance ("am I the only one?") | Quiet evenings when scrolling social feeds feels draining |
| **4. The Active Coaching/Therapy Client** | Already booked or considering sessions, uses app between sessions | Pre-session reflection or post-session homework accountability | Days between booked sessions |

---

## 3. External Triggers (Ethical, Time-Aware, Capped)

| Channel | Trigger Event | Local Time Window | Frequency Cap | Opt-Out Path |
|---|---|---|---|---|
| **In-App Home Hero** | Today's Challenge card ("بدء التحدي" / countdown / "تم الإنجاز") | Always visible above fold | 1 card | Collapsible / dismissible for the day |
| **Push (Morning Anchor)** | Daily challenge available | User's chosen `reminder_time` (default 09:00 local) | Max 1/day | Profile → `التذكيرات اليومية` toggle |
| **Push (10h Ready Cue)** | 10 hours elapsed since user tapped `بدء التحدي` | Exact `started_at + 10h` (suppressed during 23:00–07:00 quiet hours → delivered at 08:00) | Max 1/started challenge | Profile → `تذكيرات التحديات` toggle |
| **Push (Community Warmth)** | Comment or batched reactions on user's post; new official Sanad post | Real-time for comments; hourly digest for reactions; daytime only for Sanad broadcasts | Max 3 community pushes/day | Profile → `إشعارات المجتمع` toggle |
| **In-App Modal (Day 1)** | Monthly Badge Celebration Pop-up | First app open on Day 1–7 of new month (if ≥50% earned) | Once per month (idempotent `celebrated_at`) | Dismissible in 1 tap |

---

## 4. Easiest First Action per Trigger (BJ Fogg: `B = MAP`)

Every external trigger MUST lead to a single, frictionless action completable in **≤30 seconds**:
- **Morning Challenge Push →** Deep-link to Home Challenge Card → **1 tap** on `بدء التحدي` (commits intention for the day; starts server-verified 10-hour timer).
- **10h Ready Push →** Deep-link to Home Challenge Card → **1 tap** on `تم الإنجاز` (optional 1-line reflection, never forced).
- **Evening Mood Cue →** **1 tap** on 5-emoji mood row on Home (`سعيد / هادئ / قلق / حزين / غاضب`).
- **Official Sanad Post Push →** Deep-link to Community → `من سند ثيرابي` tab → read visual daily card + 1-tap reaction or comment.
- **Day-1 Badge Modal →** **1 tap** `تعليق الشارة بالبروفايل` (auto-equipped already, or switches active frame) or `مشاركة الإنجاز`.

---

## 5. Variable Rewards That Feel Meaningful (SDT-Mapped)

| Reward Type | SDT Need | Concrete Sanad Implementation | Anti-Gimmick Rule |
|---|---|---|---|
| **Reward of the Self (Mastery & Competence)** | Competence | 30-day visual completion grid, monthly progress bar (`24/30 يوماً — المتبقي 6 أيام للذهبية`), earned Bronze/Silver/Gold Glassmorphic Profile Frames, honest 10-hour real-world verification | Never award badges for empty taps; the 10-hour verification ensures every earned badge reflects real lived practice |
| **Reward of the Tribe (Relatedness)** | Relatedness | Facebook-style empathetic reactions (`أدعمك 🤗`, `أحببته ❤️`), instant comments, official verified replies from `سند ثيرابي`, optional celebratory share card | Zero public shame leaderboards (mental health is private by default — mirroring Uplevel's privacy-first rule) |
| **Reward of the Hunt (Discovery)** | Autonomy | Daily curated challenge variety (burnout recovery, mindfulness, sleep, boundaries), official visual Sanad posts, 30–60s Wellness Reels | Finite daily set + calm pacing — never algorithmic outrage or endless doomscroll traps |

---

## 6. Investment Actions (Stored Value That Improves Tomorrow)

1. **Starting a Challenge (`بدء التحدي`)**: Sets a personal micro-commitment for the next 10 hours (commitment & consistency bias without guilt).
2. **Completing Monthly Challenges**: Builds the permanent **Badge Cabinet (`خزينة الأوسمة`)** history across months (e.g., *يوليو 2026 — بطل الشهر*, *أغسطس 2026 — الملتزم النفسي*). Users can manually re-equip any earned historical badge as their avatar frame.
3. **Logging Mood + Writing Community Reflections**: Enriches personal mood history and AI companion context.
4. **Equipping & Customizing Profile**: Fixed profile persistence (`007`) + chosen Avatar Frame creates identity ownership.

---

## 7. Habit Loops (Daily, Monthly, Comeback)

- **Daily Loop (Two-Beat Cadence — uniquely enabled by the 10-hour rule):**
  1. *Morning Beat (Trigger → Micro-Commitment):* User sees today's challenge → taps `بدء التحدي` (5 seconds). Button transitions to a calm glassmorphic progress ring showing remaining time (`متبقي 9 س 58 د`).
  2. *Evening Beat (Verification → Payoff):* After 10 hours, gentle notification arrives → user taps `تم الإنجاز` → monthly progress bar increments (`18/30`) + subtle haptic/sparkle celebration + streak counter updates.
- **Monthly Loop (Macro-Arc):**
  - Day 1–14: Progress bar shows distance to **Bronze (`خطوة السند` — 50%)**.
  - Day 15–19: Bronze unlocked preview → progress bar shifts target to **Silver (`الملتزم النفسي` — 66%)**.
  - Day 20–30/31: Silver locked in → progress bar shows remaining days for **Gold (`بطل الشهر` — 100%)**.
  - Month-End Midnight (Scheduled Cloud Function): Evaluates final ratio → mints immutable badge record → auto-equips frame → queues Day-1 Glassmorphic Celebration Modal.
- **Comeback Loop (Zero Shame — Strict Mental-Health Standard):**
  - **D3 inactive:** Silent (no push — respect mental rest).
  - **D7 inactive:** Gentle check-in (`خطوة صغيرة تكفي اليوم. تحدٍّ هادئ بانتظارك.`).
  - **D14 inactive:** Different angle (`مقال قصير عن استعادة الهدوء في دقيقتين.`).
  - **D30 inactive:** Stop automated re-engagement pushes (zero guilt spam).

---

## 8. Uplevel X Lessons Transferred to Sanad (App-Aware Audit)

We audited Sanad's existing codebase against Uplevel X's mature gamification system (`specs/027`, `044`, `gamification-audit-2026-07-26`):

### Current Sanad Codebase Findings (`file:line`)

| Surface | Current File | Working | Missing / Broken | Concrete Fix (Spec) |
|---|---|---|---|---|
| **Daily Challenge** | `lib/features/engagement/providers/challenge_provider.dart:54-110` | Loads active `daily_challenges` ordered client-side; supports AR/EN | Shows only 1 static admin-pinned challenge forever; instant 1-tap completion (no `بدء التحدي` / 10h timer); uses `getCacheFirst()` on completions | Add server-verified `startDailyChallenge` + `completeDailyChallenge` callables with 10h server check + date-keyed daily challenge rotation (`008`) |
| **Streak Dual Source of Truth** | `lib/features/engagement/providers/streak_provider.dart:24-95` vs `lib/features/profile/services/profile_service.dart:118-165` | Tracks streak on Home and Profile | **CRITICAL SPLIT:** Home reads `users/{uid}/engagement/streak` (client-writable!), while Profile computes streak dynamically from `mood_entries`! That's why Mohanned's video (`vid_end_01.jpg` vs `vid_end_03.jpg`) showed **Home = `1 يوم`** and **Profile = `0 أيام متتالية`** at the exact same second!! | Unify on a single server-written `users/{uid}/gamification/summary` doc (locked read-only in `firestore.rules`, mirroring Uplevel `044` FR-001) (`008`) |
| **Client-Writable Gamification** | `firestore.rules` + `streak_provider.dart:39` | Fast local writes | Any authenticated user can tamper with `streak`, `challenge_completions`, or fake monthly badges | Gate `challenge_sessions`, `monthly_badges`, and `gamification/summary` to Admin SDK / Cloud Functions writes only (`008`) |
| **Unused Legacy Gamification** | `lib/features/gamification/` (`journey_repository.dart`, `xp_config.dart`, `achievement_definition.dart`) | Clean model scaffolding | Disconnected from `engagement/challenge_provider.dart` and Profile UI (exact dead-parallel-system smell Uplevel cleaned up in `044`) | Consolidate monthly badges & streaks cleanly; remove/deprecate unused duplicate streak paths (`008`) |
| **Profile Stats & Edit** | `lib/features/auth/providers/auth_provider.dart:623-630` | Edit sheet saves to Firestore | Auth listener overwrites Firestore `name` & `avatar_url` with stale Google/FirebaseAuth values on every relaunch | Stop overwriting non-empty Firestore `name`/`avatar_url` + sync `updateDisplayName`/`updatePhotoURL` (`007`) |
| **Community Loop** | `lib/features/community/community_screen.dart:664` + `repositories/community_repository.dart:123-173` | Stream exists for comments & posts | No optimistic UI on comment submit; `orderBy('created_at')` briefly drops pending local serverTimestamp docs; reactions limited & stiff UX; no official Sanad tab | Dual-tab Facebook-style smooth UI + optimistic comments + 6 reactions + Admin official posts & replies (`009`) |

### Key Uplevel Patterns Adapted for Sanad
1. **Single Authoritative Ledger (`Uplevel 044`):** Every challenge start, completion, and monthly badge evaluation writes an idempotent server record (`users/{uid}/monthly_challenge_logs/{YYYY-MM-DD}` & `users/{uid}/monthly_badges/{YYYY-MM}`). Zero drift between Home, Profile, and Admin.
2. **Earned-Not-Bought Streak Rescue (`Uplevel 027` — Proposed Option for Client Meeting):** Every 7 consecutive challenge days earns 1 calm rest/rescue token (never sold, never paywalled). *Note: Kept configurable / behind a client decision flag in `008` because the client's PDF specifies strict 100% (30/30 or 31/31) for Gold.*
3. **Zero Phantom Rewards (`Uplevel Audit 2026-07-26`):** Never display XP numbers that aren't backed by a real progression ladder. Sanad's PDF wisely uses **Monthly Completion % + 3 Concrete Badge Tiers** — clean, honest, immediately understandable without XP inflation!
4. **Timezone-Safe Day Boundaries (`Uplevel 027`):** Evaluate daily keys (`YYYY-MM-DD`) and month-end midnight using user's stored IANA timezone (defaulting to `Africa/Khartoum` / `Asia/Riyadh` per user locale, stored on profile) rather than naive UTC so Arab/MENA users never lose a day at 9 PM local time!

---

## 9. Notification Strategy (GOOD vs BAD Copy)

| Event | Timing | GOOD Copy (Arabic / English) | BAD Copy (Banned) | Metric |
|---|---|---|---|---|
| **Morning Challenge** | User's `reminder_time` (default 09:00) | AR: `تحدّي اليوم جاهز. خطوة هادئة لبدء يومك.`<br>EN: `Today's challenge is ready. One calm step to begin.` | `لا تفوّت التحدي وإلا ستخسر الشارة!` | Start CTR |
| **10-Hour Completion Ready** | `started_at + 10h` (respecting 23:00–07:00 quiet hours) | AR: `مضت 10 ساعات على بدء التحدي. هل أتممته اليوم؟`<br>EN: `10 hours have passed. Ready to mark today's challenge done?` | `بقي ساعتان فقط قبل فوات الأوان!` | Completion % |
| **Month-End Badge Earned** | Day 1, 09:00 local | AR: `أحرزت شارة الملتزم النفسي لشهر ديسمبر. تصفّح خزينة أوسمتك.`<br>EN: `You earned December's Silver Achiever badge. View your cabinet.` | `مبروك!!! اضغط الآن قبل اختفاء الجائزة!` | Modal Open + Share Rate |
| **Community Comment** | Real-time (capped) | AR: `علّق أحمد على مشاركتك في المجتمع.`<br>EN: `Ahmed replied to your community post.` | `شخص ما تحدث عنك! ادخل حالاً` | Community Return CTR |
| **Official Sanad Post** | On Admin publish (daytime) | AR: `منشور جديد من سند: «5 خطوات لنوم أهدأ».`<br>EN: `New from Sanad: "5 steps for calmer sleep."` | `لا تفوت هذا المنشور المهم جداً!!` | Read / React Rate |
| **D7 Comeback** | 7 days inactive, 19:00 local | AR: `تحدٍّ بسيط بانتظارك متى كنت مستعداً.`<br>EN: `A simple daily step is here whenever you feel ready.` | `لقد تغيّبت أسبوعاً! سلسلتك في خطر!` | D14 Reactivation |

---

## 10. UX Copy Examples by Hooked Stage (Passing `arabic-ui` Gates)

- **Trigger (Home Challenge Card):** `تحدّي اليوم` · Subtitle: `اليوم 18 من 30 — خطوة نحو الذهبية` · Button (المصدر): `بدء التحدي`
- **Action In-Progress (10h Lock):** Disabled glass pill with subtle circular timer: `يُتاح التوثيق بعد 06:24:15` (with tooltip explaining: `لضمان تطبيق التحدي واقعياً، يتفعّل الإتمام بعد مرور 10 ساعات من البدء`).
- **Action Ready (≥10h Elapsed):** Active soft-teal CTA: `إتمام التحدي` (or `تم الإنجاز` per client PDF).
- **Variable Reward (Day-1 Celebration Modal):**
  - Headline: `إنجاز مستحق لشهر أغسطس`
  - Body: `أتممت 100% من تحديات الشهر، واستحققت شارة بطل الشهر.`
  - Primary CTA: `تثبيت الشارة في الملف الشخصي` · Secondary CTA: `مشاركة الإنجاز`
- **Investment (Badge Cabinet):** `خزينة الأوسمة` · `أنجزت 24 من 30 يوماً — تبقّى 6 أيام للشارة الذهبية` · Tap past badge: `تثبيت في الملف الشخصي` / `مُثبّتة حالياً`.

---

## 11. Manipulation & Burnout Risks + Mitigations

| Risk | Why It Hurts Mental Health Users | Mitigation Built Into Specs |
|---|---|---|
| **10-Hour Cutoff Anxiety (Late Starters)** | If a user starts a challenge at 5 PM, 10h later is 3 AM next day — strict midnight expiry would punish them unfairly | **24-hour completion window anchored to `challenge_date`**: once started on day `D`, the user can mark day `D` complete anytime between `started_at + 10h` and `started_at + 24h`, crediting day `D`! |
| **All-or-Nothing Gold Burnout** | Missing 1 day out of 30 kills 100% Gold and can trigger "what-the-hell" abandonment | Immediately celebrate Silver (66%) and Bronze (50%) milestones along the progress bar so a missed day still preserves high motivation; discuss 1 optional earned grace day with client |
| **Notification Fatigue from Reactions** | Popular community post triggers 40 reaction pushes | Batch reaction notifications (max 1 digest per post per hour, max 3 community pushes/day total) |
| **Privacy Leak on Share Card** | Mental health users fear exposing therapy usage | Share card shows ONLY the generic wellness badge (`بطل الشهر — تحديات العافية`) + Sanad branding, never mood logs, diagnoses, or private notes |
| **Client-Side Clock Cheating** | User changes phone clock +10 hours to bypass verification | 10-hour elapsed check runs strictly against **Firestore server timestamps** inside the Cloud Function |

---

## 12. Phased Roadmap & Success Metrics

- **MVP (December 2026 — Specs `007`–`012`):** Server-authoritative 10h challenge verification, 3-tier monthly badges, Badge Cabinet, Avatar Frames, Day-1 Celebration Modal + Share, Dual-tab Facebook-style Community + Official Sanad CMS, Reels MVP, Bilingual Tags, Soft-Glass UI.
- **V2 (Q1 2027):** Personalized challenge tracks by user interest (Burnout / Anxiety / Relationships), weekly AI reflection summary tied to challenge completions, optional earned grace day (7-day streak).
- **Target Metrics:**
  - **Activation:** ≥60% of new users start Day 1 challenge within 24h of signup.
  - **10h Completion Conversion:** ≥55% of started challenges completed after 10h unlock.
  - **Monthly Badge Earn Rate:** ≥25% of active monthly users earn Bronze+, ≥10% earn Silver+, ≥3% earn Gold.
  - **Community Engagement:** ≥2x comments/week after instant-comment fix + dual-tab redesign.
  - **Auth/Profile Reliability:** Zero recurring profile-revert reports; email signup success rate ≥98%.

---

## Ethics Self-Check Matrix

| Check | Verdict |
|---|---|
| No shame language in any copy example | **PASS** |
| No fake urgency / scarcity | **PASS** |
| No infinite-scroll dopamine traps recommended | **PASS** |
| No loss-aversion-as-primary-mechanic | **PASS** |
| No sunk-cost guilt in cancel flow | **PASS** |
| Paywall is NOT on the core daily habit (challenges & badges remain free) | **PASS** |
| Cancel / opt-out path is ≤2 taps | **PASS** |
| Every reward maps to autonomy, competence, or relatedness (SDT) | **PASS** |
| Every notification has a time-of-day, frequency cap, opt-out | **PASS** |
| Comeback loop after D7 does NOT use guilt | **PASS** |
