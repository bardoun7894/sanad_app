'use strict';
const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
} = require('firebase/firestore');

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-sanad-owasp-rules',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8'),
    },
  });
});

after(async () => env?.cleanup());
beforeEach(async () => env.clearFirestore());

const unauthDb = () => env.unauthenticatedContext().firestore();
const guestDb = (uid = 'guest_user') => env.authenticatedContext(uid, {
  firebase: { sign_in_provider: 'anonymous' },
}).firestore();
const authDb = (uid, claims = {}) => env.authenticatedContext(uid, {
  email: `${uid}@example.com`,
  firebase: { sign_in_provider: 'password' },
  ...claims,
}).firestore();

async function seedDoc(docPath, data) {
  await env.withSecurityRulesDisabled(async ctx => setDoc(doc(ctx.firestore(), docPath), data));
}

async function seedSystemSettings() {
  await seedDoc('system_settings/api_keys', { openai_key: 'test-fixture-openai', gemini_key: 'test-fixture-gemini' }); // secret-scan:allow
  await seedDoc('system_settings/rbac_permissions', { admin: ['users.read'] });
  await seedDoc('system_settings/client_config', { zego_app_id: 12345 });
  await seedDoc('system_settings/config', { maintenance_mode: false });
}

// ============================================================================
// F1: system_settings wildcard isolation & RBAC enforcement
// ============================================================================

