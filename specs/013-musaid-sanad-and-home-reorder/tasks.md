# Tasks 013 — Musaid Sanad & Home Reorder

- [x] T01: Convert transparent mascot WebM videos to lightweight animated WebP + static fallbacks in `assets/mascot/` and register in `pubspec.yaml`
- [x] T02: Build `musaid_config.dart`, `musaid_suggestion.dart`, `musaid_guidance_result.dart` with full AR + EN defaults & Sudan emergency constants
- [x] T03: Build `musaid_local_matcher.dart` (spam/abuse filter, local Arabic/Sudanese/English crisis keyword detector, local JSON intent matcher) + comprehensive unit tests
- [x] T04: Build `musaid_service.dart` & `musaid_provider.dart` (cascade pipeline, daily quota 1/5, anti-repeat exercise selection, post-mood once/day logic, first-use coin, 3x/week therapist suggestion, anonymous analytics, risk alert creation)
- [x] T05: Build UI widgets & screens: `MusaidMascot`, `MusaidHomeCard` (no mascot), `MusaidPostMoodCard`, `MusaidSafetyView`, `MusaidSanadScreen` (Stages 2–5) + routes `/musaid-sanad`
- [x] T06: Reorder `HomeScreen` (Musaid under MoodSelector; Book Therapist card moved down replacing Upcoming Session card; Upcoming Session removed)
- [x] T07: Remove AI Chat tile from `UserChatListScreen` (keep Sanad Support only) & update `notification_destination_picker.dart`
- [x] T08: Remove `سند ريلز` tab from `ClinicSidebar`; add `مساعد سند` tab + `MusaidSanadAdminScreen` + `MusaidCardEditorScreen` (AR+EN live preview, quotas, cost cap, suggestions CRUD, risk alerts log without message text)
- [x] T09: Add Cloud Functions (`classifyMusaidInput`, `awardMusaidFirstUseCoin`, `onMusaidRiskAlertCreated`, `sendMusaidNextDayFollowUps`) + Firestore rules + Node tests
- [x] T10: Add Flutter unit & widget tests for Musaid local matcher, Home layout order, AI chat removal, Admin sidebar cleanup
