'use strict';

const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  increment,
  limit,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} = require('firebase/firestore');

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-sanad-spec017-rules',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8'),
    },
  });
});

after(async () => env?.cleanup());
beforeEach(async () => env.clearFirestore());

const user1Db = () => env.authenticatedContext('user1', { admin: false }).firestore();
const user2Db = () => env.authenticatedContext('user2', { admin: false }).firestore();
const adminDb = () => env.authenticatedContext('staff1', { admin: true }).firestore();
const superAdminDb = () =>
  env.authenticatedContext('super1', { email: 'mbardouni44@gmail.com' }).firestore();
const anonDb = () => env.unauthenticatedContext().firestore();

async function seedContent() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'content/pub_1'), {
      title: 'Breathing Calm',
      type: 'article',
      is_published: true,
      views_count: 10,
      completions_count: 2,
      rating: 4.5,
    });
    await setDoc(doc(db, 'content/pub_zero'), {
      title: 'Fresh Exercise',
      type: 'exercise',
      is_published: true,
    });
    await setDoc(doc(db, 'content/draft_1'), {
      title: 'Unpublished Draft',
      type: 'article',
      is_published: false,
      views_count: 0,
      completions_count: 0,
    });
    await setDoc(doc(db, 'content/legacy_no_flag'), {
      title: 'Legacy Doc Without is_published',
      type: 'video',
      views_count: 5,
    });
    await setDoc(doc(db, 'content/pub_corrupt_counter'), {
      title: 'Corrupt Counter Doc',
      type: 'article',
      is_published: true,
      views_count: null,
      completions_count: -5,
    });
  });
}

async function seedEngagementEvent(id = 'evt_seed') {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), `content_engagement_events/${id}`), {
      uid: 'user1',
      content_id: 'pub_1',
      content_type: 'article',
      event_type: 'view',
      created_at: Timestamp.now(),
      platform: 'ios',
    });
  });
}

async function seedAdminCache() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'admin_cache/content_analytics'), {
      generated_at: Timestamp.now(),
      total_views: 420,
    });
  });
}

// ---------------------------------------------------------------------------
// 1. content/{docId}
// ---------------------------------------------------------------------------

test('content: public read; admin-only create and delete', async () => {
  await seedContent();

  // Public read (get + list)
  await assertSucceeds(getDoc(doc(anonDb(), 'content/pub_1')));
  await assertSucceeds(getDoc(doc(user1Db(), 'content/pub_1')));
  await assertSucceeds(getDoc(doc(adminDb(), 'content/draft_1')));
  await assertSucceeds(getDocs(collection(anonDb(), 'content')));

  // Non-admin create denied
  await assertFails(
    setDoc(doc(anonDb(), 'content/anon_doc'), {
      title: 'Unauthorized',
      is_published: true,
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content/user_doc'), {
      title: 'Unauthorized',
      is_published: true,
    })
  );

  // Admin create succeeds
  await assertSucceeds(
    setDoc(doc(adminDb(), 'content/admin_doc'), {
      title: 'Official Article',
      type: 'article',
      is_published: true,
      views_count: 0,
      completions_count: 0,
    })
  );

  // Non-admin delete denied; admin delete succeeds
  await assertFails(deleteDoc(doc(anonDb(), 'content/pub_1')));
  await assertFails(deleteDoc(doc(user1Db(), 'content/pub_1')));
  await assertSucceeds(deleteDoc(doc(adminDb(), 'content/admin_doc')));
});

test('content: authenticated users may increment views_count OR completions_count by +1 on published docs', async () => {
  await seedContent();

  // Explicit +1 and FieldValue.increment(1) on existing counters
  await assertSucceeds(updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: 11 }));
  await assertSucceeds(
    updateDoc(doc(user2Db(), 'content/pub_1'), { views_count: increment(1) })
  );
  await assertSucceeds(
    updateDoc(doc(user1Db(), 'content/pub_1'), { completions_count: 3 })
  );
  await assertSucceeds(
    updateDoc(doc(user2Db(), 'content/pub_1'), { completions_count: increment(1) })
  );

  // Missing counters default to 0 -> +1 succeeds
  await assertSucceeds(
    updateDoc(doc(user1Db(), 'content/pub_zero'), { views_count: increment(1) })
  );
  await assertSucceeds(
    updateDoc(doc(user1Db(), 'content/pub_zero'), { completions_count: 1 })
  );

  // Unauthenticated cannot increment
  await assertFails(
    updateDoc(doc(anonDb(), 'content/pub_1'), { views_count: increment(1) })
  );
  await assertFails(
    updateDoc(doc(anonDb(), 'content/pub_1'), { completions_count: increment(1) })
  );
});

