'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  computeContentAnalytics,
  getCachedContentAnalytics,
  DEFAULT_CACHE_TTL_MS,
} = require('../lib/contentAnalytics');

const DAY = 24 * 60 * 60 * 1000;

test('zero-data published article returns ratingScore null (never fake 3.0)', () => {
  const { metrics, summary } = computeContentAnalytics({
    contentDocs: [
      { id: 'a1', title: 'مقال القلق', type: 'article', category: 'anxiety', is_published: true },
      { id: 'a2', title: 'تمرين التنفس', type: 'exercise', category: 'calm', is_published: false },
    ],
    engagementEvents: [],
    bookings: [],
    payments: [],
  });

  assert.equal(metrics.length, 2);
  for (const m of metrics) {
    assert.equal(m.views, 0);
    assert.equal(m.completions, 0);
    assert.equal(m.subscriptionConversions, 0);
    assert.equal(m.bookingConversions, 0);
    assert.equal(m.ratingScore, null);
    assert.equal(m.isRatingExplicit, false);
  }
  assert.equal(summary.ratedCount, 0);
  assert.equal(summary.averageRatingScore, null);
  assert.equal(summary.hasLiveTelemetry, false);
});

test('7-day attribution includes conversions within 7 days and excludes day 8 or pre-view', () => {
  const base = Date.parse('2026-12-01T10:00:00Z');
  const { metrics, summary } = computeContentAnalytics({
    contentDocs: [
      { id: 'art-1', title: 'إدارة التوتر', type: 'article', category: 'stress', is_published: true },
    ],
    engagementEvents: [
      // u1 views & completes on day 0
      { uid: 'u1', content_id: 'art-1', event_type: 'view', created_at: new Date(base).toISOString() },
      { uid: 'u1', content_id: 'art-1', event_type: 'complete', created_at: new Date(base + 60_000).toISOString() },
      // u2 views on day 0, converts on day 8 (must NOT be attributed)
      { uid: 'u2', content_id: 'art-1', event_type: 'view', created_at: new Date(base).toISOString() },
      // u3 views on day 0, had payment BEFORE view (must NOT be attributed)
      { uid: 'u3', content_id: 'art-1', event_type: 'view', created_at: new Date(base).toISOString() },
      // orphan event for deleted content (must not throw)
      { uid: 'u1', content_id: 'deleted-doc', event_type: 'view', created_at: new Date(base).toISOString() },
    ],
    payments: [
      { user_id: 'u1', status: 'completed', created_at: new Date(base + 3 * DAY).toISOString() },
      { user_id: 'u1', status: 'completed', created_at: new Date(base + 4 * DAY).toISOString() }, // deduped per user
      { user_id: 'u2', status: 'completed', created_at: new Date(base + 8 * DAY).toISOString() }, // day 8 excluded
      { user_id: 'u3', status: 'completed', created_at: new Date(base - 1 * DAY).toISOString() }, // before view excluded
      { user_id: 'u2', status: 'failed', created_at: new Date(base + 1 * DAY).toISOString() }, // failed excluded
    ],
    bookings: [
      { client_id: 'u1', status: 'confirmed', created_at: new Date(base + 7 * DAY).toISOString() }, // boundary day 7 included
      { client_id: 'u2', status: 'confirmed', created_at: new Date(base + 7 * DAY + 1000).toISOString() }, // >7d excluded
      { client_id: 'u3', status: 'cancelled', created_at: new Date(base + 2 * DAY).toISOString() }, // cancelled excluded
    ],
  });

  assert.equal(metrics.length, 1);
  const m = metrics[0];
  assert.equal(m.views, 3);
  assert.equal(m.uniqueViewers, 3);
  assert.equal(m.completions, 1);
  assert.equal(m.completionRate, 33.3);
  assert.equal(m.subscriptionConversions, 1);
  assert.equal(m.bookingConversions, 1);
  assert.equal(m.subscriptionConversionRate, 33.3);
  assert.equal(m.bookingConversionRate, 33.3);
  assert.equal(m.ratingScore, null);
  assert.equal(summary.hasLiveTelemetry, true);
  assert.equal(summary.totalSubscriptions, 1);
  assert.equal(summary.totalBookings, 1);
});

test('explicit ratings are preserved and averageRatingScore excludes unrated items', () => {
  const { metrics, summary } = computeContentAnalytics({
    contentDocs: [
      { id: 'a1', title: 'Rated', type: 'article', is_published: true, rating_avg: 4.5, rating_count: 2 },
      { id: 'a2', title: 'Unrated', type: 'article', is_published: true, rating_avg: 0, rating_count: 0 },
      { id: 'a3', title: 'Clamped', type: 'exercise', is_published: true, admin_rating_score: 5.5, rating_count: 1 },
    ],
  });

  const byId = Object.fromEntries(metrics.map((m) => [m.contentId, m]));
  assert.equal(byId.a1.ratingScore, 4.5);
  assert.equal(byId.a1.isRatingExplicit, true);
  assert.equal(byId.a2.ratingScore, null);
  assert.equal(byId.a2.isRatingExplicit, false);
  assert.equal(byId.a3.ratingScore, 5.0);

  assert.equal(summary.ratedCount, 2);
  assert.equal(summary.averageRatingScore, 4.8);
});

test('getCachedContentAnalytics serves 15m cache hit and bypasses on forceRefresh or expiry', async () => {
  const store = new Map();
  let contentReads = 0;

  const makeSnap = (docs) => ({
    docs: docs.map((d) => ({ id: d.id, data: () => d })),
  });

  const mockDb = {
    collection(name) {
      if (name === 'admin_cache') {
        return {
          doc(id) {
            return {
              async get() {
                const v = store.get(id);
                return { exists: Boolean(v), data: () => v };
              },
              async set(val) {
                store.set(id, val);
              },
            };
          },
        };
      }
      const query = {
        where() { return query; },
        orderBy() { return query; },
        limit() { return query; },
        async get() {
          if (name === 'content') {
            contentReads++;
            return makeSnap([
              { id: 'c1', title: 'Doc 1', type: 'article', is_published: true, views_count: contentReads },
            ]);
          }
          return makeSnap([]);
        },
      };
      return query;
    },
  };

  const t0 = Date.parse('2026-12-17T12:00:00Z');
  const first = await getCachedContentAnalytics(mockDb, { now: t0 });
  assert.equal(first.cached, false);
  assert.equal(first.metrics[0].views, 1);
  assert.equal(contentReads, 1);

  // Within TTL -> cache hit, no Firestore collection reads
  const second = await getCachedContentAnalytics(mockDb, { now: t0 + 5 * 60 * 1000 });
  assert.equal(second.cached, true);
  assert.equal(second.metrics[0].views, 1);
  assert.equal(contentReads, 1);

  // forceRefresh -> bypasses cache
  const third = await getCachedContentAnalytics(mockDb, {
    now: t0 + 5 * 60 * 1000,
    forceRefresh: true,
  });
  assert.equal(third.cached, false);
  assert.equal(third.metrics[0].views, 2);
  assert.equal(contentReads, 2);

  // Past TTL -> recomputes
  const fourth = await getCachedContentAnalytics(mockDb, {
    now: t0 + 5 * 60 * 1000 + DEFAULT_CACHE_TTL_MS + 1000,
  });
  assert.equal(fourth.cached, false);
  assert.equal(fourth.metrics[0].views, 3);
  assert.equal(contentReads, 3);
});
