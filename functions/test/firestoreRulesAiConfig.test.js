'use strict';
const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
} = require('firebase/firestore');

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-sanad-ai-config-rules',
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

const sampleAiConfig = {
  primary_model: 'gemini-2.5-flash',
  fallback_model: 'gemini-2.5-flash-lite',
  preview_models_enabled: false,
};

async function seedSystemSettings() {
  await seedDoc('system_settings/ai_config', sampleAiConfig);
  await seedDoc('system_settings/config', { maintenance_mode: false });
}

test('unauthenticated user is denied read, create/set, update, delete on system_settings/ai_config and denied listing system_settings', async () => {
  const db = unauthDb();

  // Create when absent is denied
  await assertFails(setDoc(doc(db, 'system_settings/ai_config'), sampleAiConfig));

  // Read, overwrite/set, update, delete when present are denied
  await seedSystemSettings();
  await assertFails(getDoc(doc(db, 'system_settings/ai_config')));
  await assertFails(setDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
  await assertFails(updateDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
  await assertFails(deleteDoc(doc(db, 'system_settings/ai_config')));

  // Listing system_settings collection is denied
  await assertFails(getDocs(collection(db, 'system_settings')));
});

test('anonymous guest and regular user (role=user) are denied read, create/set, update, delete on system_settings/ai_config', async () => {
  await seedDoc('users/regular_user', { role: 'user', name: 'Regular User' });

  const callers = [
    guestDb('anon_guest'),
    authDb('regular_user'),
  ];

  // Create when absent is denied
  for (const db of callers) {
    await assertFails(setDoc(doc(db, 'system_settings/ai_config'), sampleAiConfig));
  }

  // Read, overwrite/set, update, delete when present are denied
  await seedSystemSettings();
  for (const db of callers) {
    await assertFails(getDoc(doc(db, 'system_settings/ai_config')));
    await assertFails(setDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
    await assertFails(updateDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
    await assertFails(deleteDoc(doc(db, 'system_settings/ai_config')));
  }
});

test('non-owner admin (admin=true claim and role=admin user doc) can read system_settings/ai_config, but is denied create/set, update, delete', async () => {
  await seedDoc('users/doc_admin', { role: 'admin', name: 'Doc Admin' });

  const admins = [
    authDb('claim_admin', { admin: true }),
    authDb('doc_admin'),
  ];

  // Create when absent is denied
  for (const db of admins) {
    await assertFails(setDoc(doc(db, 'system_settings/ai_config'), sampleAiConfig));
  }

  // Read is allowed; overwrite/set, update, delete are denied
  await seedSystemSettings();
  for (const db of admins) {
    await assertSucceeds(getDoc(doc(db, 'system_settings/ai_config')));
    await assertFails(setDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
    await assertFails(updateDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
    await assertFails(deleteDoc(doc(db, 'system_settings/ai_config')));
  }
});

test('owner admin (owner=true claim, allowlisted email, and role=owner user doc) can read, create/set, update, delete system_settings/ai_config', async () => {
  await seedDoc('users/doc_owner', { role: 'owner', name: 'Doc Owner' });

  const owners = [
    authDb('claim_owner', { owner: true }),
    authDb('email_owner', { email: 'mbardouni44@gmail.com' }),
    authDb('doc_owner'),
  ];

  for (const db of owners) {
    // Create via setDoc when absent
    await assertSucceeds(setDoc(doc(db, 'system_settings/ai_config'), sampleAiConfig));
    // Read
    await assertSucceeds(getDoc(doc(db, 'system_settings/ai_config')));
    // Update
    await assertSucceeds(updateDoc(doc(db, 'system_settings/ai_config'), { primary_model: 'gemini-2.5-pro' }));
    // Overwrite via setDoc
    await assertSucceeds(setDoc(doc(db, 'system_settings/ai_config'), { ...sampleAiConfig, preview_models_enabled: true }));
    // Delete
    await assertSucceeds(deleteDoc(doc(db, 'system_settings/ai_config')));
  }
});

test('public system_settings/config read remains unaffected for unauthenticated, guest, regular user, admin, and owner', async () => {
  await seedSystemSettings();
  await seedDoc('users/regular_user', { role: 'user', name: 'Regular User' });
  await seedDoc('users/doc_admin', { role: 'admin', name: 'Doc Admin' });
  await seedDoc('users/doc_owner', { role: 'owner', name: 'Doc Owner' });

  const readers = [
    unauthDb(),
    guestDb('anon_guest'),
    authDb('regular_user'),
    authDb('claim_admin', { admin: true }),
    authDb('doc_admin'),
    authDb('claim_owner', { owner: true }),
    authDb('email_owner', { email: 'mbardouni44@gmail.com' }),
    authDb('doc_owner'),
  ];

  for (const db of readers) {
    await assertSucceeds(getDoc(doc(db, 'system_settings/config')));
  }
});
