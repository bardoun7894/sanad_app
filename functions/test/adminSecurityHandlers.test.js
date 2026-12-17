'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const {
  maskSecretValue,
  evaluateGatewayHealth,
  verifyPaypalOAuth,
  resolveCallerRole,
} = require('../lib/adminSecurityHandlers');

test('maskSecretValue masks secrets while keeping last 4 chars', () => {
  assert.equal(maskSecretValue(''), '');
  assert.equal(maskSecretValue('YOUR_SECRET_HERE'), '');
  assert.equal(maskSecretValue('abc'), '••••');
  assert.equal(maskSecretValue('sk_live_1234567890abcd'), '••••••••abcd');
});

test('evaluateGatewayHealth detects functions.config PayPal sandbox vs Firestore flags without leaking raw secrets', () => {
  const res = evaluateGatewayHealth({
    firestoreKeys: {},
    runtimeConfig: {
      paypal: {
        client_id: 'A_VERY_LONG_PAYPAL_CLIENT_ID_9999',
        secret: 'E_VERY_LONG_PAYPAL_SECRET_8888',
        sandbox: 'true',
      },
      freemius: {
        product_id: '29606',
        bearer_token: 'fs_bearer_token_7777',
        secret_key: 'fs_secret_key_6666',
        sandbox: 'false',
      },
    },
    appConfig: {
      payment_paypal_enabled: false,
      payment_test_mode: false,
      payment_google_pay_enabled: true,
    },
  });

  assert.equal(res.paypal.configured, true);
  assert.equal(res.paypal.status, 'sandbox');
  assert.equal(res.paypal.mode, 'sandbox');
  assert.equal(res.paypal.source, 'functions_config');
  assert.equal(res.paypal.enabledInApp, false);
  assert.equal(res.paypal.clientIdMasked, '••••••••9999');
  assert.equal(res.paypal.secretMasked, '••••••••8888');
  assert.equal(JSON.stringify(res).includes('A_VERY_LONG_PAYPAL'), false);

  assert.equal(res.freemius.configured, true);
  assert.equal(res.freemius.status, 'live');
  assert.equal(res.freemius.mode, 'live');
});

test('evaluateGatewayHealth marks live configured PayPal correctly when enabled', () => {
  const res = evaluateGatewayHealth({
    firestoreKeys: {
      paypal_client_id: 'LIVE_ID_1234',
      paypal_secret: 'LIVE_SEC_5678',
    },
    runtimeConfig: { paypal: { sandbox: 'false' } },
    appConfig: { payment_paypal_enabled: true },
    oauthCheck: { ok: true },
  });

  assert.equal(res.paypal.status, 'live');
  assert.equal(res.paypal.source, 'firestore');
  assert.equal(res.paypal.oauthOk, true);
  assert.match(res.paypal.labelAr, /مهيأ ويعمل/);
});

test('evaluateGatewayHealth surfaces OAuth failure as misconfigured', () => {
  const res = evaluateGatewayHealth({
    firestoreKeys: {
      paypal_client_id: 'BAD_ID_1234',
      paypal_secret: 'BAD_SEC_5678',
    },
    runtimeConfig: {},
    appConfig: { payment_paypal_enabled: true },
    oauthCheck: { ok: false, error: 'http_401' },
  });

  assert.equal(res.paypal.status, 'misconfigured');
  assert.equal(res.paypal.oauthOk, false);
  assert.equal(res.paypal.oauthError, 'http_401');
});

test('verifyPaypalOAuth returns ok when token endpoint returns access_token', async () => {
  const res = await verifyPaypalOAuth({
    clientId: 'cid',
    secret: 'sec',
    isSandbox: true,
    fetchImpl: async (url) => {
      assert.match(url, /sandbox\.paypal\.com\/v1\/oauth2\/token/);
      return { ok: true, json: async () => ({ access_token: 'tok_123' }) };
    },
  });
  assert.deepEqual(res, { ok: true });
});

test('resolveCallerRole distinguishes owner admin from regular admin and rejects client-writable is_owner', async () => {
  const userDocs = {
    regular_admin: { role: 'admin' },
    role_owner: { role: 'owner' },
    forged_is_owner: { role: 'user', is_owner: true },
    admin_with_forged_is_owner: { role: 'admin', is_owner: true },
  };
  const fakeDb = {
    collection: () => ({
      doc: (uid) => ({
        get: async () => ({
          exists: Boolean(userDocs[uid]),
          data: () => userDocs[uid] || { role: 'user' },
        }),
      }),
    }),
  };

  const owner = await resolveCallerRole(fakeDb, {
    auth: { uid: 'owner1', token: { email: 'sanadpsy@gmail.com', admin: true } },
  });
  assert.equal(owner.isOwner, true);
  assert.equal(owner.isAdmin, true);

  const roleOwner = await resolveCallerRole(fakeDb, {
    auth: { uid: 'role_owner', token: { email: 'coowner@sanad.com' } },
  });
  assert.equal(roleOwner.isOwner, true);
  assert.equal(roleOwner.isAdmin, true);

  const regularAdmin = await resolveCallerRole(fakeDb, {
    auth: { uid: 'regular_admin', token: { email: 'staff@sanad.com', admin: true } },
  });
  assert.equal(regularAdmin.isOwner, false);
  assert.equal(regularAdmin.isAdmin, true);

  const forgedUser = await resolveCallerRole(fakeDb, {
    auth: { uid: 'forged_is_owner', token: { email: 'attacker@example.com' } },
  });
  assert.equal(forgedUser.isOwner, false);
  assert.equal(forgedUser.isAdmin, false);

  const forgedAdmin = await resolveCallerRole(fakeDb, {
    auth: { uid: 'admin_with_forged_is_owner', token: { email: 'staff2@sanad.com', admin: true } },
  });
  assert.equal(forgedAdmin.isOwner, false);
  assert.equal(forgedAdmin.isAdmin, true);
});
