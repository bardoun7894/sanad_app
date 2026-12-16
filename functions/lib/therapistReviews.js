'use strict';

/**
 * Spec 014 — Therapist Ratings & Verified Reviews Backend Aggregation
 *
 * Guarantees:
 * - Server-authoritative recalculation of `rating`, `review_count`, and
 *   `rating_distribution` (`'1'..'5'`) whenever any review is written.
 * - Hidden comments (`comment_hidden: true`) NEVER remove or discount the star rating.
 * - Exposes `MIN_REVIEWS_FOR_PUBLIC_RATING = 5` and `public_rating_visible` flag.
 */

const MIN_REVIEWS_FOR_PUBLIC_RATING = 5;

function computeRatingAggregate(reviews) {
  const distribution = { '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 };
  let sum = 0;
  let count = 0;

  for (const r of reviews || []) {
    const raw = Number(r && r.rating);
    if (!Number.isFinite(raw) || raw < 1 || raw > 5) continue;
    const clamped = Math.min(5, Math.max(1, raw));
    const bucket = String(Math.round(clamped));
    distribution[bucket] = (distribution[bucket] || 0) + 1;
    sum += clamped;
    count += 1;
  }

  const average = count > 0 ? Number((sum / count).toFixed(2)) : 0;
  return {
    rating: average,
    review_count: count,
    rating_distribution: distribution,
    public_rating_visible: count >= MIN_REVIEWS_FOR_PUBLIC_RATING,
  };
}

function createTherapistReviewHandlers({ db, admin, functions }) {
  const recomputeTherapistRatings = functions.firestore
    .document('reviews/{bookingId}')
    .onWrite(async (change) => {
      const after = change.after.exists ? change.after.data() : null;
      const before = change.before.exists ? change.before.data() : null;

      const therapistIds = new Set();
      if (after && after.therapist_id) therapistIds.add(String(after.therapist_id));
      if (before && before.therapist_id) therapistIds.add(String(before.therapist_id));
      if (therapistIds.size === 0) return null;

      await Promise.all(
        Array.from(therapistIds).map(async (therapistId) => {
          const snap = await db
            .collection('reviews')
            .where('therapist_id', '==', therapistId)
            .get();

          const reviews = snap.docs.map((d) => d.data() || {});
          const agg = computeRatingAggregate(reviews);
          const payload = {
            rating: agg.rating,
            review_count: agg.review_count,
            rating_distribution: agg.rating_distribution,
            public_rating_visible: agg.public_rating_visible,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          };

          const therapistRef = db.collection('therapists').doc(therapistId);
          const therapistDoc = await therapistRef.get();
          if (therapistDoc.exists) {
            await therapistRef.set(payload, { merge: true });
          }

          const profileRef = db.collection('therapist_profiles').doc(therapistId);
          const profileDoc = await profileRef.get();
          if (profileDoc.exists) {
            await profileRef.set(payload, { merge: true });
          }
        })
      );

      return null;
    });

  return {
    recomputeTherapistRatings,
  };
}

module.exports = {
  MIN_REVIEWS_FOR_PUBLIC_RATING,
  computeRatingAggregate,
  createTherapistReviewHandlers,
};
