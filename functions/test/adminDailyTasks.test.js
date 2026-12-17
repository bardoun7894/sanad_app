'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const {
  getRiyadhDateKey,
  getUpcomingRiyadhDateKeys,
  autoTaskDocId,
  buildDailyTaskSpecs,
  reconcileAdminDailyTasksForDate,
} = require('../lib/adminDailyTasks');

test('getRiyadhDateKey shifts UTC to Asia/Riyadh (UTC+3)', () => {
  // 2026-12-17T21:30:00Z -> 2026-12-18 00:30 in Riyadh
  const dt = new Date('2026-12-17T21:30:00Z');
  assert.equal(getRiyadhDateKey(dt), '2026-12-18');
  assert.deepEqual(getUpcomingRiyadhDateKeys(dt, 3), [
    '2026-12-18',
    '2026-12-19',
    '2026-12-20',
  ]);
});

test('buildDailyTaskSpecs returns empty list when all live signals are zero (zero-noise auto-hide)', () => {
  const specs = buildDailyTaskSpecs(
    {
      coinMilestoneAlerts: [],
      riskAlerts: [],
      musaidRiskAlerts: [],
      unreadSupportChats: [],
      incompleteProfilesCount: 0,
      escalatedIncompleteProfiles: [],
      pendingVerificationsCount: 0,
      pendingBookingsCount: 0,
      pendingTherapistsCount: 0,
      pendingCommunityReportsCount: 0,
      missingQuoteDates: [],
      missingChallengeDates: [],
    },
    '2026-12-17'
  );
  assert.equal(specs.length, 0);
});

test('buildDailyTaskSpecs generates named coin milestone, 4x escalation, unread chat, and calendar gap tasks with direct routes', () => {
  const specs = buildDailyTaskSpecs(
    {
      coinMilestoneAlerts: [
        {
          uid: 'u_mohaned',
          userName: 'مهند جونيور',
          coins: 15,
          threshold: 15,
          rewardLabelAr: 'خصم 10%',
          rewardLabelEn: '10% discount',
          route: '/admin/users/u_mohaned',
        },
      ],
      riskAlerts: [{ userId: 'u_risk', userName: 'أحمد' }],
      musaidRiskAlerts: [],
      unreadSupportChats: [{ userId: 'u_chat', userName: 'سارة', unreadCount: 2 }],
      incompleteProfilesCount: 190,
      escalatedIncompleteProfiles: [
        { uid: 'u_esc1', displayName: 'خالد', reminderCount: 4 },
      ],
      pendingVerificationsCount: 0,
      pendingBookingsCount: 3,
      pendingTherapistsCount: 0,
      pendingCommunityReportsCount: 0,
      missingQuoteDates: ['2026-12-19'],
      missingChallengeDates: [],
    },
    '2026-12-17'
  );

  const byKey = new Map(specs.map((s) => [s.auto_key, s]));
  assert.ok(byKey.has('risk_alerts'));
  assert.equal(byKey.get('risk_alerts').route, '/admin/crisis-alerts');
  assert.match(byKey.get('risk_alerts').title_ar, /أحمد/);

  assert.ok(byKey.has('coin_u_mohaned_15'));
  assert.equal(byKey.get('coin_u_mohaned_15').route, '/admin/users/u_mohaned');
  assert.match(byKey.get('coin_u_mohaned_15').title_ar, /مهند جونيور/);
  assert.match(byKey.get('coin_u_mohaned_15').title_ar, /15/);
  assert.match(byKey.get('coin_u_mohaned_15').title_ar, /خصم 10%/);

  assert.ok(byKey.has('support_chats'));
  assert.equal(byKey.get('support_chats').route, '/admin/chat/detail/u_chat');

  assert.ok(byKey.has('incomplete_4x'));
  assert.equal(byKey.get('incomplete_4x').route, '/admin/users/u_esc1');
  assert.match(byKey.get('incomplete_4x').title_ar, /خالد/);

  assert.ok(byKey.has('incomplete_profiles'));
  assert.match(byKey.get('incomplete_profiles').title_ar, /190/);

  assert.ok(byKey.has('bookings_pending'));
  assert.equal(byKey.get('bookings_pending').route, '/admin/bookings');

  assert.ok(byKey.has('calendar_quotes_gap'));
  assert.equal(byKey.get('calendar_quotes_gap').route, '/admin/cms/quotes');

  // Zero-count categories must be omitted
  assert.equal(byKey.has('payment_verifications'), false);
  assert.equal(byKey.has('therapists_pending'), false);
  assert.equal(byKey.has('calendar_challenges_gap'), false);
});

