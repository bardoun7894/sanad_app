# Tasks 014 — Therapist Ratings & Card Redesign

- [x] T01: Extend `Review` model, `ReviewProvider`, and `ReviewRepository` (anonymous/first-name choice, no self-rating, completed-booking check, therapist reply, admin comment-only moderation with mandatory logged reason)
- [x] T02: Redesign `LeaveReviewScreen` matching `10-rate-after-session-app.png` (AR + EN + iOS coaching wording split) and surface prompt for unrated completed sessions in `UserBookingsScreen`
- [x] T03: Add `ratingDistribution` & `hasEnoughReviewsForRating` (`>= 5`) to `Therapist` model and update `TherapistCard` (Proposal A Horizontal Compact) + `TherapistRatingPill` (`جديد في سند ثيرابي` when `< 5`)
- [x] T04: Upgrade `TherapistProfileScreen` to Proposal B (Vertical Prominent header) + full Rating Breakdown (5-star bars, recent reviews, hidden-comment handling, therapist reply display)
- [x] T05: Add Admin Review Moderation section in `TherapistDetailScreen` (hide/restore comment ONLY with mandatory logged reason; stars protected)
- [x] T06: Add Cloud Function `recomputeTherapistRatings` (`onDocumentWritten('reviews/{bookingId}')`) + tighten `firestore.rules` (completed booking, no self-rating, no review deletion, comment-only admin moderation)
- [x] T07: Add Flutter unit/widget tests & Node Cloud Function tests verifying 5-review threshold, self-rating prevention, distribution calculation, and comment-only moderation
