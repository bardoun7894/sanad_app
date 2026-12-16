# Plan 014 — Therapist Ratings & Card Redesign Technical Plan

## 1. Data Model Extensions

### `reviews/{bookingId}` Document Schema
```json
{
  "id": "<bookingId>",
  "booking_id": "<bookingId>",
  "therapist_id": "<therapistId>",
  "user_id": "<clientId>",
  "rating": 5.0,
  "comment": "سمعتني بدون حكم",
  "is_anonymous": true,
  "reviewer_first_name": "أحمد",
  "comment_hidden": false,
  "comment_hidden_reason": null,
  "comment_hidden_by": null,
  "comment_hidden_at": null,
  "therapist_reply": "شكراً لثقتك",
  "therapist_replied_at": "<timestamp>",
  "moderation_log": [
    {
      "action": "hide_comment",
      "reason": "Offensive language",
      "moderator_id": "<adminUid>",
      "timestamp": "<iso>"
    }
  ],
  "created_at": "<serverTimestamp>",
  "updated_at": "<serverTimestamp>"
}
```
*Note:* Backward compatible with existing `reviews` docs (missing `is_anonymous` defaults to `true`, missing `comment_hidden` defaults to `false`).

### `therapists/{therapistId}` Aggregate Fields
- `rating`: `number` (average 1.0–5.0)
- `review_count`: `number` (total verified reviews)
- `rating_distribution`: `{ "1": number, "2": number, "3": number, "4": number, "5": number }`

## 2. Security Rules (`firestore.rules`)
- `reviews/{bookingId}`:
  - `allow read`: authenticated users (public comments respected via `comment_hidden` in UI; sensitive `user_id` never exposed as full identity when `is_anonymous == true`).
  - `allow create`:
    - `isAuthenticated()`
    - `request.resource.data.user_id == request.auth.uid`
    - `request.resource.data.booking_id == bookingId`
    - `request.resource.data.therapist_id != request.auth.uid` (no self-rating!)
    - `request.resource.data.rating >= 1 && request.resource.data.rating <= 5`
    - `exists(/databases/$(database)/documents/bookings/$(bookingId))`
    - Booking belongs to `request.auth.uid`, matches `therapist_id`, and `status == 'completed'`!
  - `allow update`:
    - Admin: can ONLY update comment moderation fields (`comment_hidden`, `comment_hidden_reason`, `comment_hidden_by`, `comment_hidden_at`, `moderation_log`, `updated_at`) — **cannot change `rating`, `user_id`, `therapist_id`, `booking_id`!**
    - Therapist (matching `resource.data.therapist_id`): can ONLY update `therapist_reply`, `therapist_replied_at`, `updated_at`.
  - `allow delete`: `false` (stars/ratings cannot be deleted; only comments can be hidden with logged reason!).

## 3. Cloud Function (`functions/lib/therapistReviews.js` + `functions/index.js`)
- `onReviewWrite` (`onDocumentWritten('reviews/{bookingId}')`):
  - Queries all reviews for `therapist_id`.
  - Computes exact `review_count`, `rating` (rounded to 1 decimal), and `rating_distribution` (`1..5`).
  - Updates `therapists/{therapistId}` atomically.

## 4. UI Components
1. `lib/features/reviews/models/review.dart` — Extend `Review` model with `isAnonymous`, `reviewerFirstName`, `commentHidden`, `commentHiddenReason`, `therapistReply`, `therapistRepliedAt`, `moderationLog`, and `kMinReviewsForPublicRating = 5`.
2. `lib/features/reviews/repositories/review_repository.dart` — Enforce completed-booking & non-self-rating checks, support `isAnonymous`/`reviewerFirstName`, add `addTherapistReply(...)`, add `moderateReviewComment(...)` (requires non-empty reason, logs action, NEVER deletes review or alters rating).
3. `lib/features/reviews/screens/leave_review_screen.dart` — Redesign to match `10-rate-after-session-app.png` with 1-tap stars, optional comment, `إظهار اسمي الأول` / `إخفاء اسمي` radio selector, Submit + Skip, and «التقييم مرة واحدة لكل جلسة مكتملة» footer.
4. `lib/features/therapists/models/therapist.dart` — Add `ratingDistribution` map & `hasEnoughReviewsForRating` (`reviewCount >= 5`).
5. `lib/features/therapists/widgets/therapist_card.dart` & `therapist_card_compact.dart` — Upgrade to Proposal A (Horizontal Compact): photo, licensed badge, specialty, stars+count OR `جديد في سند ثيرابي` badge (`< 5`), experience, languages, nearest available slot, Book CTA.
6. `lib/features/therapists/therapist_profile_screen.dart` — Upgrade header to Proposal B (Vertical Prominent) + add full **Rating Breakdown & Reviews Section** (5-star distribution bars, recent reviews with anonymous/first-name labels, hidden-comment handling, optional therapist reply).
7. `lib/features/admin/screens/therapist_detail_screen.dart` — Add **Reviews Moderation Section** showing stats, distribution, and Hide/Restore Comment dialog requiring a mandatory reason (never allowing star deletion).
