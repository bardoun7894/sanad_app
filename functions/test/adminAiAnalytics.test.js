'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  analyzeAllUsersPage,
  isAdminCaller,
  clampPageSize,
  DEFAULT_PAGE_SIZE,
  MAX_PAGE_SIZE,
} = require('../lib/adminAiAnalytics');

test('clampPageSize defaults to 50 and clamps to 1..100', () => {
  assert.equal(clampPageSize(undefined), DEFAULT_PAGE_SIZE);
  assert.equal(clampPageSize(200), MAX_PAGE_SIZE);
  assert.equal(clampPageSize(0), DEFAULT_PAGE_SIZE);
  assert.equal(clampPageSize(25), 25);
});

test('isAdminCaller accepts admin/owner claims, super-admin allowlist, or role admin/owner and rejects non-admins', async () => {
  const userDocs = {
    adminRoleUid: { role: 'admin' },
    ownerRoleUid: { role: 'owner' },
    forgedIsOwnerUid: { role: 'user', is_owner: true },
    regularUid: { role: 'user' },
  };
  const db = {
    collection() {
      return {
        doc(uid) {
          return {
            async get() {
              const d = userDocs[uid];
              return { exists: Boolean(d), data: () => d };
            },
          };
        },
      };
    },
  };

  assert.equal(await isAdminCaller(db, { auth: { uid: 'x', token: { admin: true } } }), true);
  assert.equal(await isAdminCaller(db, { auth: { uid: 'y', token: { owner: true } } }), true);
  assert.equal(await isAdminCaller(db, { auth: { uid: 'z', token: { email: 'sanadpsy@gmail.com' } } }), true);
  assert.equal(await isAdminCaller(db, { auth: { uid: 'adminRoleUid', token: {} } }), true);
  assert.equal(await isAdminCaller(db, { auth: { uid: 'ownerRoleUid', token: {} } }), true);
  assert.equal(await isAdminCaller(db, { auth: { uid: 'forgedIsOwnerUid', token: {} } }), false);
  assert.equal(await isAdminCaller(db, { auth: { uid: 'regularUid', token: {} } }), false);
  assert.equal(await isAdminCaller(db, { auth: null }), false);
});

test('analyzeAllUsersPage caps to 50, never writes ai_context/patterns on cache miss, and caches page 1', async () => {
  const cacheStore = new Map();
  let patternSetCalls = 0;
  let usersLimitUsed = null;
  const now = Date.parse('2026-12-17T12:00:00Z');

  const users = Array.from({ length: 60 }, (_, i) => ({
    id: `u${i + 1}`,
    data: () => ({
      name: `User ${i + 1}`,
      email: `u${i + 1}@example.com`,
      last_mood_at: i === 0 ? new Date(now - 2 * 24 * 3600 * 1000).toISOString() : null,
      total_mood_entries: i === 0 ? 5 : null,
    }),
  }));

  const db = {
    collection(name) {
      if (name === 'admin_cache') {
        return {
          doc(id) {
            return {
              async get() {
                const v = cacheStore.get(id);
                return { exists: Boolean(v), data: () => v };
              },
              async set(val) {
                cacheStore.set(id, val);
              },
            };
          },
        };
      }
      if (name === 'users') {
        let limitVal = 50;
        return {
          orderBy() { return this; },
          limit(n) {
            limitVal = n;
            usersLimitUsed = n;
            return this;
          },
          startAfter() { return this; },
          async get() {
            const slice = users.slice(0, limitVal);
            return { empty: slice.length === 0, docs: slice };
          },
          doc(uid) {
            return {
              collection(sub) {
                if (sub === 'ai_context') {
                  return {
                    doc() {
                      return {
                        async get() {
                          if (uid === 'u1') {
                            return {
                              exists: true,
                              data: () => ({
                                data: { dominantMood: 'anxious', trend: 'worsening', riskLevel: 'high' },
                              }),
                            };
                          }
                          // Missing pattern cache for all other users!
                          return { exists: false, data: () => null };
                        },
                        async set() {
                          patternSetCalls++;
                          throw new Error('Must never write patterns synchronously in analyzeAllUsersPage');
                        },
                      };
                    },
                  };
                }
                // mood_entries subcollection
                return {
                  orderBy() { return this; },
                  limit() { return this; },
                  async get() { return { docs: [] }; },
                  count() {
                    return {
                      async get() { return { data: () => ({ count: 0 }) }; },
                    };
                  },
                };
              },
            };
          },
        };
      }
      throw new Error(`Unexpected collection ${name}`);
    },
  };

  const res = await analyzeAllUsersPage(db, { now });
  assert.equal(usersLimitUsed, 50);
  assert.equal(res.users.length, 50);
  assert.equal(res.nextCursor, 'u50');
  assert.equal(patternSetCalls, 0);
  assert.equal(res.users[0].hasPatterns, true);
  assert.equal(res.users[0].riskLevel, 'high');
  assert.equal(res.users[0].totalMoodEntries, 5);
  assert.equal(res.users[1].hasPatterns, false);
  assert.equal(res.users[1].riskLevel, null);
  assert.equal(res.summary.byRisk.high, 1);
  assert.equal(res.summary.activeLoggers7d, 1);
  assert.equal(res.cached, false);

  // Subsequent page-1 call within 5m returns cached snapshot
  const cachedRes = await analyzeAllUsersPage(db, { now: now + 60_000 });
  assert.equal(cachedRes.cached, true);
  assert.equal(cachedRes.users.length, 50);
});

test('analyzeAllUsersPage handles empty users collection cleanly', async () => {
  const db = {
    collection(name) {
      if (name === 'admin_cache') {
        return {
          doc() {
            return {
              async get() { return { exists: false }; },
              async set() {},
            };
          },
        };
      }
      return {
        orderBy() { return this; },
        limit() { return this; },
        async get() { return { empty: true, docs: [] }; },
      };
    },
  };

  const res = await analyzeAllUsersPage(db, { pageSize: 50 });
  assert.deepEqual(res.users, []);
  assert.equal(res.nextCursor, null);
  assert.equal(res.summary.total, 0);
  assert.equal(res.summary.activeLoggers7d, 0);
});