test('content: rejects non-published docs, invalid deltas, non-int types, multi-field, and metadata tampering', async () => {
  await seedContent();

  // Draft and missing is_published rejected
  await assertFails(
    updateDoc(doc(user1Db(), 'content/draft_1'), { views_count: 1 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/draft_1'), { completions_count: increment(1) })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/legacy_no_flag'), { views_count: 6 })
  );

  // Invalid deltas: +2, -1, 0 (no-op), empty update, and merge-create on missing doc
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: 12 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: increment(2) })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: 9 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: increment(-1) })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: 10 })
  );
  await assertFails(updateDoc(doc(user1Db(), 'content/pub_1'), {}));
  await assertFails(
    setDoc(
      doc(user1Db(), 'content/does_not_exist'),
      { views_count: 1 },
      { merge: true }
    )
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { completions_count: 4 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { completions_count: 1 })
  );

  // Type juggling and field deletion
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: 10.5 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: increment(1.5) })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: '11' })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: null })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { views_count: deleteField() })
  );

  // Corrupt existing counters (null or negative) cannot be incremented by non-admin
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_corrupt_counter'), { views_count: 1 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_corrupt_counter'), { completions_count: -4 })
  );

  // Both counters at once rejected
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), {
      views_count: 11,
      completions_count: 3,
    })
  );

  // Metadata tampering alone or piggybacked on valid +1 increment rejected
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { title: 'Hacked Title' })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { is_published: false })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), { rating: 5.0 })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), {
      views_count: 11,
      title: 'Piggybacked Hack',
    })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), {
      completions_count: 3,
      is_published: false,
    })
  );
  await assertFails(
    updateDoc(doc(user1Db(), 'content/pub_1'), {
      views_count: 11,
      extra_field: 'injected',
    })
  );
});

test('content: admins may perform arbitrary updates including legacy and corrupt docs', async () => {
  await seedContent();

  await assertSucceeds(
    updateDoc(doc(adminDb(), 'content/pub_1'), {
      title: 'Updated Breathing Calm',
      rating: 4.9,
      views_count: 500,
    })
  );
  await assertSucceeds(
    updateDoc(doc(adminDb(), 'content/draft_1'), {
      is_published: true,
      title: 'Now Published',
    })
  );
  // Edge cases: legacy doc missing is_published, deleting a counter, repairing null counter
  await assertSucceeds(
    updateDoc(doc(adminDb(), 'content/legacy_no_flag'), { is_published: true })
  );
  await assertSucceeds(
    updateDoc(doc(adminDb(), 'content/pub_1'), { views_count: deleteField() })
  );
  await assertSucceeds(
    updateDoc(doc(adminDb(), 'content/pub_corrupt_counter'), { views_count: 0 })
  );
});

// ---------------------------------------------------------------------------
// 2. content_engagement_events/{eventId}
// ---------------------------------------------------------------------------

test('content_engagement_events: admin-only read and list', async () => {
  await seedEngagementEvent('evt_1');

  // Unauthenticated denied
  await assertFails(getDoc(doc(anonDb(), 'content_engagement_events/evt_1')));
  await assertFails(getDocs(collection(anonDb(), 'content_engagement_events')));

  // Regular users (even event owner user1) denied
  await assertFails(getDoc(doc(user1Db(), 'content_engagement_events/evt_1')));
  await assertFails(getDocs(collection(user1Db(), 'content_engagement_events')));
  await assertFails(getDoc(doc(user2Db(), 'content_engagement_events/evt_1')));

  // Admin get and ordered list query succeed
  await assertSucceeds(getDoc(doc(adminDb(), 'content_engagement_events/evt_1')));
  await assertSucceeds(
    getDocs(
      query(
        collection(adminDb(), 'content_engagement_events'),
        orderBy('created_at', 'desc'),
        limit(50)
      )
    )
  );
});

test('content_engagement_events: authenticated users can create valid self-owned events', async () => {
  // With serverTimestamp() and platform
  await assertSucceeds(
    setDoc(doc(user1Db(), 'content_engagement_events/evt_ios'), {
      uid: 'user1',
      content_id: 'pub_1',
      content_type: 'article',
      event_type: 'view',
      created_at: serverTimestamp(),
      platform: 'ios',
    })
  );

  // Without optional platform, explicit Timestamp, exercise + complete
  await assertSucceeds(
    setDoc(doc(user1Db(), 'content_engagement_events/evt_no_plat'), {
      uid: 'user1',
      content_id: 'ex_1',
      content_type: 'exercise',
      event_type: 'complete',
      created_at: Timestamp.now(),
    })
  );

  // Remaining enums + 1-char and 128-char content_id boundaries
  await assertSucceeds(
    setDoc(doc(user1Db(), 'content_engagement_events/evt_min_id'), {
      uid: 'user1',
      content_id: 'a',
      content_type: 'video',
      event_type: 'view',
      created_at: serverTimestamp(),
      platform: 'android',
    })
  );
  await assertSucceeds(
    setDoc(doc(user1Db(), 'content_engagement_events/evt_max_id'), {
      uid: 'user1',
      content_id: 'x'.repeat(128),
      content_type: 'article',
      event_type: 'complete',
      created_at: serverTimestamp(),
      platform: 'web',
    })
  );
  await assertSucceeds(
    setDoc(doc(user1Db(), 'content_engagement_events/evt_other_plat'), {
      uid: 'user1',
      content_id: 'pub_other',
      content_type: 'video',
      event_type: 'complete',
      created_at: serverTimestamp(),
      platform: 'other',
    })
  );
});

