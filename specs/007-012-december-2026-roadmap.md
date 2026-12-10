# Sanad Therapy — December 2026 Update Master Roadmap (`specs/007`–`012`)

**Working Branch:** `feat/2026-12-update-redesign` (isolated alternative branch — **DO NOT MERGE** into `master` or `fix/client-notes-2026-05-29` until client sign-off & main deployment clears)
**Created:** 2026-11-30
**Target Completion:** End of December 2026 (Ready for January 2027 New Year release; client explicitly requested *"اعملها وماترفعها"* — build and test first, release only on client go-ahead)
**Source Inputs:**
- Client PDF: `تحديثات التطبيق.pdf` (11 pages — 7-item table + Monthly Badges spec + Community mockup + Glassmorphic screen concepts)
- Client WhatsApp Thread (`Mohanned Rahma`, Nov 26–30, 2026):
  - Voice note `105166` (Nov 30): Clarified the two biggest updates are **Challenges/Streaks/Badges** + **Facebook-style Community**; asked for **softer, eye-friendly glassmorphism** (PDF glowing is *"too much — الـ glowing قوي ويحتاج يكون أخف"*); confirmed **$500 USD** budget for this batch payable end of Dec; wants a review meeting end of this week.
  - Text `105188–105190` (Nov 30): Confirmed trusting our design judgment on softening the glow; asked whether 1 month is enough.
  - Video `wa_104376.mp4` + `104378` (Nov 26) & `104488` (Nov 27): Profile name & avatar edits revert after closing and reopening the app.
  - Image `wa_104479.jpg` + `104480–104486` (Nov 27): 4 users hit intermittent account creation failures in 2 weeks (specifically email signup, not Google); asked to verify OTP delivery for email/phone and enforce mandatory profile data.

---

## 1. Requirements Traceability Matrix (PDF + WhatsApp → Specs)

