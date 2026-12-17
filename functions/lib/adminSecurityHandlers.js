'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');

const SUPER_ADMIN_EMAILS = new Set([
  'mbardouni44@gmail.com',
  'sanadpsy@gmail.com',
]);

const SUPER_ADMIN_UIDS = new Set([
  'LUAqWpsZf8S8Qf020gaWB9wRSD82',
  '45VN8ZuxncaU65FIjx4PN6YSGP02',
]);

const SECRET_KEY_FIELDS = [
  'gemini_api_key',
  'openai_api_key',
  'paypal_client_id',
  'paypal_secret',
  'freemius_secret_key',
  'freemius_bearer_token',
  'freemius_product_id',
];

const PAYPAL_API = {
  SANDBOX: 'https://api-m.sandbox.paypal.com',
  PROD: 'https://api-m.paypal.com',
};

function cleanSecret(v) {
  return typeof v === 'string' && v.trim() && !v.trim().startsWith('YOUR_')
    ? v.trim()
    : '';
}

/**
 * Masks a secret string so only the last 4 characters remain visible.
 */
function maskSecretValue(value) {
  const clean = cleanSecret(value);
  if (!clean) return '';
  if (clean.length <= 4) return '••••';
  return `••••••••${clean.slice(-4)}`;
}

async function resolveCallerRole(db, context) {
  if (!context || !context.auth || !context.auth.uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required');
  }
  const uid = context.auth.uid;
  const token = context.auth.token || {};
  const email = String(token.email || '').toLowerCase();
  const displayName = String(token.name || token.email || uid).trim();

  let isOwner =
    token.owner === true ||
    SUPER_ADMIN_EMAILS.has(email) ||
    SUPER_ADMIN_UIDS.has(uid);

  let isAdmin = isOwner || token.admin === true;

  if (!isOwner || !isAdmin) {
    try {
      const userDoc = await db.collection('users').doc(uid).get();
      if (userDoc.exists) {
        const d = userDoc.data() || {};
        if (d.role === 'owner' || d.is_owner === true) {
          isOwner = true;
          isAdmin = true;
        } else if (d.role === 'admin') {
          isAdmin = true;
        }
      }
    } catch (_) {
      // Fall back to claims/allowlist only.
    }
  }

  return { uid, email, displayName, isAdmin, isOwner };
}

async function requireAdminCaller(db, context) {
  const caller = await resolveCallerRole(db, context);
  if (!caller.isAdmin) {
    throw new functions.https.HttpsError('permission-denied', 'Admin access required');
  }
  return caller;
}

async function requireOwnerCaller(db, context) {
  const caller = await resolveCallerRole(db, context);
  if (!caller.isOwner) {
    throw new functions.https.HttpsError(
      'permission-denied',
      'Owner access required for sensitive credentials'
    );
  }
  return caller;
}

/**
 * Pure evaluator combining Firestore api_keys, runtime functions.config(),
 * and system_settings/config into a non-secret gateway health summary.
 */
