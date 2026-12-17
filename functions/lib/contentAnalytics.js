'use strict';

const DAY_MS = 24 * 60 * 60 * 1000;
const DEFAULT_CACHE_TTL_MS = 15 * 60 * 1000;
const CACHE_DOC_ID = 'content_analytics';

const PAID_PAYMENT_STATUSES = new Set([
  'completed',
  'paid',
  'active',
  'approved',
  'succeeded',
  'verified',
  'captured',
]);

const NON_PAID_PAYMENT_STATUSES = new Set([
  'failed',
  'rejected',
  'cancelled',
  'canceled',
  'refunded',
  'pending',
  'expired',
]);

const CANCELLED_BOOKING_STATUSES = new Set([
  'cancelled',
  'canceled',
  'rejected',
]);

function toMillis(raw) {
  if (raw == null) return null;
  if (typeof raw === 'number') return Number.isFinite(raw) ? raw : null;
  if (raw instanceof Date) {
    const ms = raw.getTime();
    return Number.isNaN(ms) ? null : ms;
  }
  if (typeof raw.toMillis === 'function') {
    const ms = raw.toMillis();
    return Number.isFinite(ms) ? ms : null;
  }
  if (typeof raw.toDate === 'function') {
    const d = raw.toDate();
    const ms = d instanceof Date ? d.getTime() : NaN;
    return Number.isNaN(ms) ? null : ms;
  }
  if (typeof raw === 'string') {
    const ms = Date.parse(raw);
    return Number.isNaN(ms) ? null : ms;
  }
  if (typeof raw === 'object' && typeof raw._seconds === 'number') {
    return raw._seconds * 1000;
  }
  return null;
}

function round1(value) {
  return Math.round(value * 10) / 10;
}

function isPaidPayment(payment) {
  if (!payment || typeof payment !== 'object') return false;
  const paymentStatus = String(payment.payment_status || '').toLowerCase().trim();
  if (paymentStatus === 'paid') return true;
  const status = String(payment.status || '').toLowerCase().trim();
  if (NON_PAID_PAYMENT_STATUSES.has(status)) return false;
  if (PAID_PAYMENT_STATUSES.has(status)) return true;
  return !status && payment.paid_at != null;
}

/**
 * Pure computation of per-content views, completions, 7-day subscription &
 * booking conversion attribution, and honest explicit ratings (nullable when
 * unrated — never synthetic 3.0/3.2 fallbacks).
 */
