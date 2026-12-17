'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { buildNotificationDoc } = require('../lib/adminNotifications');
const {
  CAMPAIGN_SOURCE_ADMIN,
  isValidCampaignId,
  extractTrustedCampaignId,
  recordCampaignDeliveryMetric,
  recordCampaignOpenMetric,
} = require('../lib/campaignTelemetry');

/**
 * Minimal in-memory Firestore mock supporting `collection(name).doc(id)`
 * and atomic `runTransaction(tx => ...)` with `tx.get` and `tx.update`
 * (and deliberately throwing if `.set` is ever called on campaigns).
 */
function createMockDb(initialCollections = {}) {
  const store = new Map();
  for (const [col, docs] of Object.entries(initialCollections)) {
    const colMap = new Map();
    for (const [id, data] of Object.entries(docs)) {
      colMap.set(id, structuredClone(data));
    }
    store.set(col, colMap);
  }

  function applyUpdate(existing, patch) {
    const next = { ...existing };
    for (const [k, v] of Object.entries(patch)) {
      if (v && typeof v === 'object' && v.__op === 'inc') {
        next[k] = Number(next[k] || 0) + v.by;
      } else {
        next[k] = v;
      }
    }
    return next;
  }

  function docRef(col, id) {
    return {
      _col: col,
      id,
      path: `${col}/${id}`,
      set() {
        throw new Error(`Unexpected .set() call on ${col}/${id}; must use tx.update on existing docs`);
      },
    };
  }

  const db = {
    _store: store,
    collection(col) {
      return {
        doc(id) {
          if (typeof id !== 'string' || id.includes('/')) {
            throw new Error(`Invalid doc id passed to Firestore: ${id}`);
          }
          return docRef(col, id);
        },
      };
    },
    getDocData(col, id) {
      const colMap = store.get(col);
      if (!colMap || !colMap.has(id)) return undefined;
      return colMap.get(id);
    },
    async runTransaction(fn) {
      const staged = [];
      const tx = {
        async get(ref) {
          const colMap = store.get(ref._col);
          const exists = Boolean(colMap && colMap.has(ref.id));
          return {
            exists,
            id: ref.id,
            ref,
            data: () => (exists ? structuredClone(colMap.get(ref.id)) : undefined),
          };
        },
        update(ref, patch) {
          const colMap = store.get(ref._col);
          if (!colMap || !colMap.has(ref.id)) {
            throw new Error(`NOT_FOUND: ${ref.path}`);
          }
          staged.push({ ref, patch });
        },
        set(ref) {
          throw new Error(`Unexpected tx.set() call on ${ref.path}; ghost doc creation forbidden`);
        },
      };
      const result = await fn(tx);
      for (const { ref, patch } of staged) {
        const colMap = store.get(ref._col);
        colMap.set(ref.id, applyUpdate(colMap.get(ref.id), patch));
      }
      return result;
    },
  };

  return db;
}

const ts = () => 'SERVER_TS';
const inc = (by) => ({ __op: 'inc', by });

test('isValidCampaignId strictly validates [A-Za-z0-9_-]{1,128}', () => {
  assert.equal(isValidCampaignId('camp-123_ABC'), true);
  assert.equal(isValidCampaignId('a'), true);
  assert.equal(isValidCampaignId('x'.repeat(128)), true);

  assert.equal(isValidCampaignId(''), false);
  assert.equal(isValidCampaignId('x'.repeat(129)), false);
  assert.equal(isValidCampaignId('../users/admin'), false);
  assert.equal(isValidCampaignId('camp/subdoc'), false);
  assert.equal(isValidCampaignId('camp with space'), false);
  assert.equal(isValidCampaignId('camp.dot'), false);
  assert.equal(isValidCampaignId(null), false);
  assert.equal(isValidCampaignId(12345), false);
});

