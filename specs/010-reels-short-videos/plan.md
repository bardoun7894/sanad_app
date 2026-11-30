# Implementation Plan: Spec 010 — Sanad Reels (Short Vertical Wellness Videos)

**Branch:** `feat/2026-12-update-redesign` | **Date:** 2026-11-30 | **Priority:** P2 (Week 3)
**Specs:** [`spec.md`](./spec.md) · [`DESIGN-SOFT-GLASS.md`](../012-soft-glass-ui-redesign/DESIGN-SOFT-GLASS.md)

---

## 1. Architecture & Dependency Check

- **Video Playback:** Add `video_player: ^2.9.2` to `pubspec.yaml` (native `AVPlayer` on iOS, `ExoPlayer` on Android — lightweight, zero heavy wrapper bloat, verified compatible with `zego_uikit_prebuilt_call ^4.22.2` and `sdk ^3.10.1`).
- **YouTube Shorts Fallback:** Reuse existing `webview_flutter` / `lib/features/content/screens/youtube_player_screen.dart` embed pattern when `source_type == 'youtube_short'`, keeping playback cleanly inside the 9:16 vertical viewport.
- **Audio & Call Safety:** Immediately pause active `VideoPlayerController` whenever:
  1. App lifecycle enters `paused` / `inactive` (`WidgetsBindingObserver`).
  2. User navigates away from `ReelsPlayerScreen` (`RouteAware` / `dispose`).
  3. An incoming/active Zego call starts (`zegoCallService.isInCall`).
- **Anti-Doomscroll Design:** Finite curated playlist ending with a calm Soft-Glass completion card linking to Breathing Exercises (`exercises_screen.dart`) — zero infinite algorithmic loop.

---

## 2. Data Model, Storage & Security Rules

### A. Firestore Collection (`reels/{reelId}`) & Likes (`reels/{reelId}/likes/{uid}`)
- Fields: `title`, `title_en`, `caption`, `caption_en`, `video_url`, `source_type` (`'storage_mp4' | 'youtube_short'`), `thumbnail_url`, `duration_seconds`, `category`, `category_en`, `is_published`, `order`, `views_count`, `likes_count`, `created_at`, `updated_at`.
- **`firestore.rules`:**
  - `reels/{reelId}`: `allow read: if isAuthenticated() && (resource.data.is_published == true || isAdmin()); allow write: if isAdmin();`
  - `reels/{reelId}/likes/{uid}`: `allow read: if isAuthenticated(); allow write: if isOwner(uid) || isAdmin();`
  - Allow atomic increment of `views_count` / `likes_count` either via a lightweight Cloud Function (`toggleReelLike` / `recordReelView`) or guarded transaction to prevent abuse.
- **`storage.rules`:**
  - `match /reels/videos/{allPaths=**}`: `allow read: if true; allow write: if isAdmin() && request.resource.size <= 35 * 1024 * 1024 && request.resource.contentType.matches('video/.*');`
  - `match /reels/thumbnails/{allPaths=**}`: `allow read: if true; allow write: if isAdmin() && request.resource.size <= 5 * 1024 * 1024 && request.resource.contentType.matches('image/.*');`
- **`firestore.indexes.json`:**
  - Composite index on `reels`: `(is_published ASC, order ASC, created_at DESC)`.

---

## 3. Mobile Feature Structure (`lib/features/reels/`)

1. **`models/reel_item.dart`:** Immutable model with `localizedTitle(context)`, `localizedCaption(context)`, `localizedCategory(context)`, and `formattedDuration` (`0:45`).
2. **`repositories/reels_repository.dart` & `providers/reels_provider.dart`:**
   - Streams published reels ordered by `order ASC, created_at DESC`.
   - Manages like state + optimistic toggle + view counter.
3. **Memory-Safe Controller Pool (`controllers/reel_player_pool.dart`):**
   - Strictly keeps at most **3 active controllers** (`current - 1`, `current`, `current + 1`); disposes every controller where `|index - current| > 1` so mid-range Android devices never OOM when swiping 20+ videos.
   - Pre-initializes `current + 1` muted at frame 0 for instant zero-flash vertical transitions.
4. **UI Surfaces (Zero-Emoji, Soft-Glass Chrome):**
   - `widgets/home_reels_strip.dart`: Horizontal strip on `HomeScreen` placed *below* Daily Challenge & Mood Check-in (`112×184dp` rounded 9:16 thumbnails, frosted play pill, duration chip, 2-line title, `"عرض الكل"` button). Hides cleanly when 0 reels are published.
   - `screens/reels_player_screen.dart` (route `/reels`, optional `initialReelId`): Vertical `PageView.builder` with tap-to-pause/play fade overlay, mute toggle, bespoke SVG like/share/sound icons, bilingual caption expand, and calm end-of-playlist reflection card linking to Exercises.
   - Entry tile in `lib/features/more/more_screen.dart` Content grid (`سند ريلز` with bespoke vertical-play duotone SVG icon).

---

## 4. Admin CMS (`lib/features/admin/screens/cms/reels_management_screen.dart`)

- Tab/screen inside Admin Dashboard CMS (`admin_dashboard_screen.dart` + `app_router.dart`).
- Supports two sources:
  1. **Direct MP4 Upload** (client-side validation: `.mp4`/`.mov`, `<= 30MB`, upload progress bar to `reels/videos/` + poster thumbnail upload to `reels/thumbnails/`).
  2. **YouTube Shorts URL** fallback (parses video ID & auto-fills default poster thumbnail).
- Bilingual fields (`title`, `title_en`, `caption`, `caption_en`, `category`, `category_en`), `duration_seconds`, `order`, and `is_published` switch.

---

## 5. Verification & Test Plan

| Layer | Test Target | Assertions |
|---|---|---|
| Firestore Rules | `functions/test/reelsRules.test.js` | Unpublished reels hidden from non-admins; non-admin writes DENIED; admin CRUD ALLOWED. |
| Flutter Unit | `test/features/reels/reel_pool_and_model_test.dart` | Windowed pool keeps `<= 3` controllers and disposes `|i - current| > 1`; bilingual localization & YouTube Shorts ID parsing work. |
| Flutter Widget | `test/features/reels/reels_strip_and_endcard_test.dart` | Home strip hides when empty, renders 9:16 cards when populated, displays calm anti-doomscroll end-card after final reel. |
| Manual Smoke | iOS + Android | Swipe 5 MP4 reels, toggle mute/pause, background app → audio stops immediately; exit → zero leaked codecs. |
