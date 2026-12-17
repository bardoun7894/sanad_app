'use strict';

const DEFAULT_PAGE_SIZE = 50;
const MAX_PAGE_SIZE = 100;
const DEFAULT_CONCURRENCY = 15;
const DEFAULT_CACHE_TTL_MS = 5 * 60 * 1000;
const PAGE1_CACHE_DOC_ID = 'ai_analytics_p1';
const SEVEN_DAYS_MS = 7 * 24 * 60 * 60 * 1000;

function toIsoDate(raw) {
  if (raw == null) return null;
  if (raw instanceof Date) {
    return Number.isNaN(raw.getTime()) ? null : raw.toISOString();
  }
  if (typeof raw.toDate === 'function') {
    const d = raw.toDate();
    return d instanceof Date && !Number.isNaN(d.getTime()) ? d.toISOString() : null;
  }
  if (typeof raw === 'number') {
    const d = new Date(raw);
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
  }
  if (typeof raw === 'string') {
    const ms = Date.parse(raw);
    return Number.isNaN(ms) ? null : new Date(ms).toISOString();
  }
  if (typeof raw === 'object' && typeof raw._seconds === 'number') {
    return new Date(raw._seconds * 1000).toISOString();
  }
  return null;
}

function clampPageSize(raw) {
  const n = Number(raw);
  if (!Number.isFinite(n) || n <= 0) return DEFAULT_PAGE_SIZE;
  return Math.min(MAX_PAGE_SIZE, Math.max(1, Math.floor(n)));
}

async function runWithConcurrency(items, limit, fn) {
  const results = new Array(items.length);
  let idx = 0;
  async function worker() {
    while (idx < items.length) {
      const current = idx++;
      results[current] = await fn(items[current], current);
    }
  }
  const workers = Array.from({ length: Math.min(limit, items.length) }, () => worker());
  await Promise.all(workers);
  return results;
}

const SUPER_ADMIN_EMAILS = new Set([
  'mbardouni44@gmail.com',
  'sanadpsy@gmail.com',
]);

const SUPER_ADMIN_UIDS = new Set([
  'LUAqWpsZf8S8Qf020gaWB9wRSD82',
  '45VN8ZuxncaU65FIjx4PN6YSGP02',
]);

/**
 * Canonical admin authorization check supporting custom claims
 * (`token.admin === true` / `token.owner === true`), super-admin allowlist,
 * and Firestore `users/{uid}.role` in `['admin', 'owner']`.
 */
async function isAdminCaller(db, context) {
  if (!context || !context.auth || !context.auth.uid) return false;
  const uid = context.auth.uid;
  const token = context.auth.token || {};
  const email = String(token.email || '').toLowerCase();
  if (
    token.admin === true ||
    token.owner === true ||
    SUPER_ADMIN_EMAILS.has(email) ||
    SUPER_ADMIN_UIDS.has(uid)
  ) {
    return true;
  }
  const callerDoc = await db.collection('users').doc(uid).get();
  if (!callerDoc || !callerDoc.exists) return false;
  const data = callerDoc.data() || {};
  return data.role === 'admin' || data.role === 'owner';
}

/**
 * Fast, strictly read-only paginated AI analytics for Admin Dashboard.
 * Never triggers synchronous per-user `analyze()` writes on the request path.
 */