test('content_engagement_events: rejects unauthenticated, spoofed uid, schema pollution, and invalid fields', async () => {
  const validBase = () => ({
    uid: 'user1',
    content_id: 'pub_1',
    content_type: 'article',
    event_type: 'view',
    created_at: serverTimestamp(),
    platform: 'ios',
  });

  // Unauthenticated
  await assertFails(
    setDoc(doc(anonDb(), 'content_engagement_events/e_anon'), validBase())
  );

  // Spoofed uid (regular user and even admin client cannot forge another uid)
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_spoof'), {
      ...validBase(),
      uid: 'user2',
    })
  );
  await assertFails(
    setDoc(doc(adminDb(), 'content_engagement_events/e_admin_spoof'), {
      ...validBase(),
      uid: 'user1',
    })
  );

  // Extra / unexpected field (schema pollution)
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_extra'), {
      ...validBase(),
      extra: 'malicious',
    })
  );

  // Missing required fields (one by one)
  for (const field of ['uid', 'content_id', 'content_type', 'event_type', 'created_at']) {
    const payload = validBase();
    delete payload[field];
    await assertFails(
      setDoc(doc(user1Db(), `content_engagement_events/e_missing_${field}`), payload)
    );
  }

  // Invalid content_id (empty, whitespace-only, >128 chars, non-string)
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_empty_id'), {
      ...validBase(),
      content_id: '',
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_ws_id'), {
      ...validBase(),
      content_id: '   ',
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_long_id'), {
      ...validBase(),
      content_id: 'x'.repeat(129),
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_int_id'), {
      ...validBase(),
      content_id: 12345,
    })
  );

  // Invalid content_type
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_bad_ctype'), {
      ...validBase(),
      content_type: 'podcast',
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_int_ctype'), {
      ...validBase(),
      content_type: 1,
    })
  );

  // Invalid event_type
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_bad_etype'), {
      ...validBase(),
      event_type: 'share',
    })
  );

  // Invalid created_at (string, number, null)
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_str_ts'), {
      ...validBase(),
      created_at: '2026-12-17T00:00:00Z',
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_num_ts'), {
      ...validBase(),
      created_at: Date.now(),
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_null_ts'), {
      ...validBase(),
      created_at: null,
    })
  );

  // Invalid platform (unknown string, null, number)
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_bad_plat'), {
      ...validBase(),
      platform: 'windows',
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_null_plat'), {
      ...validBase(),
      platform: null,
    })
  );
  await assertFails(
    setDoc(doc(user1Db(), 'content_engagement_events/e_num_plat'), {
      ...validBase(),
      platform: 42,
    })
  );
});

test('content_engagement_events: strictly immutable (update and delete denied for everyone including admins)', async () => {
  await seedEngagementEvent('evt_immutable');

  for (const db of [anonDb(), user1Db(), user2Db(), adminDb(), superAdminDb()]) {
    await assertFails(
      updateDoc(doc(db, 'content_engagement_events/evt_immutable'), {
        event_type: 'complete',
      })
    );
    await assertFails(
      deleteDoc(doc(db, 'content_engagement_events/evt_immutable'))
    );
  }
});

// ---------------------------------------------------------------------------
// 3. admin_cache/{docId}
// ---------------------------------------------------------------------------

test('admin_cache: denies all client reads and writes including admins and super-admins', async () => {
  await seedAdminCache();

  for (const db of [anonDb(), user1Db(), adminDb(), superAdminDb()]) {
    await assertFails(getDoc(doc(db, 'admin_cache/content_analytics')));
    await assertFails(getDocs(collection(db, 'admin_cache')));
    await assertFails(
      setDoc(doc(db, 'admin_cache/usage_insights_30'), { total: 1 })
    );
    await assertFails(
      updateDoc(doc(db, 'admin_cache/content_analytics'), { total_views: 999 })
    );
    await assertFails(deleteDoc(doc(db, 'admin_cache/content_analytics')));
    // Nested subcollection under admin_cache also denied via default deny
    await assertFails(
      setDoc(doc(db, 'admin_cache/content_analytics/nested/doc1'), { a: 1 })
    );
  }
});
