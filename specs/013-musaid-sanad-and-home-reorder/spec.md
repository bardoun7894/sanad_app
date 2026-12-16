# Spec 013 — Musaid Sanad (مساعد سند), Home Layout Reorder, AI Chat Removal & Reels Admin Cleanup

**Date:** 2026-12-16
**Sources:**
- `specs/2026-12-16-mohaned-updates/musaid-sanad-developer-package/01-spec/DEVELOPER_SPEC_MUSAID_SANAD.md`
- `specs/2026-12-16-mohaned-updates/musaid-sanad-developer-package/README.md`
- WhatsApp voice notes `108236` & `108237` (Mohaned Rahma, 2026-12-16)
- Mockups: `02-stage-images/*`, `03-mascot-stage-images/*`, `04-mascot-videos/*`, `05-dashboard/*`

---

## 1. Objective

Introduce **«مساعد سند» (Sanad Assistant)** — an intelligent, cost-controlled, mascot-guided routing assistant inside Sanad that helps users express how they feel (via pre-built suggestions or free text) and immediately guides them to an existing in-app step (Exercise, My Journal, Anonymous Community, Sanad Support, or Specialist Booking). It is strictly guidance/routing — **never diagnosis, prescription, or clinical therapy**.

---

## 2. Core Functional Requirements

### FR-1: Home Screen Layout Reorder
- Place **`MusaidSanadHomeCard`** directly under «كيف تشعر اليوم؟» (`MoodSelector`), taking the previous slot of «احجز جلسة مع أخصائي» (`HomeBookTherapistCard`).
- Move **`HomeBookTherapistCard`** down to replace the «جلساتك القادمة» (`SessionCard`) section.
- **Permanently remove** «جلساتك القادمة» (`SessionCard`) from `HomeScreen`.
- Remaining Home order stays intact: Daily Challenge → Daily Quote → Recommended Exercise/Content → Book Specialist Card → Sanad Reels → Blog / Podcast / Sanad Tube → Promo Carousel.
- **Home Card Appearance**:
  - Sanad primary teal gradient (`AppColors.primary`), matching existing card corners & typography.
  - **NO mascot on the Home card** (keeps Home clean; mascot appears ONLY inside the Musaid flow after user taps/types).
  - Title: `مساعد سند` / `Sanad Assistant` (editable from Admin Dashboard in AR + EN).
  - Prompt: `شنو محتاج هسي؟ اكتب إحساسك` / `What do you need right now? Write how you feel` — always neutral/open, never presuming a state.
  - Free-text input placeholder: `مثال: قلقان وما قادر أنوم...` / `Example: Anxious and can't sleep...`.
  - Privacy line under input: `كلامك ما بيتنشر ولا بيظهر باسمك` / `Your words are never posted or shown with your name`.
  - 3 visible tappable suggestion chips (default: `قلق وتفكير زائد`, `ما قادر أنوم`, `مشاكل مع شريكي` — customizable & time/season-aware via Admin Dashboard).
  - Gold **`المزيد` / `More`** button opening the full suggestions screen.

### FR-2: Musaid Sanad 5-Stage Experience & Animated Mascot
- Mascot appears **only inside** Musaid Sanad (Stages 2–5 & Safety Screen), blended directly without any circle/border, using transparent animated WebP converted from the approved `04-mascot-videos/*-rgba.webm` assets, falling back to static transparent WebP when `MediaQuery.disableAnimations` is enabled.
- **Stage 2 — More Suggestions Screen**:
  - Header + animated listening mascot (`mascot_listening.webp`), subtitle `اختار الأقرب لإحساسك، أو اكتب بكلماتك`.
  - Top free-text input (`اكتب إحساسك هنا...`) + privacy line.
  - Scrollable list of 10+ white suggestion cards with icons (editable/reorderable from Admin Dashboard).
- **Stage 3 — Waiting / Analyzing Screen**:
  - Displays user's input text + laptop-typing mascot (`mascot_searching.webp`, laptop only — no side booking icons) + `مساعد سند بيجهز ليك خطوة مناسبة` + `خصوصية تامة، وبدون حكم`.