function evaluateGatewayHealth({
  firestoreKeys = {},
  runtimeConfig = {},
  appConfig = {},
  oauthCheck = null,
}) {
  const paypalCfg = (runtimeConfig && runtimeConfig.paypal) || {};
  const freemiusCfg = (runtimeConfig && runtimeConfig.freemius) || {};

  const fsPaypalClient = cleanSecret(firestoreKeys.paypal_client_id);
  const fsPaypalSecret = cleanSecret(firestoreKeys.paypal_secret);
  const cfgPaypalClient = cleanSecret(paypalCfg.client_id);
  const cfgPaypalSecret = cleanSecret(paypalCfg.secret);

  const paypalClientId = fsPaypalClient || cfgPaypalClient;
  const paypalSecret = fsPaypalSecret || cfgPaypalSecret;
  const paypalConfigured = Boolean(paypalClientId && paypalSecret);
  const paypalSource =
    fsPaypalClient && fsPaypalSecret
      ? 'firestore'
      : cfgPaypalClient && cfgPaypalSecret
        ? 'functions_config'
        : paypalClientId || paypalSecret
          ? 'partial'
          : 'none';
  const paypalIsSandbox =
    paypalCfg.sandbox === true || String(paypalCfg.sandbox).toLowerCase() === 'true';
  const paypalEnabledInApp = appConfig.payment_paypal_enabled === true;
  const paymentTestMode = appConfig.payment_test_mode === true;
  const googlePayEnabled = appConfig.payment_google_pay_enabled === true;

  let paypalStatus = 'not_configured';
  let paypalLabelAr = 'غير مهيأ';
  let paypalLabelEn = 'Not Configured';

  if (paypalConfigured) {
    if (oauthCheck && oauthCheck.ok === false) {
      paypalStatus = 'misconfigured';
      paypalLabelAr = 'خطأ في بيانات الربط';
      paypalLabelEn = 'Credential Error';
    } else if (paypalIsSandbox) {
      paypalStatus = 'sandbox';
      paypalLabelAr = paypalEnabledInApp
        ? 'وضع تجريبي (Sandbox) — مفعّل في التطبيق'
        : 'مهيأ بوضع تجريبي (Sandbox) — معطّل للمستخدمين';
      paypalLabelEn = paypalEnabledInApp
        ? 'Sandbox Mode (Enabled in App)'
        : 'Configured in Sandbox (Disabled in App)';
    } else {
      paypalStatus = 'live';
      paypalLabelAr = paypalEnabledInApp
        ? 'مهيأ ويعمل (وضع الإنتاج)'
        : 'مهيأ للإنتاج — بانتظار التفعيل';
      paypalLabelEn = paypalEnabledInApp
        ? 'Configured & Live'
        : 'Live Credentials Ready (Disabled in App)';
    }
  } else if (paypalSource === 'partial') {
    paypalStatus = 'misconfigured';
    paypalLabelAr = 'تهيئة ناقصة (ينقص المعرّف أو السر)';
    paypalLabelEn = 'Incomplete Credentials';
  }

  const fsFreemiusSecret = cleanSecret(firestoreKeys.freemius_secret_key);
  const fsFreemiusBearer = cleanSecret(firestoreKeys.freemius_bearer_token);
  const fsFreemiusProduct = cleanSecret(firestoreKeys.freemius_product_id);
  const cfgFreemiusSecret = cleanSecret(freemiusCfg.secret_key);
  const cfgFreemiusBearer = cleanSecret(freemiusCfg.bearer_token);
  const cfgFreemiusProduct = cleanSecret(freemiusCfg.product_id);

  const freemiusConfigured = Boolean(
    (fsFreemiusSecret || cfgFreemiusSecret) &&
      (fsFreemiusBearer || cfgFreemiusBearer) &&
      (fsFreemiusProduct || cfgFreemiusProduct)
  );
  const freemiusSource =
    fsFreemiusSecret && fsFreemiusBearer && fsFreemiusProduct
      ? 'firestore'
      : cfgFreemiusSecret && cfgFreemiusBearer && cfgFreemiusProduct
        ? 'functions_config'
        : 'none';
  const freemiusIsSandbox =
    freemiusCfg.sandbox === true || String(freemiusCfg.sandbox).toLowerCase() === 'true';

  return {
    checkedAt: new Date().toISOString(),
    paypal: {
      configured: paypalConfigured,
      status: paypalStatus,
      mode: paypalIsSandbox ? 'sandbox' : 'live',
      source: paypalSource,
      enabledInApp: paypalEnabledInApp,
      clientIdMasked: maskSecretValue(paypalClientId),
      secretMasked: maskSecretValue(paypalSecret),
      oauthChecked: Boolean(oauthCheck),
      oauthOk: oauthCheck ? Boolean(oauthCheck.ok) : null,
      oauthError: oauthCheck && !oauthCheck.ok ? oauthCheck.error || 'oauth_failed' : null,
      labelAr: paypalLabelAr,
      labelEn: paypalLabelEn,
    },
    freemius: {
      configured: freemiusConfigured,
      status: !freemiusConfigured ? 'not_configured' : freemiusIsSandbox ? 'sandbox' : 'live',
      mode: freemiusIsSandbox ? 'sandbox' : 'live',
      source: freemiusSource,
      productIdSet: Boolean(fsFreemiusProduct || cfgFreemiusProduct),
      labelAr: !freemiusConfigured
        ? 'غير مهيأ'
        : freemiusIsSandbox
          ? 'وضع تجريبي (Sandbox)'
          : 'مهيأ ويعمل (وضع الإنتاج)',
      labelEn: !freemiusConfigured
        ? 'Not Configured'
        : freemiusIsSandbox
          ? 'Sandbox Mode'
          : 'Configured & Live',
    },
    appFlags: {
      paymentTestMode,
      paypalEnabled: paypalEnabledInApp,
      googlePayEnabled,
    },
  };
}

