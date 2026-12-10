# Feature Specification: Community Facebook-Style Redesign & Official Sanad Feed

**Feature Branch**: `feat/2026-12-update-redesign` (Spec `009`)
**Created**: 2026-11-30
**Status**: Draft — Planned (Priority P1 — Big Update #2, Weeks 2–3)
**Input**: Client PDF Item 2 + Page 5 mockup (`المجتمع`), Voice Note `105166` (Nov 30).

---

## Problem Statement & UX Goals

Client feedback (`105166` + PDF Item 2):
- Current Community feels *"ناشفة ومش smooth"* (stiff/dry) when writing posts, commenting, and reacting.
- **Reported Bug:** Comments do not appear immediately after submission (*"مشكلة التعليقات ما بتظهر مباشرة"*).
- Needs a **Facebook-style smooth social experience** split into **two slideable feeds**:
  1. **`الناس` (Community / People):** Users share thoughts/questions via a top *"ماذا يدور في بالك؟"* composer card — **TEXT-ONLY** (image upload explicitly disabled for regular users to keep moderation safe & lightweight).
  2. **`من سند ثيرابي` (From Sanad):** Official daily guidance & visual posts published by Admin from the Dashboard — **supports image attachments** + user reactions and comments.
- Admin Dashboard (`lib/features/admin/`) needs:
  1. A dedicated **Sanad Posts CMS tab** (`منشورات سند`) to create, edit, attach images, and delete official posts.
  2. Ability to **reply to any post or comment AS `"سند ثيرابي"`** with an official verified brand badge.
- Push + in-app notifications when: (a) someone comments on your post, (b) someone reacts to your post (throttled/batched), (c) a new official Sanad post is published.

---

## Root-Cause Diagnosis: Why Comments Don't Appear Immediately

Audited `lib/features/community/repositories/community_repository.dart:123-144` & `331-342` and `lib/features/community/community_screen.dart:640-664`:
1. `addComment` writes `'created_at': FieldValue.serverTimestamp()`.
2. `getComments` listens with `.orderBy('created_at', descending: false).snapshots()`.
3. On slow networks or Firestore cache latency, a newly written document has a **null pending `created_at`** locally until the server round-trip completes, or `Comment.fromFirestore` drops/reorders it, AND `_PostDetailSheet` has **no optimistic pending-comment list** and no auto-scroll to the newly posted comment!
4. Furthermore, `_PostDetailSheet` takes a static `widget.post` snapshot, so `commentsCount` and reaction counts inside the open sheet do NOT live-update while the user interacts!

---

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Dual-Tab Slideable Feed (`الناس` vs `من سند ثيرابي`) (Priority: P1)

Opening the Community tab shows a clean top pill segmented switcher (`الناس` | `من سند ثيرابي`) synced with a horizontal `PageView` so users can either tap the pill or swipe smoothly between both feeds.

**Independent Test**: Open Community → verify default tab is `الناس` with `"ماذا يدور في بالك؟"` text-only composer → swipe left/right (RTL-aware) or tap `من سند ثيرابي` → verify official posts load with verified checkmark badge and crisp images, with NO user composer shown on the official tab.

**Acceptance Scenarios**:
1. **Given** user is on `الناس` tab, **When** they tap `"ماذا يدور في بالك؟"`, **Then** a smooth composer sheet opens supporting text + category + optional anonymous toggle, with **NO image picker** (enforced both in UI and Firestore rules for non-admin users!).
2. **Given** user switches to `من سند ثيرابي` tab (via tap or horizontal slide), **When** feed renders, **Then** only official posts (`post_source == 'sanad_official'`) appear with verified Sanad avatar/badge, optional full-bleed rounded image (tappable for zoom viewer), reaction bar, comment button, and share button.
3. **Given** iOS build (`apple-policy-wording-split`), **When** official tab & author label render, **Then** iOS displays `من سند` / `From Sanad` (wellbeing compliant) while Android displays `من سند ثيرابي` / `From Sanad Therapy`.

---

### User Story 2 - Instant, Smooth Comments (Zero-Lag Optimistic UX) (Priority: P1)

When a user posts a comment on either a People post or a Sanad official post, the comment appears **instantly (<50ms)** at the bottom of the list with smooth slide-in animation, auto-scrolls into view, clears the input immediately, and seamlessly reconciles with the Firestore server stream.

**Independent Test**: Enable network throttling (3G) → submit a comment → verify it renders immediately with subtle sending indicator, increments the live comment count in both sheet and feed card, and persists without duplication when Firestore snapshot arrives.

**Acceptance Scenarios**:
1. **Given** user submits a comment, **When** button is tapped, **Then** an optimistic comment with `localId` appears immediately in the list, keyboard remains ergonomic, and the list scrolls smoothly to show it.
2. **Given** Firestore server snapshot returns, **When** comment reconciles, **Then** no duplicate entry appears and `created_at` resolves gracefully (`ServerTimestampBehavior.estimate` or local fallback).
3. **Given** network write fails, **When** timeout/error occurs, **Then** optimistic comment shows a `"تعذّر الإرسال — إعادة المحاولة"` retry chip instead of silently vanishing.

---

### User Story 3 - Bespoke Vector 6-Reaction Picker & Smooth Micro-Interactions (Priority: P1)

Users can tap the reaction button for a quick Like (`أعجبني`) or long-press (or tap reaction trigger) to reveal a floating Soft-Glass reaction pill with **6 bespoke flat-vector SVG reaction icons** (strict zero-emoji policy per `DESIGN-SOFT-GLASS.md §4`, styled in Sanad's refined muted clinical palette rather than jarring OS emojis):
- `like` (`أعجبني` — custom teal thumbs-up vector badge)
- `love` (`أحببته` — custom rose heart vector badge)
- `care` (`أدعمك` — custom warm-amber embrace/support heart vector badge)
- `haha` (`أضحكني` — custom soft-gold radiant smile vector badge)
- `sad` (`أحزنني` — custom slate-blue teardrop empathy vector badge)
- `angry` (`أغضبني` — custom muted-terracotta furrowed vector badge)

**Motion (`DESIGN-SOFT-GLASS.md §5`):** Reaction tray glyphs animate in with a staggered spring (`+25ms` per glyph, scale `0.6 → 1.0`), hovered/pressed icon scales smoothly to `1.22` with `HapticFeedback.selectionClick()`, and selecting triggers a calm single-pulse count transition.

Each user holds **1 active reaction per post** (switching replaces the previous one atomically; tapping the active one removes it), and the post card shows the top 3 vector reaction badges cleanly stacked + total count.

**Independent Test**: Long-press reaction button → slide finger to `أدعمك` (`care`) → release → confirm haptic feedback, staggered spring pop-in, instant optimistic count update, stacked SVG reaction icons updated, and persistence after reload.

---

### User Story 4 - Admin Dashboard: Official Sanad Posts CMS & "Reply as Sanad" (Priority: P1)

Inside the Flutter Web Admin Dashboard (`lib/features/admin/`), an admin has:
1. A new **`منشورات سند` (Official Posts)** section to create/edit/delete official posts with title/body text, optional image upload to Firebase Storage (`community_official_images/`), category tag, and immediate publish (with optional "إرسال إشعار للمستخدمين" toggle).
2. Inside Community Moderation / Post Detail, a **"الرد كسند ثيرابي"** (`Reply as Sanad`) toggle/composer that posts comments with `is_official_reply: true`, `author_name: 'سند ثيرابي'`, and verified Sanad badge — highlighted subtly in the mobile app so users immediately spot official guidance!

**Independent Test**: In Admin Dashboard, publish an official post with an image → verify it appears in mobile `من سند ثيرابي` tab within 2s → reply to a user's post as Sanad → verify mobile displays verified official badge on that reply.

---

### User Story 5 - Community Notifications (Comment, Reaction Digest, New Official Post) (Priority: P2)

Cloud Functions trigger notifications (stored in `users/{uid}/notifications` + delivered via FCM when enabled) with deep-link directly to the post:
1. **New Comment:** Immediate push to post author (unless self-comment or author muted community notifications; respects anonymous posts by sending privately to `author_id` without revealing identity to others!).
2. **Reactions:** Throttled/batched (max 1 reaction notification per post per 60 minutes — e.g., `تفاعل سارة و4 آخرين مع مشاركتك`) to prevent notification spam.
3. **New Official Sanad Post:** Topic/opt-in broadcast when admin publishes with notify toggle enabled (quiet-hour respectful).

---

## Data Contract & Security Rules Delta

### `posts/{postId}` Schema Additions
- `post_source`: `'community' | 'sanad_official'` (default `'community'` for backward compatibility with all existing posts!)
- `image_url`: `string | null` (**Firestore rules enforce:** non-admin users CANNOT set a non-null `image_url` or `post_source == 'sanad_official'`)
- `author_badge_tier`: `'gold' | 'silver' | 'bronze' | null` (for displaying equipped badge ring on non-anonymous posts)
- `reaction_counts`: `{ like, love, care, haha, sad, angry }` (backward-compatible mapping from legacy reactions)

### `posts/{postId}/comments/{commentId}` Additions
- `is_official_reply`: `bool` (Firestore rules enforce: only `isAdmin()` can set `true`)
- `author_avatar_url`: `string | null`
- `author_badge_tier`: `'gold' | 'silver' | 'bronze' | null`
- `client_temp_id`: `string | null` (for clean optimistic deduplication)

### `posts/{postId}/user_reactions/{userId}`
- `reaction_type`: `'like' | 'love' | 'care' | 'haha' | 'sad' | 'angry'` (single active reaction per user, updated atomically via Firestore transaction so counts never drift).

---

## UX & Accessibility Checklist
- Preserve all existing App Store Guideline 1.2 UGC safety features: EULA acceptance gate, report post/comment, block user (`community_safety_provider.dart`).
- RTL-correct swipe direction and icon placement.
- All Arabic buttons use المصدر (`نشر`، `تعليق`، `مشاركة`), placeholders use الأمر (`اكتب تعليقاً...`، `شارك ما يدور في بالك...`).
