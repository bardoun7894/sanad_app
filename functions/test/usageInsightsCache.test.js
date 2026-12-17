'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  getCachedUsageInsights,
  USAGE_INSIGHTS_CACHE_TTL_MS,
} = require('../lib/usageInsights');

test('getCachedUsageInsights hits 15m cache, expires after TTL, and bypasses on forceRefresh', async () => {
  const store = new Map();
  let loaderCalls = 0;

  const mockDb = {
    collection(name) {
      assert.equal(name, 'admin_cache');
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
    },
  };

  const loader = async (_db, { windowDays }) => {
    loaderCalls++;
    return {
      windowDays,
      totals: { users: 100 + loaderCalls },
      sections: [],
    };
  };

  const t0 = Date.parse('2026-12-17T10:00:00Z');
  const first = await getCachedUsageInsights(mockDb, {
    now: t0,
    windowDays: 30,
    topN: 10,
    loader,
  });
  assert.equal(first.cached, false);
  assert.equal(first.totals.users, 101);
  assert.equal(first.generatedAt, new Date(t0).toISOString());
  assert.equal(loaderCalls, 1);
  assert.equal(store.has('usage_insights_30'), true);

  // Cache hit within 15 minutes
  const second = await getCachedUsageInsights(mockDb, {
    now: t0 + 5 * 60 * 1000,
    windowDays: 30,
    topN: 10,
    loader,
  });
  assert.equal(second.cached, true);
  assert.equal(second.totals.users, 101);
  assert.equal(loaderCalls, 1);

  // forceRefresh bypasses cache
  const third = await getCachedUsageInsights(mockDb, {
    now: t0 + 6 * 60 * 1000,
    windowDays: 30,
    topN: 10,
    forceRefresh: true,
    loader,
  });
  assert.equal(third.cached, false);
  assert.equal(third.totals.users, 102);
  assert.equal(loaderCalls, 2);

  // Expired past 15m TTL triggers recompute
  const fourth = await getCachedUsageInsights(mockDb, {
    now: t0 + 6 * 60 * 1000 + USAGE_INSIGHTS_CACHE_TTL_MS + 1000,
    windowDays: 30,
    topN: 10,
    loader,
  });
  assert.equal(fourth.cached, false);
  assert.equal(fourth.totals.users, 103);
  assert.equal(loaderCalls, 3);
});