test('reconcileAdminDailyTasksForDate preserves done/dismissed/manual tasks and removes stale uncompleted auto tasks', async () => {
  const dateKey = '2026-12-17';
  const staleId = autoTaskDocId(dateKey, 'bookings_pending');
  const dismissedId = autoTaskDocId(dateKey, 'coin_u1_15');
  const manualId = 'manual_task_1';

  const store = {
    admin_daily_tasks: new Map([
      [staleId, { source: 'auto', auto_key: 'bookings_pending', date_key: dateKey, done: false }],
      [dismissedId, { source: 'auto', auto_key: 'coin_u1_15', date_key: dateKey, done: false, dismissed: true }],
      [manualId, { source: 'manual', title: 'مهمة يدوية', date_key: dateKey, done: false }],
    ]),
    admin_coin_milestone_alerts: new Map([
      [
        'u1_15',
        { uid: 'u1', user_name: 'عميل 1', coins: 15, threshold: 15, acknowledged: false },
      ],
      [
        'u2_30',
        { uid: 'u2', user_name: 'عميل 2', coins: 30, threshold: 30, acknowledged: false },
      ],
    ]),
    risk_alerts: new Map(),
    musaid_risk_alerts: new Map(),
    support_chats: new Map(),
    users: new Map(),
    payment_verifications: new Map(),
    bookings: new Map(),
    therapists: new Map(),
    community_reports: new Map(),
    daily_quotes: new Map([
      ['q1', { scheduled_date: '2026-12-17', is_active: true }],
      ['q2', { scheduled_date: '2026-12-18', is_active: true }],
      ['q3', { scheduled_date: '2026-12-19', is_active: true }],
    ]),
    daily_challenges: new Map([
      ['c1', { scheduled_date: '2026-12-17', is_active: true }],
      ['c2', { scheduled_date: '2026-12-18', is_active: true }],
      ['c3', { scheduled_date: '2026-12-19', is_active: true }],
    ]),
  };

  function makeCol(name) {
    const map = store[name] || new Map();
    const filterDocs = (predicates = []) => {
      const docs = [];
      for (const [id, data] of map.entries()) {
        const ok = predicates.every(([field, op, val]) => {
          const v = data[field];
          if (op === '==') return v === val;
          if (op === '>') return Number(v) > Number(val);
          if (op === 'in') return Array.isArray(val) && val.includes(v);
          return true;
        });
        if (ok) {
          docs.push({
            id,
            data: () => ({ ...data }),
            ref: { _col: name, _id: id },
          });
        }
      }
      return docs;
    };
    const buildQuery = (predicates = []) => ({
      where(f, op, v) {
        return buildQuery([...predicates, [f, op, v]]);
      },
      limit() {
        return buildQuery(predicates);
      },
      async get() {
        return { docs: filterDocs(predicates) };
      },
    });
    return {
      where: (f, op, v) => buildQuery([[f, op, v]]),
      limit: () => buildQuery([]),
      doc: (id) => ({ _col: name, _id: id }),
      get: async () => ({ docs: filterDocs([]) }),
    };
  }

  const fakeDb = {
    collection: (name) => makeCol(name),
    batch() {
      const ops = [];
      return {
        set(ref, data, opts) {
          ops.push({ type: 'set', ref, data, merge: !!(opts && opts.merge) });
        },
        delete(ref) {
          ops.push({ type: 'delete', ref });
        },
        async commit() {
          for (const op of ops) {
            const m = store[op.ref._col];
            if (op.type === 'delete') {
              m.delete(op.ref._id);
            } else if (op.type === 'set') {
              const prev = op.merge ? m.get(op.ref._id) || {} : {};
              m.set(op.ref._id, { ...prev, ...op.data });
            }
          }
        },
      };
    },
  };

  const res = await reconcileAdminDailyTasksForDate(fakeDb, {
    now: new Date('2026-12-17T10:00:00Z'),
    dateKey,
    generatedBy: 'test_admin',
  });

  assert.equal(res.dateKey, dateKey);
  assert.equal(res.removedCount, 1); // stale bookings_pending removed
  assert.equal(store.admin_daily_tasks.has(staleId), false);
  // dismissed task stayed dismissed and untouched
  assert.equal(store.admin_daily_tasks.get(dismissedId).dismissed, true);
  // manual task untouched
  assert.equal(store.admin_daily_tasks.has(manualId), true);
  // new coin_u2_30 created
  const newCoinId = autoTaskDocId(dateKey, 'coin_u2_30');
  assert.equal(store.admin_daily_tasks.has(newCoinId), true);
  assert.match(store.admin_daily_tasks.get(newCoinId).title_ar, /عميل 2/);
});