test('extractTrustedCampaignId accepts only server/admin campaign notifications', () => {
  const validDoc = buildNotificationDoc({
    userId: 'u-1',
    title: 'تحديث',
    body: 'محتوى جديد',
    campaignId: 'camp_2026_12',
    isTest: false,
    createdAt: 'TS',
  });
  assert.equal(validDoc.campaign_source, CAMPAIGN_SOURCE_ADMIN);
  assert.equal(extractTrustedCampaignId(validDoc), 'camp_2026_12');

  // Test notification is never counted as a campaign notification
  const testDoc = buildNotificationDoc({
    userId: 'admin-1',
    title: 'تجربة',
    body: 'اختبار',
    campaignId: 'camp_2026_12',
    isTest: true,
    createdAt: 'TS',
  });
  assert.equal(testDoc.campaign_source, undefined);
  assert.equal(testDoc.data.campaign_id, undefined);
  assert.equal(extractTrustedCampaignId(testDoc), null);

  // User-forged notification missing campaign_source is rejected
  assert.equal(
    extractTrustedCampaignId({
      user_id: 'u-1',
      type: 'system',
      push_fcm: true,
      data: { is_announcement: true, campaign_id: 'camp_2026_12' },
    }),
    null
  );

  // Top-level campaign_id without server envelope is rejected
  assert.equal(
    extractTrustedCampaignId({
      user_id: 'u-1',
      campaign_id: 'camp_2026_12',
    }),
    null
  );

  // Path-containing campaign_id is rejected even if source were forged
  assert.equal(
    extractTrustedCampaignId({
      campaign_source: CAMPAIGN_SOURCE_ADMIN,
      type: 'system',
      push_fcm: true,
      data: { is_announcement: true, campaign_id: 'bad/path' },
    }),
    null
  );

  // buildNotificationDoc rejects invalid campaignId at construction time
  assert.throws(
    () =>
      buildNotificationDoc({
        userId: 'u-1',
        title: 't',
        body: 'b',
        campaignId: '../ghost',
        isTest: false,
      }),
    /Invalid campaignId/
  );
});

