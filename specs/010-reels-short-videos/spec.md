# Feature Specification: Sanad Reels (Short Vertical Wellness Videos)

**Feature Branch**: `feat/2026-12-update-redesign` (Spec `010`)
**Created**: 2026-11-30
**Status**: Draft — Planned (Priority P2, Week 3)
**Input**: Client PDF Item 4 ("إضافة reels فيديوهات مع مكان عرض مناسب في التطبيق").

---

## UX Placement Architecture (Mode B UX Delta)

Where should Reels live so they drive healthy discovery without turning Sanad into an addictive doomscroll app?
1. **Primary Discovery Surface — Home Screen Horizontal Preview Strip (`سند ريلز`):**
   - Placed below Today's Challenge & Mood Check-in (so core habit comes first!).
   - Shows 3–4 vertical 9:16 rounded thumbnail cards (`110×180dp`) with play pill, duration (`0:45`), and concise 2-line Arabic/English title + `"عرض الكل"` link.
   - Tapping any card opens the full-screen vertical Reels Player starting at that video.
2. **Secondary Persistent Entry — More → Content Grid (`سند ريلز`):**
   - Clean tile inside the redesigned More → Content section alongside `المدونة`, `سند بودكاست`, `التمارين`, and `سند تيوب`.
3. **Ethical Anti-Doomscroll Guardrail (`Hooked §1`):**
   - Finite curated playlist (no algorithmic infinite loop); after reaching the last reel, displays a calm end-card: *«شاهدت جميع المقاطع الحالية — جرّب تمرين تنفس هادئ الآن»* with a direct link to Exercises.

---

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Watch & Swipe Vertical Wellness Reels (Priority: P1)

A user taps a Reel thumbnail from Home or More and enters a full-screen 9:16 vertical player (`PageView.builder`, vertical swipe) with smooth autoplay, tap-to-pause/play, mute toggle, bilingual title/caption overlay, like/save/share actions, and clean video controller disposal so memory never leaks.

**Independent Test**: Open Reels from Home strip → swipe through 5 reels → pause/mute/like/share → exit back to Home → verify audio stops immediately and no active video controllers remain in memory.

**Acceptance Scenarios**:
1. **Given** a published Reel uses an uploaded MP4/HLS video URL, **When** user opens it, **Then** it plays smoothly full-screen with minimal buffering indicator and preloads the next item (`index + 1`) while disposing items >1 away (`|i - current| > 1`).
2. **Given** a Reel uses a YouTube Shorts URL fallback, **When** user opens it, **Then** it plays cleanly inside the vertical viewport without leaving the app.
3. **Given** user navigates away or backgrounds the app, **When** lifecycle pauses, **Then** playback and audio pause immediately.
4. **Given** user taps Share, **Then** OS share sheet shares the Reel title + Sanad app link.

---

### User Story 2 - Admin CMS Reels Management (`lib/features/admin/`) (Priority: P1)

Admin opens Content Management → **Reels (`الريلز`)** tab in the Flutter Web Admin Dashboard to upload a vertical MP4 video (recommended ≤60s, max 30MB, Firebase Storage `reels/videos/`), upload or auto-pick a poster thumbnail (`reels/thumbnails/`), enter AR/EN title, caption, tags, order, and publish/unpublish toggle.

**Independent Test**: Upload a 15-second vertical MP4 in Admin Dashboard with AR/EN titles → toggle Published → verify it appears in the Home `سند ريلز` strip on mobile within seconds and plays with sound.

---

## Data Contract

### Firestore Collection: `reels/{reelId}`
- `title`: `string` (AR)
- `title_en`: `string` (EN)
- `caption`: `string` (AR, optional)
- `caption_en`: `string` (EN, optional)
- `video_url`: `string` (Firebase Storage MP4/HLS or YouTube Shorts URL)
- `source_type`: `'storage_mp4' | 'youtube_short'`
- `thumbnail_url`: `string`
- `duration_seconds`: `int`
- `category`: `string` / `category_en`: `string`
- `is_published`: `bool`
- `order`: `int`
- `views_count`: `int`
- `likes_count`: `int`
- `created_at`: `Timestamp`

### Security Rules
- `reels/{reelId}`: `allow read: if isAuthenticated() && (resource.data.is_published == true || isAdmin()); allow write: if isAdmin();`
- `reels/{reelId}/likes/{uid}`: `allow read: if isAuthenticated(); allow write: if isOwner(uid);` (with Cloud Function or transaction updating `likes_count`).

### Dependencies
- Check `pubspec.yaml` for `video_player` (and `chewie` or lightweight custom overlay); keep bundle impact minimal and test on both iOS (AVPlayer) and Android (ExoPlayer).
