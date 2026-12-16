# December 16, 2026 — Mohaned Updates Master Roadmap & Traceability Matrix

**Prepared:** 2026-12-16
**Client:** Mohaned Rahma (`219692442595369@lid`)
**Branch:** `feat/2026-12-update-redesign` → merged into `master`

---

## 1. Sources Audited (100% Coverage)

### WhatsApp Messages & Voice Notes (Dec 12–16, 2026)
| Msg ID | Date | Type | Key Requirement / Finding | Status |
|---|---|---|---|---|
| `108031` | Dec 14 | Voice | Admin AI panel wasn't giving data / Gemini error fallback | Implemented & verified (`gemini_service.dart` fallback + `ai_assistant_panel.dart` consent filter) |
| `108034`, `108204`, `108210` | Dec 14 & 16 | Voice + Text | Push notifications deep-linking directly to articles, exercises, payment/subscriptions, therapists, bookings, or external URLs | Implemented & verified (`notification_destination_picker.dart`, `broadcast_notification_dialog.dart`, `clinic_patient_profile_screen.dart`, including `/musaid-sanad`) |
| `108104–108114` | Dec 15 | Images + Text | Reels disappeared when YouTube RSS returned 503 | Implemented & verified via Firestore-backed YouTube Shorts sync (`youtubeShortsSync.js`, `youtube_shorts_feed_service.dart`) |
| `108228`, `108233` | Dec 16 | Text + ZIP | `ابديت-التطبيق.zip` — Therapist ratings (5-review minimum, post-session modal, anonymous/first-name, profile breakdown, Card A/B redesign, admin comment-only moderation) | Implemented & verified (**Spec 014**) |
| `108234`, `108236`, `108237` | Dec 16 | ZIP + 2 Voice Notes | `musaid-sanad-developer-package (1).zip` — Musaid Sanad 5-stage animated mascot flow, **strict zero-waste AI cascade** (cards + JSON match first, AI classifier last resort), Home layout reorder (remove Upcoming Sessions), delete AI Chat from Messages, delete Sanad Reels tab from Admin, Sudan crisis numbers & name-only admin risk alerts, full AR+EN Admin editor | Implemented & verified (**Spec 013**) |

---

## 2. Spec & Implementation Matrix

| Workstream | Spec / Plan / Tasks | Scope |
|---|---|---|
| **Workstream A (Dec 15–16 Ready Fixes)** | Included in roadmap | YouTube Shorts sync (CF + Flutter), Admin Notification Deep-Link Picker, AI Consent Filter & Gemini fallback |
| **Workstream B (Spec 013)** | [`013 spec`](013-musaid-sanad-and-home-reorder/spec.md) · [`plan`](013-musaid-sanad-and-home-reorder/plan.md) · [`tasks`](013-musaid-sanad-and-home-reorder/tasks.md) | Musaid Sanad (mobile + animated WebP mascot + local-first AI cascade + Sudan safety protocol + post-mood card + first-use coin + next-day follow-up), Home reorder, AI Chat removal, Admin Musaid tab & Editor, Admin Reels tab removal |
| **Workstream C (Spec 014)** | [`014 spec`](014-therapist-ratings-and-cards/spec.md) · [`plan`](014-therapist-ratings-and-cards/plan.md) · [`tasks`](014-therapist-ratings-and-cards/tasks.md) | Post-session rating screen, 5-review minimum threshold (`جديد في سند ثيرابي`), Card A (list) & Card B (profile), Rating breakdown + therapist reply, Admin comment-only moderation with mandatory reason, Cloud Function aggregator + Firestore rules |

---

## 3. Merge & Verification Strategy
1. Run `flutter test` & `npm test` (in `functions/`) on all existing + new tests.
2. Run `flutter analyze` with zero errors.
3. Commit cleanly on `feat/2026-12-update-redesign`, merge into `master`, and verify clean git state.