| PDF # | Client Requirement | Spec / Plan / Tasks | Priority | Target Week | Surfaces Touched |
|---|---|---|---|---|---|
| **5** + WA | Profile edit not persisting + Email signup failures + Mandatory fields | [`007 spec`](007-auth-profile-critical-fixes/spec.md) · [`plan`](007-auth-profile-critical-fixes/plan.md) · [`tasks`](007-auth-profile-critical-fixes/tasks.md) | **P0** | Week 1 | Mobile Auth, Profile, Firestore Users, `profileCompletion.js` |
| **1** + PDF p.1–4 | Monthly Challenges, 3-Tier Badges (100%/66%/50%), 10h Verification Timer, Avatar Frame Overlay, Badge Cabinet, Day-1 Celebration Modal + Share, 31-Day Calendar | [`008 spec`](008-monthly-challenges-badges-gamification/spec.md) · [`plan`](008-monthly-challenges-badges-gamification/plan.md) · [`tasks`](008-monthly-challenges-badges-gamification/tasks.md) · [`31-day plan`](008-monthly-challenges-badges-gamification/monthly-gamification-plan.md) | **P1 (Big #1)** | Week 1–2 | Mobile Home/Profile/Badges, Cloud Functions, Firestore Rules |
| **2** + PDF p.5 | Community Facebook-Style Redesign: Dual-Tab (`الناس` text-only / `من سند ثيرابي` with images), Instant Comments Fix, 6 Vector Reactions, Admin CMS Posts & Official Replies, Push Notifications | [`009 spec`](009-community-facebook-redesign/spec.md) · [`plan`](009-community-facebook-redesign/plan.md) · [`tasks`](009-community-facebook-redesign/tasks.md) | **P1 (Big #2)** | Week 2–3 | Mobile Community, Flutter Web Admin CMS, Cloud Functions (FCM) |
| **4** | Reels Short Videos + Optimal App Placement + Admin Upload | [`010 spec`](010-reels-short-videos/spec.md) · [`plan`](010-reels-short-videos/plan.md) · [`tasks`](010-reels-short-videos/tasks.md) | **P2** | Week 3 | Mobile Home/More/Reels Player, Flutter Web Admin CMS, Firebase Storage |
| **6** | English Tag/Category Field for Articles & Exercises | [`011 spec`](011-content-bilingual-tags-and-cms/spec.md) · [`plan`](011-content-bilingual-tags-and-cms/plan.md) · [`tasks`](011-content-bilingual-tags-and-cms/tasks.md) | **P2** | Week 3 | Mobile Blog & Exercises, Flutter Web Admin CMS |
| **3, 7** + PDF p.6–11 | Refined "Sanad Soft Glass" UI Theme + Quiet Acoustics + Calm Motion + Redesigned More Menu Icons + Larger Therapist Selection Cards | [`012 spec`](012-soft-glass-ui-redesign/spec.md) · [`plan`](012-soft-glass-ui-redesign/plan.md) · [`tasks`](012-soft-glass-ui-redesign/tasks.md) · [`design`](012-soft-glass-ui-redesign/DESIGN-SOFT-GLASS.md) · [`sound & motion`](012-soft-glass-ui-redesign/SOUND-AND-MOTION.md) | **P1/P2 (UI)** | Week 1 & 3–4 | Core Theme/Audio/Motion, More, Therapist Selection, Profile, Blog, Psych Tests |

---

## 2. Feasibility Answer for Client ("فترة شهر مش كفاية للتعديلات دي؟")

**Verdict: Yes — 4 weeks is achievable, with disciplined phasing and zero scope creep.**

| Week | Focus | Exit Milestone |
|---|---|---|
| **Week 1 (Dec 1–7)** | `007` Critical Auth/Profile fixes + `008` Backend ledger/rules/Cloud Functions + `012` Soft-Glass design system tokens & UI prototype sign-off in client meeting | Zero auth/profile regressions; client approves Soft-Glass UI & badge rules |
| **Week 2 (Dec 8–14)** | `008` Mobile Badges UI (10h timer, Badge Cabinet, Avatar Frames, Celebration Modal + Share) + `009` Community schema, instant comments fix & dual-tab feed | Gamification end-to-end testable; Community dual-tab live in dev |
| **Week 3 (Dec 15–21)** | `009` Admin CMS Sanad Posts + Official Replies + 6 Reactions + FCM triggers + `011` Bilingual Content Tags + `010` Reels Player & Admin CMS | All functional features complete |
| **Week 4 (Dec 22–30)** | `012` Full Soft-Glass polish across More Icons, Therapist Selection, Blog, Psych Tests, Profile + full QA, Dark Mode, RTL/EN audit, iOS Apple policy compliance check + TestFlight/Internal testing | Verified release candidate ready on client go-ahead |

---

## 3. Standing Technical & Policy Constraints (Must Hold Across All Specs)

1. **Apple App Store Policy Wording Split (`apple-policy-wording-split`):**
   - iOS just passed App Review (`id6817892036`) under **"Sanad: Wellbeing & Coaching"** without clinical therapy claims.
   - All new strings (Badge Cabinet, Official Sanad tab `"من سند"`, Therapist/Coach selection cards, Celebration share card) MUST preserve the iOS vs Android wording split (`coach`/`wellbeing` on iOS; `ثيرابي`/`معالج` on Android where configured).
2. **Server-Authoritative Gamification (Lesson from Uplevel `044-gamification-hardening`):**
   - Clients MUST NOT be allowed to directly write badge awards, streak counts, or challenge completion timestamps in Firestore. All verification (including the 10-hour timer check) runs via Firebase Cloud Functions with locked Firestore rules.
3. **Hooked Ethical Guardrails (Mental Wellness Context):**
   - Zero shame copy (`لا تخسر سلسلتك!` is banned), zero fake urgency, zero paywalled streak rescues, frequency-capped notifications with one-tap mute/opt-out.
4. **Arabic UI Quality (`arabic-ui`):**
   - Authentic Arabic grammar (المصدر for buttons, الأمر for placeholders, passive voice over `تم + مصدر`), proper CLDR 6-category pluralization (`يوم واحد` / `يومان` / `3 أيام` / `15 يوماً`), and BiDi isolation around counters like `24/30`.
5. **GPU-Safe Soft Glass:**
   - Avoid wrapping every `ListView` item in `BackdropFilter` (causes jank on mid-range Android). Use `BackdropFilter` selectively on persistent chrome (floating bottom nav, celebration modal, header hero) and use crisp translucent tinted cards with `1px` bright borders and soft shadows inside scrollable feeds.

---

## 4. Client Meeting Agenda (End of Week Decisions Needed)

Before locking implementation of edge cases, confirm these 5 quick points with Mohanned:

1. **Q1 — Soft-Glass Visual Preview (`012`):** Show the interactive Soft-Glass UI prototype (comparing toned-down frosted glass vs the glowing PDF renders) and get thumbs-up on intensity & More icons style.
2. **Q2 — Monthly Challenge Calendar & Grace Day (`008`):**
   - Does every calendar day have a scheduled challenge (30/31 per month), and if a user joins mid-month (e.g., Dec 15), is their denominator `31` (full calendar month) or `remaining days`? *(Recommended: full calendar month for fairness, with a friendly "ابدأ بقوة الشهر القادم" preview card for late joiners + optional 1 earned rest/rescue day per 7-day streak — confirm if he wants earned rescue or strict 30/30).*
3. **Q3 — 10-Hour Challenge Timer (`008`):** What if a user taps `بدء التحدي` at 4:00 PM? 10 hours later is 2:00 AM next day! *(Recommended: allow completion within a 24-hour window from `started_at` after 10h have passed, crediting the day the challenge was started — so late-afternoon starters aren't punished by midnight cutoff!)*
4. **Q4 — Reels Video Hosting (`010`):** Should Reels support direct MP4 upload (max 60s / 30MB to Firebase Storage) + YouTube Shorts link fallback, and should they appear as a horizontal strip on Home + a card in More?
5. **Q5 — Community Anonymous Posting & Notifications (`009`):** Keep anonymous posting option in `الناس` tab (text-only), and confirm default notification batching (e.g., max 1 reaction digest per post per hour so popular posts don't flood phones).
