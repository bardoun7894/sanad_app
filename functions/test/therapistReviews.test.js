'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  MIN_REVIEWS_FOR_PUBLIC_RATING,
  computeRatingAggregate,
} = require('../lib/therapistReviews');

test('computeRatingAggregate hides public rating when review count < 5', () => {
  const agg = computeRatingAggregate([
    { rating: 5 },
    { rating: 5 },
    { rating: 4 },
    { rating: 5 },
  ]);
  assert.equal(MIN_REVIEWS_FOR_PUBLIC_RATING, 5);
  assert.equal(agg.review_count, 4);
  assert.equal(agg.public_rating_visible, false);
  assert.equal(agg.rating, 4.75);
  assert.deepEqual(agg.rating_distribution, {
    '1': 0,
    '2': 0,
    '3': 0,
    '4': 1,
    '5': 3,
  });
});

test('computeRatingAggregate reveals public rating at >= 5 reviews and preserves stars of hidden comments', () => {
  const agg = computeRatingAggregate([
    { rating: 5, comment: 'ممتاز', comment_hidden: false },
    { rating: 4, comment: 'جيد', comment_hidden: false },
    { rating: 1, comment: 'كلام مسيء', comment_hidden: true, hidden_reason: 'profanity' },
    { rating: 5, comment: null, comment_hidden: false },
    { rating: 5, comment: 'مريح جداً', comment_hidden: false },
  ]);
  assert.equal(agg.review_count, 5);
  assert.equal(agg.public_rating_visible, true);
  // (5 + 4 + 1 + 5 + 5) / 5 = 4.0 — hidden comment's 1-star rating MUST remain counted
  assert.equal(agg.rating, 4.0);
  assert.deepEqual(agg.rating_distribution, {
    '1': 1,
    '2': 0,
    '3': 0,
    '4': 1,
    '5': 3,
  });
});

test('computeRatingAggregate ignores out-of-range or NaN ratings', () => {
  const agg = computeRatingAggregate([
    { rating: 0 },
    { rating: 6 },
    { rating: null },
    { rating: 'bad' },
  ]);
  assert.equal(agg.review_count, 0);
  assert.equal(agg.rating, 0);
  assert.equal(agg.public_rating_visible, false);
});