async function verifyPaypalOAuth({ clientId, secret, isSandbox, fetchImpl = fetch }) {
  if (!clientId || !secret) {
    return { ok: false, error: 'missing_credentials' };
  }
  const baseUrl = isSandbox ? PAYPAL_API.SANDBOX : PAYPAL_API.PROD;
  const credentials = Buffer.from(`${clientId}:${secret}`).toString('base64');
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 6000);
  try {
    const res = await fetchImpl(`${baseUrl}/v1/oauth2/token`, {
      method: 'POST',
      headers: {
        Authorization: `Basic ${credentials}`,
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: 'grant_type=client_credentials',
      signal: controller.signal,
    });
    if (!res.ok) {
      return { ok: false, error: `http_${res.status}` };
    }
    const body = await res.json();
    return { ok: Boolean(body && body.access_token) };
  } catch (err) {
    return { ok: false, error: err && err.name === 'AbortError' ? 'timeout' : 'network_error' };
  } finally {
    clearTimeout(timeout);
  }
}

async function writeAdminAuditLog(db, { type, actor, targetId = '', descriptionAr, descriptionEn, metadata = {} }) {
  await db.collection('admin_audit_logs').add({
    type,
    log_scope: 'admin',
    actor_uid: actor.uid,
    actor_name: actor.displayName,
    actor_role: actor.isOwner ? 'owner' : 'admin',
    user_id: actor.uid,
    user_name: actor.displayName,
    target_id: targetId,
    description: descriptionAr,
    description_ar: descriptionAr,
    description_en: descriptionEn,
    metadata,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
  });
}

/**
 * Callable: returns non-secret payment gateway configuration & live OAuth health.
 */
const getPaymentGatewayHealth = functions.https.onCall(async (data, context) => {
  const db = admin.firestore();
  await requireAdminCaller(db, context);

  const [keysSnap, configSnap] = await Promise.all([
    db.collection('system_settings').doc('api_keys').get(),
    db.collection('system_settings').doc('config').get(),
  ]);

  const firestoreKeys = keysSnap.exists ? keysSnap.data() || {} : {};
  const appConfig = configSnap.exists ? configSnap.data() || {} : {};
  const runtimeConfig = functions.config() || {};

  let oauthCheck = null;
  if (data && data.verifyLive === true) {
    const paypalCfg = runtimeConfig.paypal || {};
    const clientId = cleanSecret(firestoreKeys.paypal_client_id) || cleanSecret(paypalCfg.client_id);
    const secret = cleanSecret(firestoreKeys.paypal_secret) || cleanSecret(paypalCfg.secret);
    const isSandbox = paypalCfg.sandbox === true || String(paypalCfg.sandbox).toLowerCase() === 'true';
    if (clientId && secret) {
      oauthCheck = await verifyPaypalOAuth({ clientId, secret, isSandbox });
    }
  }

  return evaluateGatewayHealth({
    firestoreKeys,
    runtimeConfig,
    appConfig,
    oauthCheck,
  });
});

/**
 * Callable: returns masked preview + configured flag for each secret key.
 * Accessible to any admin without exposing raw credentials.
 */
const getApiKeysMasked = functions.https.onCall(async (data, context) => {
  const db = admin.firestore();
  const caller = await requireAdminCaller(db, context);

  const keysSnap = await db.collection('system_settings').doc('api_keys').get();
  const fsKeys = keysSnap.exists ? keysSnap.data() || {} : {};
  const runtimeConfig = functions.config() || {};

  const runtimeFallback = {
    gemini_api_key: runtimeConfig.gemini && runtimeConfig.gemini.key,
    paypal_client_id: runtimeConfig.paypal && runtimeConfig.paypal.client_id,
    paypal_secret: runtimeConfig.paypal && runtimeConfig.paypal.secret,
    freemius_secret_key: runtimeConfig.freemius && runtimeConfig.freemius.secret_key,
    freemius_bearer_token: runtimeConfig.freemius && runtimeConfig.freemius.bearer_token,
    freemius_product_id: runtimeConfig.freemius && runtimeConfig.freemius.product_id,
  };

  const keys = {};
  for (const field of SECRET_KEY_FIELDS) {
    const fsVal = cleanSecret(fsKeys[field]);
    const rtVal = cleanSecret(runtimeFallback[field]);
    const effective = fsVal || rtVal;
    keys[field] = {
      configured: Boolean(effective),
      masked: maskSecretValue(effective),
      source: fsVal ? 'firestore' : rtVal ? 'functions_config' : 'none',
    };
  }

  return {
    isOwner: caller.isOwner,
    keys,
    updatedAt: fsKeys.updated_at && typeof fsKeys.updated_at.toDate === 'function'
      ? fsKeys.updated_at.toDate().toISOString()
      : null,
  };
});