async function analyzeAllUsersPage(
  db,
  {
    pageSize = DEFAULT_PAGE_SIZE,
    cursor = null,
    forceRefresh = false,
    now = Date.now(),
    cacheTtlMs = DEFAULT_CACHE_TTL_MS,
    concurrency = DEFAULT_CONCURRENCY,
  } = {}
) {
  const safePageSize = clampPageSize(pageSize);
  const normalizedCursor =
    typeof cursor === 'string' && cursor.trim().length > 0 ? cursor.trim() : null;
  const usePage1Cache = normalizedCursor === null && safePageSize === DEFAULT_PAGE_SIZE;

  const cacheRef = db.collection('admin_cache').doc(PAGE1_CACHE_DOC_ID);
  if (usePage1Cache && !forceRefresh) {
    try {
      const cacheSnap = await cacheRef.get();
      if (cacheSnap && cacheSnap.exists) {
        const cached = cacheSnap.data() || {};
        const generatedAtMs =
          typeof cached.generatedAtMs === 'number'
            ? cached.generatedAtMs
            : cached.generatedAt
              ? Date.parse(cached.generatedAt)
              : NaN;
        if (
          Number.isFinite(generatedAtMs) &&
          now - generatedAtMs < cacheTtlMs &&
          Array.isArray(cached.users) &&
          cached.summary
        ) {
          return {
            users: cached.users,
            nextCursor: cached.nextCursor ?? null,
            summary: cached.summary,
            generatedAt: cached.generatedAt || new Date(generatedAtMs).toISOString(),
            cached: true,
          };
        }
      }
    } catch (err) {
      console.warn('[adminAiAnalytics] page-1 cache read failed:', err.message);
    }
  }

  let query = db
    .collection('users')
    .orderBy('created_at', 'desc')
    .limit(safePageSize);

  if (normalizedCursor) {
    const cursorSnap = await db.collection('users').doc(normalizedCursor).get();
    if (cursorSnap && cursorSnap.exists) {
      query = query.startAfter(cursorSnap);
    }
  }

  const usersSnap = await query.get();
  const generatedAt = new Date(now).toISOString();

  if (!usersSnap || usersSnap.empty || !usersSnap.docs || usersSnap.docs.length === 0) {
    const emptyPayload = {
      users: [],
      nextCursor: null,
      summary: {
        total: 0,
        byRisk: { low: 0, moderate: 0, high: 0, critical: 0 },
        activeLoggers7d: 0,
      },
      generatedAt,
      cached: false,
    };
    if (usePage1Cache) {
      try {
        await cacheRef.set({
          users: emptyPayload.users,
          nextCursor: null,
          summary: emptyPayload.summary,
          generatedAt,
          generatedAtMs: now,
        });
      } catch (err) {
        console.warn('[adminAiAnalytics] empty cache write failed:', err.message);
      }
    }
    return emptyPayload;
  }

  const userDocs = usersSnap.docs;
  const sevenDaysAgoMs = now - SEVEN_DAYS_MS;

  const userResults = await runWithConcurrency(userDocs, concurrency, async (userDoc) => {
    const userId = userDoc.id;
    const userData = (typeof userDoc.data === 'function' ? userDoc.data() : userDoc.data) || {};
    const name = userData.name || userData.display_name || null;
    const email = userData.email || null;

    try {
      const userRef = db.collection('users').doc(userId);
      const patternsSnap = await userRef
        .collection('ai_context')
        .doc('patterns')
        .get()
        .catch(() => null);

      let patterns = null;
      if (patternsSnap && patternsSnap.exists) {
        const raw = patternsSnap.data() || {};
        const candidate = raw.data && typeof raw.data === 'object' ? raw.data : raw;
        if (
          candidate &&
          (candidate.dominantMood != null ||
            candidate.riskLevel != null ||
            candidate.trend != null)
        ) {
          patterns = candidate;
        }
      }

      const hasPatterns = patterns !== null;

      let lastMoodAt =
        toIsoDate(userData.last_mood_at) ||
        toIsoDate(patterns && (patterns.lastMoodAt ?? patterns.last_mood_at));
      let totalMoodEntries =
        typeof userData.total_mood_entries === 'number'
          ? userData.total_mood_entries
          : typeof (patterns && patterns.totalMoodEntries) === 'number'
            ? patterns.totalMoodEntries
            : typeof (patterns && patterns.entryCount) === 'number'
              ? patterns.entryCount
              : null;

      if (lastMoodAt == null || totalMoodEntries == null) {
        const moodRef = userRef.collection('mood_entries');
        const tasks = [];
        const needLastMood = lastMoodAt == null;
        const needCount = totalMoodEntries == null;

        if (needLastMood) {
          tasks.push(
            moodRef
              .orderBy('date', 'desc')
              .limit(1)
              .get()
              .catch(() => null)
          );
        }
        if (needCount) {
          tasks.push(
            typeof moodRef.count === 'function'
              ? moodRef.count().get().catch(() => null)
              : Promise.resolve(null)
          );
        }

        const fetched = await Promise.all(tasks);
        let pos = 0;
        if (needLastMood) {
          const lastMoodSnap = fetched[pos++];
          if (lastMoodSnap && lastMoodSnap.docs && lastMoodSnap.docs[0]) {
            const d = lastMoodSnap.docs[0].data() || {};
            lastMoodAt = toIsoDate(d.date);
          }
        }
        if (needCount) {
          const countSnap = fetched[pos++];
          if (countSnap && typeof countSnap.data === 'function') {
            totalMoodEntries = Number(countSnap.data().count) || 0;
          } else {
            totalMoodEntries = 0;
          }
        }
      }

      return {
        userId,
        name,
        email,
        dominantMood: hasPatterns ? patterns.dominantMood || null : null,
        trend: hasPatterns ? patterns.trend || 'stable' : null,
        riskLevel: hasPatterns ? patterns.riskLevel || 'low' : null,
        lastMoodAt,
        totalMoodEntries: totalMoodEntries ?? 0,
        hasPatterns,
      };
    } catch (err) {
      console.error(`analyzeAllUsersPage: failed for user ${userId}:`, err.message);
      return {
        userId,
        name,
        email,
        dominantMood: null,
        trend: null,
        riskLevel: null,
        lastMoodAt: null,
        totalMoodEntries: 0,
        hasPatterns: false,
      };
    }
  });

  const byRisk = { low: 0, moderate: 0, high: 0, critical: 0 };
  let activeLoggers7d = 0;

  for (const u of userResults) {
    if (
      u.hasPatterns &&
      u.riskLevel &&
      Object.prototype.hasOwnProperty.call(byRisk, u.riskLevel)
    ) {
      byRisk[u.riskLevel]++;
    }
    if (u.lastMoodAt && Date.parse(u.lastMoodAt) >= sevenDaysAgoMs) {
      activeLoggers7d++;
    }
  }

  const nextCursor =
    userDocs.length === safePageSize ? userDocs[userDocs.length - 1].id : null;

  const payload = {
    users: userResults,
    nextCursor,
    summary: {
      total: userResults.length,
      byRisk,
      activeLoggers7d,
    },
    generatedAt,
    cached: false,
  };

  if (usePage1Cache) {
    try {
      await cacheRef.set({
        users: payload.users,
        nextCursor: payload.nextCursor,
        summary: payload.summary,
        generatedAt,
        generatedAtMs: now,
      });
    } catch (err) {
      console.warn('[adminAiAnalytics] page-1 cache write failed:', err.message);
    }
  }

  return payload;
}

module.exports = {
  DEFAULT_PAGE_SIZE,
  MAX_PAGE_SIZE,
  DEFAULT_CACHE_TTL_MS,
  PAGE1_CACHE_DOC_ID,
  clampPageSize,
  isAdminCaller,
  analyzeAllUsersPage,
};