test('F1: unauthenticated users cannot read/write api_keys, rbac_permissions, client_config, or list system_settings', async () => {
  await seedSystemSettings();
  const db = unauthDb();

  await assertFails(getDoc(doc(db, 'system_settings/api_keys')));
  await assertFails(setDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
  await assertFails(updateDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
  await assertFails(deleteDoc(doc(db, 'system_settings/api_keys')));

  await assertFails(getDoc(doc(db, 'system_settings/rbac_permissions')));
  await assertFails(updateDoc(doc(db, 'system_settings/rbac_permissions'), { admin: ['*'] }));

  await assertFails(getDoc(doc(db, 'system_settings/client_config')));
  await assertFails(updateDoc(doc(db, 'system_settings/client_config'), { zego_app_id: 999 }));

  await assertFails(getDocs(collection(db, 'system_settings')));

  // Public non-sensitive settings doc remains readable, not writable
  await assertSucceeds(getDoc(doc(db, 'system_settings/config')));
  await assertFails(updateDoc(doc(db, 'system_settings/config'), { maintenance_mode: true }));
});

test('F1: anonymous guest and regular user cannot read/write api_keys or write restricted settings', async () => {
  await seedSystemSettings();
  await seedDoc('users/regular_user', { role: 'user', name: 'Regular' });

  for (const db of [guestDb('anon_1'), authDb('regular_user')]) {
    await assertFails(getDoc(doc(db, 'system_settings/api_keys')));
    await assertFails(setDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
    await assertFails(updateDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
    await assertFails(deleteDoc(doc(db, 'system_settings/api_keys')));

    // Authenticated users can read rbac_permissions, client_config, and public config
    await assertSucceeds(getDoc(doc(db, 'system_settings/rbac_permissions')));
    await assertSucceeds(getDoc(doc(db, 'system_settings/client_config')));
    await assertSucceeds(getDoc(doc(db, 'system_settings/config')));

    // Non-admins cannot write any system_settings docs
    await assertFails(updateDoc(doc(db, 'system_settings/rbac_permissions'), { admin: ['*'] }));
    await assertFails(updateDoc(doc(db, 'system_settings/client_config'), { zego_app_id: 999 }));
    await assertFails(updateDoc(doc(db, 'system_settings/config'), { maintenance_mode: true }));
  }
});

test('F1: non-owner admin cannot read/write api_keys or write rbac_permissions, but can write client_config and config', async () => {
  await seedSystemSettings();
  await seedDoc('users/doc_admin', { role: 'admin', name: 'Doc Admin' });

  const admins = [
    authDb('claim_admin', { admin: true }),
    authDb('doc_admin'),
  ];

  for (const db of admins) {
    await assertFails(getDoc(doc(db, 'system_settings/api_keys')));
    await assertFails(setDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
    await assertFails(updateDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
    await assertFails(deleteDoc(doc(db, 'system_settings/api_keys')));

    await assertSucceeds(getDoc(doc(db, 'system_settings/rbac_permissions')));
    await assertFails(setDoc(doc(db, 'system_settings/rbac_permissions'), { admin: ['*'] }));
    await assertFails(updateDoc(doc(db, 'system_settings/rbac_permissions'), { admin: ['*'] }));
    await assertFails(deleteDoc(doc(db, 'system_settings/rbac_permissions')));

    await assertSucceeds(getDoc(doc(db, 'system_settings/client_config')));
    await assertSucceeds(updateDoc(doc(db, 'system_settings/client_config'), { zego_app_id: 54321 }));
    await assertSucceeds(getDoc(doc(db, 'system_settings/config')));
    await assertSucceeds(updateDoc(doc(db, 'system_settings/config'), { maintenance_mode: true }));
  }
});

test('F1: platform Owner (claim, allowlisted email/UID, or server-seeded role=owner) can read/write api_keys, rbac_permissions, client_config, and config', async () => {
  await seedSystemSettings();
  await seedDoc('users/seeded_owner', { role: 'owner', name: 'Seeded Owner' });

  const owners = [
    authDb('claim_owner', { owner: true }),
    authDb('email_owner', { email: 'mbardouni44@gmail.com' }),
    authDb('LUAqWpsZf8S8Qf020gaWB9wRSD82'),
    authDb('seeded_owner'),
  ];

  for (const db of owners) {
    await assertSucceeds(getDoc(doc(db, 'system_settings/api_keys')));
    await assertSucceeds(updateDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'test-fixture-rotated' })); // secret-scan:allow
    await assertSucceeds(getDoc(doc(db, 'system_settings/rbac_permissions')));
    await assertSucceeds(updateDoc(doc(db, 'system_settings/rbac_permissions'), { admin: ['users.read', 'users.write'] }));
    await assertSucceeds(updateDoc(doc(db, 'system_settings/client_config'), { zego_app_id: 77777 }));
    await assertSucceeds(updateDoc(doc(db, 'system_settings/config'), { maintenance_mode: false }));
  }
});

// ============================================================================
// F2: is_owner hardening & role='owner' privilege escalation protection
// ============================================================================

test('F2: no client (anonymous, user, regular admin, or owner) can set, mutate, or delete is_owner on users/{uid}', async () => {
  const cases = [
    ['anon_1', guestDb('anon_1'), 'users/anon_1'],
    ['regular_user', authDb('regular_user'), 'users/regular_user'],
    ['claim_admin', authDb('claim_admin', { admin: true }), 'users/target_user_admin'],
    ['claim_owner', authDb('claim_owner', { owner: true }), 'users/target_user_owner'],
  ];

  for (const [, db, targetPath] of cases) {
    // Create with is_owner is denied
    await assertFails(setDoc(doc(db, targetPath), { role: 'user', is_owner: true }));
    await assertFails(setDoc(doc(db, targetPath), { role: 'user', is_owner: false }));

    // Adding is_owner on update is denied
    await seedDoc(targetPath, { role: 'user', name: 'Target' });
    await assertFails(updateDoc(doc(db, targetPath), { is_owner: true }));

    // Mutating, deleting, or replacing away an existing is_owner is denied
    await seedDoc(targetPath, { role: 'user', name: 'Legacy', is_owner: true });
    await assertFails(updateDoc(doc(db, targetPath), { is_owner: false }));
    await assertFails(updateDoc(doc(db, targetPath), { is_owner: deleteField() }));
    await assertFails(setDoc(doc(db, targetPath), { role: 'user', name: 'Replaced' }));
  }
});

test('F2: legacy server-seeded is_owner=true doc does NOT grant owner or admin privileges', async () => {
  await seedSystemSettings();
  await seedDoc('users/poisoned', { role: 'user', name: 'Poisoned', is_owner: true });

  const db = authDb('poisoned');
  await assertFails(getDoc(doc(db, 'system_settings/api_keys')));
  await assertFails(setDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
  await assertFails(updateDoc(doc(db, 'system_settings/api_keys'), { openai_key: 'pwned' }));
  await assertFails(updateDoc(doc(db, 'system_settings/rbac_permissions'), { admin: ['*'] }));
  await assertFails(updateDoc(doc(db, 'system_settings/client_config'), { zego_app_id: 1 }));
  await assertFails(updateDoc(doc(db, 'system_settings/config'), { maintenance_mode: true }));

  // Still cannot escalate own role to owner or admin
  await assertFails(updateDoc(doc(db, 'users/poisoned'), { role: 'owner' }));
  await assertFails(updateDoc(doc(db, 'users/poisoned'), { role: 'admin' }));

  // Unrelated self-edit (without touching is_owner) still succeeds
  await assertSucceeds(updateDoc(doc(db, 'users/poisoned'), { name: 'Still Regular' }));
});

test('F2: non-owner admin cannot assign role=owner or alter/delete existing owner user docs', async () => {
  await seedDoc('users/doc_admin', { role: 'admin', name: 'Doc Admin' });
  await seedDoc('users/regular_user', { role: 'user', name: 'Regular' });
  await seedDoc('users/platform_owner', { role: 'owner', name: 'Boss' });

  const admins = [
    ['claim_admin', authDb('claim_admin', { admin: true })],
    ['doc_admin', authDb('doc_admin')],
  ];

  for (const [adminUid, db] of admins) {
    // Cannot create self or another user with role='owner'
    await assertFails(setDoc(doc(db, `users/${adminUid}_new`), { role: 'owner', name: 'Escalated' }));
    await assertFails(setDoc(doc(db, 'users/new_owner'), { role: 'owner', name: 'Escalated' }));

    // Cannot update self or another user to role='owner'
    await assertFails(updateDoc(doc(db, 'users/regular_user'), { role: 'owner' }));
    if (adminUid === 'doc_admin') {
      await assertFails(updateDoc(doc(db, 'users/doc_admin'), { role: 'owner' }));
    }

    // Cannot alter an existing owner's role, fields, or delete the owner doc
    await assertFails(updateDoc(doc(db, 'users/platform_owner'), { role: 'user' }));
    await assertFails(updateDoc(doc(db, 'users/platform_owner'), { role: 'admin' }));
    await assertFails(updateDoc(doc(db, 'users/platform_owner'), { role: deleteField() }));
    await assertFails(updateDoc(doc(db, 'users/platform_owner'), { name: 'Tampered' }));
    await assertFails(deleteDoc(doc(db, 'users/platform_owner')));
  }
});

test('F2: platform Owner can assign role=owner and update existing owner docs; ordinary user & admin workflows still succeed', async () => {
  await seedDoc('users/regular_user', { role: 'user', name: 'Regular' });
  await seedDoc('users/platform_owner', { role: 'owner', name: 'Boss' });

  // Owner (custom claim) can create/promote/edit owner docs (without setting is_owner)
  const ownerDb = authDb('claim_owner', { owner: true });
  await assertSucceeds(setDoc(doc(ownerDb, 'users/co_owner'), { role: 'owner', name: 'Co-Owner' }));
  await assertSucceeds(updateDoc(doc(ownerDb, 'users/regular_user'), { role: 'owner' }));
  await assertSucceeds(updateDoc(doc(ownerDb, 'users/platform_owner'), { name: 'Boss Updated' }));

  // Ordinary user self-create and self-update still succeed
  const userDb = authDb('fresh_patient');
  await assertSucceeds(setDoc(doc(userDb, 'users/fresh_patient'), { role: 'user', name: 'Fresh' }));
  await assertSucceeds(updateDoc(doc(userDb, 'users/fresh_patient'), { name: 'Fresh Updated' }));
  await assertSucceeds(updateDoc(doc(userDb, 'users/fresh_patient'), { role: 'therapist', therapist_status: 'pending' }));

  // Regular admin edits on non-owner users (promoting to admin/therapist, updating subscription_status, deleting) still succeed
  const adminDb = authDb('claim_admin', { admin: true });
  await assertSucceeds(setDoc(doc(adminDb, 'users/staff_created'), { role: 'admin', name: 'Staff' }));
  await assertSucceeds(updateDoc(doc(adminDb, 'users/fresh_patient'), {
    role: 'admin',
    subscription_status: 'active',
  }));
  await assertSucceeds(deleteDoc(doc(adminDb, 'users/staff_created')));
});
