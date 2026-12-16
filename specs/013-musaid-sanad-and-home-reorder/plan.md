# Plan 013 — Musaid Sanad Technical Implementation Plan

## 1. Architecture Overview

```
lib/features/musaid_sanad/
  models/
    musaid_config.dart          # Firestore musaid_config/default (AR+EN copy, quotas, toggles, cost cap)
    musaid_suggestion.dart      # Pre-built suggestion + mapped steps (AR+EN, schedule, clicks, helpfulness)
    musaid_guidance_result.dart # Output model (category, empathy, summary, primaryStep, alternatives, isDanger)
  services/
    musaid_local_matcher.dart   # Zero-cost pipeline: spam filter -> local crisis detector -> JSON/card matcher
    musaid_service.dart         # Orchestrates local pipeline, daily quota check, Cloud Function classifier fallback, analytics, first-use coin, risk alert
  providers/
    musaid_provider.dart        # Riverpod providers for config stream, active session state, post-mood follow-up, anti-repeat history
  widgets/
    musaid_mascot.dart          # Transparent animated WebP player (respects disableAnimations -> static WebP)
    musaid_home_card.dart       # Home screen teal card (NO mascot, input, privacy line, 3 chips, gold More button)
    musaid_post_mood_card.dart  # Post-mood dismissible card (max 1x/day/mood, celebrates positive moods)
    musaid_safety_view.dart     # Hardcoded Sudan emergency numbers + direct Support/Specialist buttons
  screens/
    musaid_sanad_screen.dart    # Unified flow hosting Stages 2 (More), 3 (Analyzing), 4 (Guidance), 5 (Follow-up) & Safety

lib/features/admin/screens/
  musaid_sanad_admin_screen.dart      # Admin tab: KPIs, Suggestions Table, Quota/Cost Settings, Risk Alerts Log
  musaid_card_editor_screen.dart      # Full AR+EN live-preview Card Editor & feature toggles

functions/
  lib/musaidSanad.js            # Server logic: classifyMusaidInput (flash-lite, <=80 tokens, cap check),
                                # createMusaidRiskAlert (notifies admins with client name ONLY),
                                # claimMusaidFirstUseCoin (idempotent +1 gold coin),
                                # sendMusaidNextDayFollowUps (scheduled daily template notifications)
```

## 2. Firestore Data Model

| Collection / Doc | Purpose | Access |
|---|---|---|
| `musaid_config/default` | Bilingual card copy (AR/EN), visible home suggestion IDs, quotas (`freeDailyLimit: 1`, `premiumDailyLimit: 5`), `monthlyCostCapUsd`, `classifierModel`, feature toggles (`enabled`, `postMoodEnabled`, `nextDayFollowUpEnabled`, `firstUseCoinEnabled`, `voiceInputEnabled: false`), `categoryTemplates` (AR/EN empathy + summary + steps) | Public read; Admin write |
| `musaid_suggestions/{id}` | Pre-built suggestion cards (`titleAr`, `titleEn`, `category`, `iconName`, `scheduleWindow`, `primaryStep`, `alternativeSteps`, `isActive`, `order`, `clicks`, `helpfulYes`, `helpfulNo`) | Public read; Admin write; Auth users increment counters via CF or constrained rules |
| `musaid_usage_daily/{uid}_{YYYY-MM-DD}` | Daily AI free-text call counter + last suggested exercise ID + post-mood shown map | Owner read/write (or CF write) |
| `musaid_monthly_stats/{YYYY-MM}` | Aggregate anonymous counters: `totalUses`, `todayUses`, `aiCalls`, `estimatedCostUsd`, `conversions`, `categoryCounts` | Admin read; CF write |
| `musaid_events/{id}` | Anonymous event log (`type`, `category`, `suggestionId`, `helpful`, `feelingAfter`, `createdAt`) — **NO user free text** | Auth create (validated no free-text); Admin read |
| `musaid_risk_alerts/{id}` | Crisis alerts (`userId`, `userName`, `status: 'new'|'contacted'|'contained'`, `createdAt`, `updatedAt`) — **NO message content** | Auth create (strict schema); Admin read/update |
| `musaid_followup_queue/{uid}_{YYYY-MM-DD}` | Next-day follow-up queue (`userId`, `category`, `sendAfter`, `sent`, `createdAt`) | Owner create; Admin/CF read/update |

## 3. Zero-Waste AI Cascade Detail

```
User Input (from Home card or More screen)
  │
  ├─► (A) Tapped Suggestion Card? ──► YES ──► Instant template response (0 tokens, unlimited)
  │
  ├─► (B) Spam / Abuse / Too Short / Repeated? ──► YES ──► Gentle local prompt (0 tokens, 0 quota)
  │
  ├─► (C) Local Crisis Keyword Match (AR/Sudanese/EN)? ──► YES ──► Safety Screen + Risk Alert (0 tokens, 0 quota)
  │
  ├─► (D) Local JSON Keyword / Synonym Match against Suggestions & Categories? ──► YES ──► Instant template response (0 tokens, 0 quota)
  │
  ├─► (E) Normalized Cache Hit (local/memory)? ──► YES ──► Instant cached category template (0 tokens, 0 quota)
  │
  └─► (F) Last-Resort AI Classifier (`classifyMusaidInput` CF)
         ├─ Check monthlyCostCapUsd & daily user quota (1 Free / 5 Premium)
         ├─ Truncate input to 300 chars, temperature 0.1, maxOutputTokens 80, no history
         ├─ Parse closed-set JSON category -> map to pre-configured dashboard template
         └─ If category == 'danger' -> Safety Screen + Risk Alert
```

## 4. Mascot Assets Strategy
- Convert all 4 `-rgba.webm` transparent mascot videos into 260×260 14fps full-alpha animated `.webp` files in `assets/mascot/` (`mascot_listening.webp`, `mascot_searching.webp`, `mascot_guidance.webp`, `mascot_celebration.webp`) plus 4 static `.webp` fallbacks.
- `MusaidMascot` widget checks `MediaQuery.of(context).disableAnimations`: renders animated WebP normally, static WebP when reduced motion is enabled. No circular clip or frame.

## 5. Home, Messages & Admin Cleanups
- `lib/features/home/home_screen.dart`:
  - Insert `MusaidSanadHomeCard` + `MusaidPostMoodCard` directly below `MoodSelector`.
  - Move `HomeBookTherapistCard` down to where `SessionCard` used to be, and remove `SessionCard` from Home.
- `lib/features/chat/screens/user_chat_list_screen.dart`:
  - Remove `_AiChatTile` (AI Chat). Keep `_SupportChatTile` (Sanad Support) and therapist chats.
- `lib/features/admin/widgets/clinic_sidebar.dart`:
  - Remove `/admin/cms/reels` (`سند ريلز`) sidebar item.
  - Add `/admin/musaid-sanad` (`مساعد سند`) sidebar item (with badge if unreviewed risk alerts exist).
- `lib/features/admin/widgets/notification_destination_picker.dart`:
  - Replace `/chat` («المحادثة الذكية») with `/musaid-sanad` («مساعد سند») and add `/chat/support` («دعم سند»).
