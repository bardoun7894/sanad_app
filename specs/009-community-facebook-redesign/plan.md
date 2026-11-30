# Implementation Plan: Spec 009 — Community Facebook-Style Redesign & Official Sanad Feed

**Branch:** `feat/2026-12-update-redesign` | **Date:** 2026-11-30 | **Priority:** P1 — Big Update #2 (Weeks 2–3)
**Specs:** [`spec.md`](./spec.md) · [`DESIGN-SOFT-GLASS.md`](../012-soft-glass-ui-redesign/DESIGN-SOFT-GLASS.md) · [`SOUND-AND-MOTION.md`](../012-soft-glass-ui-redesign/SOUND-AND-MOTION.md)

---

## 1. Architecture Overview

Upgrade `lib/features/community/` from a single flat feed with laggy comments into a smooth, dual-tab Soft-Glass social experience while preserving 100% of App Store Guideline 1.2 UGC protections (`community_safety_provider.dart`, EULA gate, report, block) and strict zero-emoji vector design.

---

## 2. Schema, Security Rules & Backend Triggers

### A. Firestore Schema Extensions (Backward-Compatible)
1. **`posts/{postId}`:**
   - `post_source`: `'community' | 'sanad_official'` (missing field treated as `'community'` so all historical posts appear in `الناس`).
   - `image_url`: `string | null` (allowed ONLY when `post_source == 'sanad_official'`).
   - `author_badge_tier`: `'gold' | 'silver' | 'bronze' | null` (stamped from user's `equipped_badge_tier` when `is_anonymous != true`; always `null` for anonymous posts).
   - `reaction_counts`: `{ like, love, care, haha, sad, angry }` (mapped gracefully from legacy `reactions` map when reading old posts).
2. **`posts/{postId}/comments/{commentId}`:**
   - `is_official_reply`: `bool` (default `false`; `true` only from Admin CMS "Reply as Sanad").
   - `author_avatar_url`: `string | null`, `author_badge_tier`: `string | null`.
   - `client_temp_id`: `string | null` (deduplicates optimistic local comment against server snapshot).
   - `created_at_client_ms`: `int` (fallback sort key while `created_at` server timestamp is pending).
3. **`posts/{postId}/user_reactions/{userId}`:**
   - `reaction_type`: `'like' | 'love' | 'care' | 'haha' | 'sad' | 'angry'`, `updated_at`: `Timestamp`.
   - Atomic Firestore transaction toggles/switches user's single active reaction and updates `posts/{postId}.reaction_counts`.

### B. Security Rules (`firestore.rules` & `storage.rules`)
- **`firestore.rules` (`posts/{postId}` create):**
  - Regular user (`!isAdmin()`): MUST have `request.resource.data.author_id == request.auth.uid`, `(!('post_source' in request.resource.data) || request.resource.data.post_source == 'community')`, and `(!('image_url' in request.resource.data) || request.resource.data.image_url == null)`.
  - Admin (`isAdmin()`): may create `post_source == 'sanad_official'` with `image_url`.
- **`firestore.rules` (`posts/{postId}/comments/{commentId}` create):**
  - Regular user (`!isAdmin()`): MUST have `(!('is_official_reply' in request.resource.data) || request.resource.data.is_official_reply == false)`.
- **`storage.rules`:**
  - `match /community_official_images/{allPaths=**}`: `allow read: if true; allow write: if isAdmin() && request.resource.size < 10 * 1024 * 1024 && request.resource.contentType.matches('image/.*');`
- **`firestore.indexes.json`:**
  - Composite index on `posts`: `(post_source ASC, created_at DESC)` and `(post_source ASC, category ASC, created_at DESC)`.

### C. Cloud Functions Notifications (`functions/lib/communityNotifications.js` + `functions/index.js`)
1. `onCommunityCommentCreated` (`posts/{postId}/comments/{commentId}` onCreate):
   - Skips self-comments (`comment.author_id == post.author_id`).
   - Sends private notification to `post.author_id` via top-level `notifications/{id}` + FCM (deep-link `/community/post/{postId}` in `functions/lib/notificationRoute.js`), respecting anonymous posts (never leaks author identity to others) and user mute preferences.
2. `onCommunityReactionWritten` (`posts/{postId}/user_reactions/{userId}` onWrite):
   - Throttled digest via `posts/{postId}.last_reaction_notify_at` (max 1 push per post per 60 minutes) to prevent phone flooding on popular posts.
3. `onOfficialSanadPostCreated` (`posts/{postId}` onCreate where `post_source == 'sanad_official' && notify_users == true`):
   - Sends batched FCM topic (`sanad_official_posts`) push respecting quiet hours (`22:00–08:00`) and iOS wording split (`من سند` vs `من سند ثيرابي`).

---

## 3. Mobile Design (`lib/features/community/`)

1. **Dual-Tab Slideable Architecture (`community_screen.dart`):**
   - Frosted pill segmented bar (`الناس` | `من سند ثيرابي`, auto-mapped via `CoachingWording` to `من سند` on iOS) synced 1:1 with an RTL-aware `PageView` + `SanadMotion` spring thumb glide (`M3`) + `glide` acoustic cue.
   - **`الناس` Tab:** Top Soft-Glass `"شارك ما يدور في بالك..."` composer card (text-only tag; opens `create_post_sheet.dart` with zero image picker, preserving category + anonymous toggle).
   - **`من سند ثيرابي` Tab:** Official verified posts only (no user composer), crisp rounded image with `CachedNetworkImage` + pinch-to-zoom full-screen viewer, reactions, comments, share.
2. **Zero-Lag Optimistic Comments (`community_provider.dart` + `post_detail_sheet.dart`):**
   - Replace static `widget.post` snapshot in `_PostDetailSheet` with a live `StreamProvider.family` watching `posts/{postId}` so comment and reaction counters update in real time.
   - Maintain a local `pendingComments` list keyed by `client_temp_id` (UUID): submitting appends immediately (`<50ms`), triggers `comment` acoustic cue + `M7` slide-in animation, auto-scrolls `ScrollController` to the newest comment, and clears the text field.
   - Use `SnapshotOptions(serverTimestampBehavior: ServerTimestampBehavior.estimate)` in `Comment.fromFirestore` + deduplicate pending items once `client_temp_id` arrives from Firestore.
   - On write failure/timeout, render inline `"تعذّر الإرسال — إعادة المحاولة"` retry chip instead of dropping the comment.
3. **Bespoke Zero-Emoji 6-Reaction Picker (`widgets/reaction_picker_pill.dart`):**
   - 6 bespoke flat-vector SVG icons under `assets/icons/soft_glass/react_{like,love,care,haha,sad,angry}.svg` in Sanad's muted clinical palette.
   - Quick tap toggles `like`; long-press or reaction trigger opens floating frosted pill with staggered spring pop-in (`+25ms`/item, `M4`), `HapticFeedback.selectionClick()` on slide-over, and `reaction` acoustic cue on pick.
   - Post card displays stacked top-3 SVG reaction badges + live count.

---

## 4. Admin Dashboard CMS (`lib/features/admin/`)

1. **Official Sanad Posts CMS (`lib/features/admin/screens/cms/official_posts_management_screen.dart`):**
   - Wired into `admin_dashboard_screen.dart` sidebar under Content/Community.
   - Create / edit / delete `post_source: 'sanad_official'` posts with body text, category tag, image upload (`community_official_images/`), and `"إرسال إشعار للمستخدمين"` (`notify_users`) toggle.
2. **"Reply as Sanad" (`lib/features/admin/screens/moderation_dashboard.dart`):**
   - Inside post moderation detail drawer, add official reply composer that writes to `posts/{postId}/comments` with `is_official_reply: true`, `author_name: 'سند ثيرابي'`, and verified avatar — rendered on mobile with a subtle teal highlight card and verified SVG badge.

---

## 5. Verification & Test Plan

| Layer | Test Target | Assertions |
|---|---|---|
| Firestore Rules | `functions/test/communityRules.test.js` | Non-admin creating post with `image_url` or `post_source: 'sanad_official'` DENIED; non-admin `is_official_reply: true` DENIED; admin ALLOWED. |
| Node Unit | `functions/test/communityNotifications.test.js` | Self-comment ignored; reaction digest throttled to 60 min; anonymous author still notified privately without leaking UID. |
| Flutter Unit | `test/features/community/optimistic_comments_test.dart` | Optimistic append + `client_temp_id` dedupe + failure retry chip; single-reaction atomic switch math. |
| Flutter Widget | `test/features/community/community_dual_tab_test.dart` | Dual-tab slide, text-only composer on `الناس`, no composer on `من سند`, zero raw emojis, Guideline 1.2 report/block intact. |