/**
 * Callable (Owner-only): reveals a single requested secret key and records
 * an immutable audit trail entry.
 */
const revealApiKey = functions.https.onCall(async (data, context) => {
  const db = admin.firestore();
  const caller = await requireOwnerCaller(db, context);

  const keyName = data && typeof data.keyName === 'string' ? data.keyName.trim() : '';
  if (!SECRET_KEY_FIELDS.includes(keyName)) {
    throw new functions.https.HttpsError('invalid-argument', 'Invalid secret key name');
  }

  const keysSnap = await db.collection('system_settings').doc('api_keys').get();
  const fsKeys = keysSnap.exists ? keysSnap.data() || {} : {};
  const runtimeConfig = functions.config() || {};

  const runtimeMap = {
    gemini_api_key: runtimeConfig.gemini && runtimeConfig.gemini.key,
    paypal_client_id: runtimeConfig.paypal && runtimeConfig.paypal.client_id,
    paypal_secret: runtimeConfig.paypal && runtimeConfig.paypal.secret,
    freemius_secret_key: runtimeConfig.freemius && runtimeConfig.freemius.secret_key,
    freemius_bearer_token: runtimeConfig.freemius && runtimeConfig.freemius.bearer_token,
    freemius_product_id: runtimeConfig.freemius && runtimeConfig.freemius.product_id,
  };

  const value = cleanSecret(fsKeys[keyName]) || cleanSecret(runtimeMap[keyName]) || '';

  await writeAdminAuditLog(db, {
    type: 'secretRevealed',
    actor: caller,
    targetId: keyName,
    descriptionAr: `قام المالك بإظهار المفتاح السري (${keyName})`,
    descriptionEn: `Owner revealed secret key (${keyName})`,
    metadata: { key_name: keyName },
  });

  return { keyName, value };
});

/**
 * Callable (Owner-only): updates allowed secret keys in `system_settings/api_keys`
 * and records an immutable audit trail entry (field names only, never values).
 */
const updateApiKeys = functions.https.onCall(async (data, context) => {
  const db = admin.firestore();
  const caller = await requireOwnerCaller(db, context);

  const updates = data && typeof data.keys === 'object' && data.keys !== null ? data.keys : {};
  const toWrite = {};
  const updatedFields = [];

  for (const field of SECRET_KEY_FIELDS) {
    if (!Object.prototype.hasOwnProperty.call(updates, field)) continue;
    const raw = typeof updates[field] === 'string' ? updates[field].trim() : '';
    // Ignore untouched masked placeholders
    if (raw.startsWith('••••')) continue;
    toWrite[field] = raw;
    updatedFields.push(field);
  }

  if (updatedFields.length === 0) {
    return { updated: false, updatedFields: [] };
  }

  toWrite.updated_at = admin.firestore.FieldValue.serverTimestamp();
  toWrite.updated_by = caller.uid;

  await db.collection('system_settings').doc('api_keys').set(toWrite, { merge: true });

  await writeAdminAuditLog(db, {
    type: 'apiKeysUpdated',
    actor: caller,
    targetId: 'system_settings/api_keys',
    descriptionAr: `قام المالك بتحديث مفاتيح الربط (${updatedFields.join('، ')})`,
    descriptionEn: `Owner updated API keys (${updatedFields.join(', ')})`,
    metadata: { fields: updatedFields },
  });

  return { updated: true, updatedFields };
});

module.exports = {
  SECRET_KEY_FIELDS,
  SUPER_ADMIN_EMAILS,
  SUPER_ADMIN_UIDS,
  maskSecretValue,
  evaluateGatewayHealth,
  verifyPaypalOAuth,
  resolveCallerRole,
  requireAdminCaller,
  requireOwnerCaller,
  getPaymentGatewayHealth,
  getApiKeysMasked,
  revealApiKey,
  updateApiKeys,
};