test('recordCampaignDeliveryMetric updates existing campaign once and refuses ghost docs', async () => {
  const notifDoc = buildNotificationDoc({
    userId: 'u-1',
    title: 'حملة',
    body: 'رسالة',
    campaignId: 'camp-live-1',
    isTest: false,
    createdAt: 'TS',
  });

  const db = createMockDb({
    notification_campaigns: {
      'camp-live-1': { fcm_sent_count: 0, fcm_failed_count: 0, fcm_no_token_count: 0 },
    },
    notifications: {
      'n-1': notifDoc,
    },
  });

  const notifRef = db.collection('notifications').doc('n-1');
  const first = await recordCampaignDeliveryMetric({
    db,
    notifRef,
    notifData: notifDoc,
    pushStatus: 'sent',
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(first, {
    updated: true,
    campaignId: 'camp-live-1',
    metricField: 'fcm_sent_count',
  });
  assert.equal(db.getDocData('notification_campaigns', 'camp-live-1').fcm_sent_count, 1);
  assert.equal(db.getDocData('notifications', 'n-1').delivery_counted_at, 'SERVER_TS');

  // Re-running on trigger retry is idempotent (no double count)
  const retry = await recordCampaignDeliveryMetric({
    db,
    notifRef,
    notifData: notifDoc,
    pushStatus: 'sent',
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(retry, { updated: false, reason: 'already_counted' });
  assert.equal(db.getDocData('notification_campaigns', 'camp-live-1').fcm_sent_count, 1);

  // Non-existent campaign doc must NOT be created (no ghost docs)
  const ghostNotif = buildNotificationDoc({
    userId: 'u-2',
    title: 'حملة',
    body: 'رسالة',
    campaignId: 'ghost-campaign',
    isTest: false,
    createdAt: 'TS',
  });
  db._store.get('notifications').set('n-ghost', ghostNotif);
  const ghostRes = await recordCampaignDeliveryMetric({
    db,
    notifRef: db.collection('notifications').doc('n-ghost'),
    notifData: ghostNotif,
    pushStatus: 'failed',
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(ghostRes, { updated: false, reason: 'campaign_not_found' });
  assert.equal(db.getDocData('notification_campaigns', 'ghost-campaign'), undefined);

  // Untrusted user notification is ignored
  const forgedRes = await recordCampaignDeliveryMetric({
    db,
    notifRef,
    notifData: { user_id: 'attacker', campaign_id: 'camp-live-1' },
    pushStatus: 'sent',
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(forgedRes, { updated: false, reason: 'untrusted_or_invalid_campaign' });
  assert.equal(db.getDocData('notification_campaigns', 'camp-live-1').fcm_sent_count, 1);
});

test('recordCampaignOpenMetric increments opened_count exactly once across repeated is_read toggles', async () => {
  const baseNotif = buildNotificationDoc({
    userId: 'u-1',
    title: 'حملة',
    body: 'افتح الآن',
    campaignId: 'camp-open-1',
    isTest: false,
    createdAt: 'TS',
  });

  const db = createMockDb({
    notification_campaigns: {
      'camp-open-1': { opened_count: 0 },
    },
    notifications: {
      'n-open': { ...baseNotif, is_read: true },
    },
  });

  const notifRef = db.collection('notifications').doc('n-open');

  // First false -> true transition increments opened_count to 1 and stamps opened_counted_at
  const firstOpen = await recordCampaignOpenMetric({
    db,
    notifRef,
    beforeData: { ...baseNotif, is_read: false },
    afterData: { ...baseNotif, is_read: true },
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(firstOpen, { updated: true, campaignId: 'camp-open-1' });
  assert.equal(db.getDocData('notification_campaigns', 'camp-open-1').opened_count, 1);
  assert.equal(db.getDocData('notifications', 'n-open').opened_counted_at, 'SERVER_TS');

  // Attacker toggles is_read: true -> false -> true: even if event snapshot omitted opened_counted_at,
  // transactional fresh read sees opened_counted_at and refuses a second increment.
  const secondOpenStaleEvent = await recordCampaignOpenMetric({
    db,
    notifRef,
    beforeData: { ...baseNotif, is_read: false },
    afterData: { ...baseNotif, is_read: true },
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(secondOpenStaleEvent, { updated: false, reason: 'already_counted' });
  assert.equal(db.getDocData('notification_campaigns', 'camp-open-1').opened_count, 1);

  // Fast-path guard when opened_counted_at is already in afterData
  const thirdOpen = await recordCampaignOpenMetric({
    db,
    notifRef,
    beforeData: { ...baseNotif, is_read: false, opened_counted_at: 'SERVER_TS' },
    afterData: { ...baseNotif, is_read: true, opened_counted_at: 'SERVER_TS' },
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(thirdOpen, { updated: false, reason: 'already_counted' });
  assert.equal(db.getDocData('notification_campaigns', 'camp-open-1').opened_count, 1);
});

test('recordCampaignOpenMetric refuses ghost campaigns, invalid IDs, and non-campaign notifications', async () => {
  const ghostNotif = buildNotificationDoc({
    userId: 'u-1',
    title: 'حملة',
    body: 'رسالة',
    campaignId: 'does-not-exist',
    isTest: false,
    createdAt: 'TS',
  });

  const db = createMockDb({
    notification_campaigns: {},
    notifications: {
      'n-ghost': { ...ghostNotif, is_read: true },
      'n-user': {
        user_id: 'u-1',
        type: 'community_like',
        is_read: true,
        data: { campaign_id: 'does-not-exist' },
      },
    },
  });

  const ghostRes = await recordCampaignOpenMetric({
    db,
    notifRef: db.collection('notifications').doc('n-ghost'),
    beforeData: { ...ghostNotif, is_read: false },
    afterData: { ...ghostNotif, is_read: true },
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(ghostRes, { updated: false, reason: 'campaign_not_found' });
  assert.equal(db.getDocData('notification_campaigns', 'does-not-exist'), undefined);

  const userRes = await recordCampaignOpenMetric({
    db,
    notifRef: db.collection('notifications').doc('n-user'),
    beforeData: { user_id: 'u-1', is_read: false, data: { campaign_id: 'does-not-exist' } },
    afterData: { user_id: 'u-1', is_read: true, data: { campaign_id: 'does-not-exist' } },
    serverTimestamp: ts,
    increment: inc,
  });
  assert.deepEqual(userRes, { updated: false, reason: 'untrusted_or_invalid_campaign' });
});
