# Tasks: Spec 009 — Community Facebook-Style Redesign & Official Sanad Feed

**Branch:** `feat/2026-12-update-redesign` | **Target:** Weeks 2–3 (P1 — Big Update #2)
**Plan:** [`plan.md`](./plan.md) | **Spec:** [`spec.md`](./spec.md)

---

## Phase 1: Schema, Security Rules & Notification Triggers

- [ ] **T009-1** Update `lib/features/community/models/post.dart` (`Post` and `Comment`) to add backward-compatible `postSource`, `imageUrl`, `authorBadgeTier`, `reactionCounts` (6 types), `isOfficialReply`, `clientTempId`, and `ServerTimestampBehavior.estimate` parsing.
- [ ] **T009-2** Harden `firestore.rules` for `posts` and `comments` (block non-admin `image_url`, `post_source == 'sanad_official'`, and `is_official_reply == true`), add `community_official_images/` rule in `storage.rules`, and add `posts` composite indexes in `firestore.indexes.json`.
- [ ] **T009-3** Write Firestore rules tests in `functions/test/communityRules.test.js` verifying text-only user enforcement and admin privileges.
- [ ] **T009-4** Create `functions/lib/communityNotifications.js` and export `onCommunityCommentCreated`, `onCommunityReactionWritten` (60-min digest throttle), and `onOfficialSanadPostCreated` in `functions/index.js`; update `functions/lib/notificationRoute.js` + `lib/core/services/notification_routing.dart` for post deep-linking.
- [ ] **T009-5** Write Node unit tests in `functions/test/communityNotifications.test.js`.

## Phase 2: Optimistic Comments & Atomic 6-Reaction Engine

- [ ] **T009-6** Refactor `lib/features/community/repositories/community_repository.dart` with:
  - Filtered streams (`getPeoplePostsStream()`, `getOfficialPostsStream()`).
  - Atomic Firestore transaction `toggleReaction(postId, userId, reactionType)` keeping `reaction_counts` strictly consistent.
  - `addComment` accepting `clientTempId` + `created_at_client_ms` fallback.
- [ ] **T009-7** Upgrade `lib/features/community/providers/community_provider.dart` with live single-post stream (`postByIdProvider`) and optimistic pending-comment queue with retry-on-error and `client_temp_id` deduplication.
- [ ] **T009-8** Create 6 bespoke zero-emoji flat-vector SVG reaction assets under `assets/icons/soft_glass/react_{like,love,care,haha,sad,angry}.svg`.
- [ ] **T009-9** Build `lib/features/community/widgets/reaction_picker_pill.dart` with staggered spring pop-in (`M4`), slide-to-select haptics, `reaction` acoustic cue, and stacked top-3 SVG reaction summary bar.

## Phase 3: Mobile Dual-Tab Slideable UI

- [ ] **T009-10** Redesign `lib/features/community/community_screen.dart` with frosted top pill switcher (`الناس` | `من سند ثيرابي`, iOS `CoachingWording` aware) synced with RTL-aware `PageView`, text-only `"شارك ما يدور في بالك..."` composer on `الناس`, and verified official feed with pinch-to-zoom image viewer on `من سند ثيرابي`.
- [ ] **T009-11** Upgrade `lib/features/community/widgets/post_card.dart` and `create_post_sheet.dart` to integrate `BadgeAvatarFrame` (for non-anonymous posts), zero image picker for regular users, Soft-Glass card styling, and preserved Guideline 1.2 report/block menus.
- [ ] **T009-12** Upgrade post detail & comment sheet so new comments appear in `<50ms` with `M7` slide-in animation, auto-scroll, `comment` acoustic cue, official verified reply highlight card, and inline retry chip on offline errors.

## Phase 4: Admin Dashboard CMS & Official Replies

- [ ] **T009-13** Create `lib/features/admin/screens/cms/official_posts_management_screen.dart` (CRUD official posts, Firebase Storage image upload, notify toggle) and register in `admin_dashboard_screen.dart` + `app_router.dart`.
- [ ] **T009-14** Add **"الرد كسند ثيرابي"** (`Reply as Sanad`) official comment composer inside `lib/features/admin/screens/moderation_dashboard.dart`.

## Phase 5: Verification Gate

- [ ] **T009-15** Write Flutter unit & widget tests (`test/features/community/`) and run `flutter test test/features/community/`, `node --test functions/test/communityNotifications.test.js`, and `flutter analyze`.