function computeContentAnalytics({
  contentDocs = [],
  engagementEvents = [],
  bookings = [],
  payments = [],
  attributionWindowDays = 7,
} = {}) {
  const windowMs = Math.max(1, Number(attributionWindowDays) || 7) * DAY_MS;

  const userSubTimes = new Map();
  for (const p of payments) {
    if (!isPaidPayment(p)) continue;
    const uid = String(p.user_id || p.uid || '').trim();
    if (!uid) continue;
    const ts = toMillis(p.created_at ?? p.paid_at ?? p.updated_at);
    if (ts == null) continue;
    if (!userSubTimes.has(uid)) userSubTimes.set(uid, []);
    userSubTimes.get(uid).push(ts);
  }

  const userBookingTimes = new Map();
  for (const b of bookings) {
    if (!b || typeof b !== 'object') continue;
    const uid = String(b.client_id || b.user_id || '').trim();
    if (!uid) continue;
    const status = String(b.status || '').toLowerCase().trim();
    if (CANCELLED_BOOKING_STATUSES.has(status)) continue;
    const ts = toMillis(b.created_at ?? b.scheduled_time);
    if (ts == null) continue;
    if (!userBookingTimes.has(uid)) userBookingTimes.set(uid, []);
    userBookingTimes.get(uid).push(ts);
  }

  const eventsByContentId = new Map();
  for (const ev of engagementEvents) {
    if (!ev || typeof ev !== 'object') continue;
    const contentId = String(ev.content_id || ev.item_id || '').trim();
    if (!contentId) continue;
    if (!eventsByContentId.has(contentId)) eventsByContentId.set(contentId, []);
    eventsByContentId.get(contentId).push(ev);
  }

  const metrics = [];
  for (const doc of contentDocs) {
    if (!doc || typeof doc !== 'object') continue;
    const contentId = String(doc.id || '').trim();
    if (!contentId) continue;
    const title = String(doc.title || doc.title_en || 'بدون عنوان');
    const type = String(doc.type || 'article');
    const category = String(doc.category || 'عام');
    const isPublished = doc.is_published === true;

    const directEvents = eventsByContentId.get(contentId) || [];
    const viewerSet = new Set();
    const completerSet = new Set();
    const subConvertedUsers = new Set();
    const bookingConvertedUsers = new Set();

    let viewEventCount = 0;
    let completeEventCount = 0;

    for (const ev of directEvents) {
      const eventType = String(ev.event_type || 'view').toLowerCase().trim();
      const uid = String(ev.uid || ev.user_id || '').trim();
      if (eventType === 'complete') {
        completeEventCount++;
        if (uid) {
          completerSet.add(uid);
          viewerSet.add(uid);
        }
      } else {
        viewEventCount++;
        if (uid) viewerSet.add(uid);
      }

      if (!uid) continue;
      const t0 = toMillis(ev.created_at ?? ev.timestamp ?? ev.entered_at);
      if (t0 == null) continue;

      const subs = userSubTimes.get(uid);
      if (subs && subs.some((t) => t >= t0 && t - t0 <= windowMs)) {
        subConvertedUsers.add(uid);
      }

      const bks = userBookingTimes.get(uid);
      if (bks && bks.some((t) => t >= t0 && t - t0 <= windowMs)) {
        bookingConvertedUsers.add(uid);
      }
    }

    const storedViews = Math.max(0, Number(doc.views_count) || 0);
    const storedCompletions = Math.max(0, Number(doc.completions_count) || 0);
    const views = Math.max(viewEventCount, viewerSet.size, storedViews);
    const completions = Math.max(completeEventCount, completerSet.size, storedCompletions);
    const uniqueViewers = viewerSet.size;
    const completionRate = views > 0 ? round1(Math.min(100, (completions / views) * 100)) : 0;

    const storedSubs = Math.max(0, Number(doc.subscription_conversions) || 0);
    const storedBookings = Math.max(0, Number(doc.booking_conversions) || 0);
    const subscriptionConversions = Math.max(subConvertedUsers.size, storedSubs);
    const bookingConversions = Math.max(bookingConvertedUsers.size, storedBookings);

    const rateDenom = uniqueViewers > 0 ? uniqueViewers : views;
    const subscriptionConversionRate =
      rateDenom > 0 ? round1(Math.min(100, (subscriptionConversions / rateDenom) * 100)) : 0;
    const bookingConversionRate =
      rateDenom > 0 ? round1(Math.min(100, (bookingConversions / rateDenom) * 100)) : 0;

    const ratingCount = Math.max(0, Number(doc.rating_count) || 0);
    const rawRating = Number(doc.rating_avg ?? doc.admin_rating_score ?? 0);
    const hasExplicitRating = ratingCount > 0 && Number.isFinite(rawRating) && rawRating > 0;
    const ratingScore = hasExplicitRating
      ? round1(Math.min(5.0, Math.max(1.0, rawRating)))
      : null;

    metrics.push({
      contentId,
      title,
      type,
      category,
      isPublished,
      views,
      uniqueViewers,
      completions,
      completionRate,
      subscriptionConversions,
      subscriptionConversionRate,
      bookingConversions,
      bookingConversionRate,
      ratingScore,
      ratingCount,
      isRatingExplicit: hasExplicitRating,
    });
  }

  metrics.sort((a, b) => {
    const convDiff =
      b.subscriptionConversions +
      b.bookingConversions -
      (a.subscriptionConversions + a.bookingConversions);
    if (convDiff !== 0) return convDiff;
    if (b.views !== a.views) return b.views - a.views;
    const scoreA = a.ratingScore == null ? -1 : a.ratingScore;
    const scoreB = b.ratingScore == null ? -1 : b.ratingScore;
    return scoreB - scoreA;
  });

  const totalViews = metrics.reduce((acc, m) => acc + m.views, 0);
  const totalCompletions = metrics.reduce((acc, m) => acc + m.completions, 0);
  const totalSubscriptions = metrics.reduce((acc, m) => acc + m.subscriptionConversions, 0);
  const totalBookings = metrics.reduce((acc, m) => acc + m.bookingConversions, 0);
  const ratedMetrics = metrics.filter((m) => m.ratingCount > 0 && m.ratingScore != null);
  const ratedCount = ratedMetrics.length;
  const averageRatingScore =
    ratedCount > 0
      ? round1(ratedMetrics.reduce((acc, m) => acc + m.ratingScore, 0) / ratedCount)
      : null;

  return {
    metrics,
    summary: {
      totalContent: metrics.length,
      totalViews,
      totalCompletions,
      totalSubscriptions,
      totalBookings,
      ratedCount,
      averageRatingScore,
      hasLiveTelemetry: engagementEvents.length > 0 || totalViews > 0,
    },
  };
}