- **Stage 4 — Guidance Screen**:
  - Empathetic mascot (`mascot_guidance.webp`) + `سمعتك، وشكراً لثقتك`.
  - Warm non-diagnostic summary (matching user's gender if known from profile, simple Arabic with light Sudanese warmth or English when EN locale is active).
  - **1 prominent Primary Step** + **2 Alternative Steps**, linking **strictly** to real existing app destinations (`exercises`, `journal`, `community`, `userSupportChat`, `therapists`). Never invents fake content titles.
  - Anti-repeat rule: avoid recommending the exact same exercise on consecutive days when an alternative exists.
  - Small disclaimer: `الإرشاد لا يشخّص حالتك، بل يقترح خطوة مناسبة`.
  - `فادتني؟` (`Was this helpful?`) feedback buttons (`نعم` / `لا`) feeding Admin Dashboard effectiveness metrics.
- **Stage 5 — Post-Exercise Follow-Up**:
  - Shown after completing a Musaid-recommended exercise: celebration mascot (`mascot_celebration.webp`) + `هديت شوية؟` (`Feeling calmer?`) with 3 choices: `أيوه، أهدى` / `شوية بس` / `لسه متوتر`.
  - Optional next steps: `اكتب سطرين في مذكرتي`, `شارك مجهول في المجتمع`, `اتكلم مع دعم سند`.
  - Gentle conversion CTA when user feels better: `عايز خطة أسبوع كاملة على نفس الموضوع؟` → `/subscription` (no prices displayed inside Musaid).

### FR-3: Zero-Waste AI & Cost Control Pipeline (Mandatory)
Per `DEVELOPER_SPEC_MUSAID_SANAD.md` and voice note `108237`, AI is strictly the **last resort**:
1. **Pre-built Cards & Suggestions**: 0 AI calls, 0 tokens, **unlimited** for all users. Directly mapped to dashboard-configured response & steps.
2. **Local Spam / Abuse / Repetitive Filter**: Runs locally before AI; rejects gibberish/spam/abusive repeats without calling AI and without consuming daily quota.
3. **Local Crisis / Danger Detector**: Runs locally BEFORE AI, 0 tokens, does NOT consume quota. Triggers Safety Screen immediately (see FR-4).
4. **Local JSON & Card Keyword Matcher + Normalized Cache**: Matches free text against dashboard suggestions, local Arabic/Sudanese/English intent keyword dictionary, and cached normalized inputs BEFORE any AI call.
5. **Last-Resort Lightweight Classifier AI**:
   - Invoked ONLY when steps 1–4 do not match.
   - Input capped at **300 chars**, output capped at **80 tokens**, **zero conversation history**, low temperature (`0.1`), cheap classifier model (`gemini-2.5-flash-lite` / configurable in Admin).
   - Returns ONLY a closed-set JSON category: `anxiety | sleep | relationships | loneliness | stress | sadness | anger | other | danger`.
   - All user-facing empathetic copy and steps come from pre-configured dashboard templates (AR + EN).
6. **Daily Quotas & Monthly Cost Cap**:
   - Pre-built cards/suggestions: **Unlimited** for everyone.
   - AI free-text calls: **1/day Free**, **5/day Premium** (configurable from Admin).
   - Monthly cost ceiling (USD) configured in Admin: when exceeded, free-text AI gracefully pauses while pre-built suggestions remain 100% available.
   - **No voice input** in this release (locked/disabled in Admin Editor per Mohaned's decision).

### FR-4: Crisis / Danger Protocol (Sudan Emergency Numbers + Privacy-Safe Admin Alert)
- Triggered immediately via local keyword detection (or classifier `danger` fallback) on self-harm / suicide / immediate danger indicators.
- Stops normal guidance immediately: **NO exercises, NO subscription/booking sales CTA, NO diagnosis/therapy**.
- Shows Safety Screen with mascot and **hardcoded pre-approved fixed response** (never model-generated on the fly):
  - Approved Sudan numbers (verified 2026-12-14):
    - `999` — طوارئ عامة (شرطة/إسعاف/إطفاء)
    - `333` — الإسعاف المركزي (ولاية الخرطوم)
    - `66622` — الخط الساخن للدعم النفسي والاجتماعي (وزارة الصحة ومنظمة الصحة العالمية، الأحد–الخميس 8 صباحاً–8 مساءً)
    - `1700` — جمعية تنظيم الأسرة السودانية (الدعم النفسي والعنف الأسري)
    - `9696` — حماية الأسرة والطفل
  - For users outside Sudan: general emergency guidance for their country.
  - Two direct action buttons: `اتكلم مع دعم سند الآن` (`/chat/support`) & `احجز جلسة عاجلة مع أخصائي` (`/therapists`).
- **Immediate Admin Alert (Privacy-Safe)**:
  - Writes to `musaid_risk_alerts` with `userId`, `userName`, `createdAt`, `status: 'new'` (`new` / `contacted` / `contained`), and notifies admins immediately.
  - **NEVER includes raw crisis message text in the alert notification or admin alert list**.

### FR-5: Post-Mood-Log Card, First-Use Gold Coin, Next-Day Follow-Up & Conversion Funnel
- **Post-Mood Card**: After logging a mood on Home, display a compact dismissible Musaid card tailored to that exact mood (max **1x/day per mood**, always includes `لا، شكراً`). Positive moods (`happy`/`calm`) celebrate and invite gratitude/journaling/sharing instead of calming exercises.
- **First-Use Gold Coin**: Award **+1 gold coin** once per user on their very first Musaid Sanad interaction (idempotent, server/Firestore guarded).
- **Next-Day Follow-Up**: Record lightweight `musaid_followup_queue` entry (category + timestamp, no raw text); scheduled Cloud Function sends 1 gentle template notification the next day (0 AI calls).
- **3x Weekly Repeat Suggestion**: If the user lands in the same non-positive category 3 times within 7 days, gently suggest booking a specialist session for that topic.

### FR-6: Remove AI Chat from Messages Tab
- Remove `_AiChatTile` («دردشة AI») from `UserChatListScreen` so Messages shows **Sanad Support (`دعم سند`)** (and Personal Therapist chats when applicable) only.
- Update `notification_destination_picker.dart` so the AI destination routes to Musaid Sanad (`/musaid-sanad`) and add Sanad Support (`/chat/support`).

### FR-7: Admin Dashboard Updates
1. **Remove «سند ريلز» (`Sanad Reels`)** tab from `ClinicSidebar` (Reels are synced directly from YouTube).
2. **Add «مساعد سند» (`Musaid Sanad`)** tab in `ClinicSidebar` (`/admin/musaid-sanad`):
   - **4 KPI Cards**: Today's Usage, Smart Free-Text Calls, Estimated Monthly Cost ($), Conversions (Subscription/Booking).
   - **Suggestions & Steps Table**: Arabic/English label, mapped primary step, clicks count, `فادتني؟` helpfulness %, active toggle, time-of-day/season rule, Add/Edit/Delete.
   - **Quota & Cost Settings Panel**: Free daily limit (1), Premium daily limit (5), Cards unlimited badge, Monthly cost cap ($), Classifier model selector, Save button.
   - **Full Bilingual Card Editor (AR + EN)** with Live Preview & Controls: Title, Question, Input Placeholder, Privacy Line, 3 Visible Home Suggestions, Mapped Step, Display Schedule (`all_day` / `morning` / `evening` / `night` / `exams`), Home Order, toggles (Card Enabled, Post-Mood Card, Next-Day Follow-Up, First-Use Gold Coin, Voice Input locked/disabled), Save & Publish button.
   - **Crisis / Risk Alerts Log**: Client name, timestamp, status (`جديد` / `تم التواصل` / `تم الاحتواء`), status update actions, and 1-click "Message via Support" button — **never showing message text**.

---

## 3. Policy & Quality Constraints
- **iOS Apple Coaching Wording Split**: Respect `isAppleCoachingBuild` across all new Arabic & English strings (`أخصائي/معالج` vs `مدرب/مرشد` on iOS).
- **Bilingual AR (RTL) + EN (LTR)**: Full English version of Musaid card, suggestions, stages, safety screen, and dashboard editor.
- **Privacy**: Never store raw user free-text in admin analytics reports or risk alert notifications.
