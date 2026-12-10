# Tasks: Spec 010 — Sanad Reels (Short Vertical Wellness Videos)

**Branch:** `feat/2026-12-update-redesign` | **Target:** Week 3 (P2)
**Plan:** [`plan.md`](./plan.md) | **Spec:** [`spec.md`](./spec.md)

---

## Phase 1: Dependencies, Schema & Security Rules

- [x] **T010-1** Add `video_player: ^2.9.2` to `pubspec.yaml`, run `flutter pub get`, and verify zero dependency conflicts with `zego_uikit_prebuilt_call` on iOS/Android.
- [x] **T010-2** Add `reels/{reelId}` and `reels/{reelId}/likes/{uid}` rules to `firestore.rules`, `reels/videos/` + `reels/thumbnails/` rules to `storage.rules`, and `(is_published, order, created_at)` index to `firestore.indexes.json`.
- [x] **T010-3** Write Firestore rules tests in `functions/test/reelsRules.test.js`.

## Phase 2: Data Layer & Memory-Safe Controller Pool

- [x] **T010-4** Create `lib/features/reels/models/reel_item.dart` (bilingual `title`/`caption`/`category`, YouTube Shorts parser, duration formatter).
- [x] **T010-5** Create `lib/features/reels/repositories/reels_repository.dart` and `lib/features/reels/providers/reels_provider.dart` (published stream, like toggle, view counter).
- [x] **T010-6** Implement `lib/features/reels/controllers/reel_player_pool.dart` enforcing the 3-controller sliding window (`current - 1 .. current + 1`) with automatic disposal and app-lifecycle / Zego-call pause hooks.

## Phase 3: Mobile Discovery Surfaces & Vertical Player

- [x] **T010-7** Build `lib/features/reels/widgets/home_reels_strip.dart` (9:16 rounded cards, frosted play pill, duration chip, `"عرض الكل"`, zero-state collapse) and place below Daily Challenge & Mood Check-in in `lib/features/home/home_screen.dart`.
- [x] **T010-8** Build `lib/features/reels/screens/reels_player_screen.dart` (full-screen vertical `PageView.builder`, MP4 + YouTube Shorts support, tap pause/play, mute toggle, bespoke SVG like/share actions, calm anti-doomscroll end-card linking to Exercises).
- [x] **T010-9** Register `/reels` route in `lib/routes/app_routes.dart` & `lib/routes/user_router.dart`, wire `سند ريلز` tile in `lib/features/more/more_screen.dart`, and add AR/EN/FR strings in `lib/core/l10n/app_strings*.dart`.

## Phase 4: Admin CMS Reels Management

- [x] **T010-10** Create `lib/features/admin/screens/cms/reels_management_screen.dart` (MP4 upload `<= 30MB` with progress bar, thumbnail upload, YouTube Shorts fallback, AR/EN metadata, publish toggle, sort order) and register in `admin_dashboard_screen.dart` + `app_router.dart`.

## Phase 5: Verification Gate

- [x] **T010-11** Write unit & widget tests under `test/features/reels/` and run `flutter test test/features/reels/` and `flutter analyze`.