async function safeBoundedQuery(buildQuery, fallbackQuery) {
  try {
    const snap = await buildQuery().get();
    return snap.docs.map((d) => ({ id: d.id, ...(d.data() || {}) }));
  } catch (err) {
    if (fallbackQuery) {
      try {
        const snap = await fallbackQuery().get();
        return snap.docs.map((d) => ({ id: d.id, ...(d.data() || {}) }));
      } catch (fallbackErr) {
        console.warn('[contentAnalytics] fallback query failed:', fallbackErr.message);
        return [];
      }
    }
    console.warn('[contentAnalytics] query failed:', err.message);
    return [];
  }
}

/**
 * Loads bounded content, engagement events, bookings, and payments and caches
 * the computed analytics in `admin_cache/content_analytics` for 15 minutes.
 */
async function getCachedContentAnalytics(
  db,
  {
    forceRefresh = false,
    now = Date.now(),
    ttlMs = DEFAULT_CACHE_TTL_MS,
    attributionWindowDays = 7,
  } = {}
) {
  const cacheRef = db.collection('admin_cache').doc(CACHE_DOC_ID);

  if (!forceRefresh) {
    try {
      const cacheSnap = await cacheRef.get();
      if (cacheSnap.exists) {
        const cached = cacheSnap.data() || {};
        const generatedAtMs =
          typeof cached.generatedAtMs === 'number'
            ? cached.generatedAtMs
            : toMillis(cached.generatedAt);
        if (
          generatedAtMs != null &&
          now - generatedAtMs < ttlMs &&
          Array.isArray(cached.metrics) &&
          cached.summary
        ) {
          return {
            metrics: cached.metrics,
            summary: cached.summary,
            generatedAt: cached.generatedAt || new Date(generatedAtMs).toISOString(),
            cached: true,
          };
        }
      }
    } catch (err) {
      console.warn('[contentAnalytics] cache read failed:', err.message);
    }
  }

  const since90d = new Date(now - 90 * DAY_MS);
  const since97d = new Date(now - (90 + attributionWindowDays) * DAY_MS);

  const [contentDocs, engagementEvents, bookings, payments] = await Promise.all([
    safeBoundedQuery(
      () => db.collection('content').orderBy('created_at', 'desc').limit(300),
      () => db.collection('content').limit(300)
    ),
    safeBoundedQuery(
      () =>
        db
          .collection('content_engagement_events')
          .where('created_at', '>=', since90d)
          .orderBy('created_at', 'desc')
          .limit(5000),
      () => db.collection('content_engagement_events').limit(5000)
    ),
    safeBoundedQuery(
      () =>
        db
          .collection('bookings')
          .where('created_at', '>=', since97d)
          .orderBy('created_at', 'desc')
          .limit(2000),
      () => db.collection('bookings').limit(500)
    ),
    safeBoundedQuery(
      () =>
        db
          .collection('payments')
          .where('created_at', '>=', since97d)
          .orderBy('created_at', 'desc')
          .limit(2000),
      () => db.collection('payments').limit(500)
    ),
  ]);

  const computed = computeContentAnalytics({
    contentDocs,
    engagementEvents,
    bookings,
    payments,
    attributionWindowDays,
  });

  const generatedAt = new Date(now).toISOString();
  try {
    await cacheRef.set({
      metrics: computed.metrics,
      summary: computed.summary,
      generatedAt,
      generatedAtMs: now,
    });
  } catch (err) {
    console.warn('[contentAnalytics] cache write failed:', err.message);
  }

  return {
    ...computed,
    generatedAt,
    cached: false,
  };
}

module.exports = {
  DEFAULT_CACHE_TTL_MS,
  CACHE_DOC_ID,
  toMillis,
  isPaidPayment,
  computeContentAnalytics,
  getCachedContentAnalytics,
};
