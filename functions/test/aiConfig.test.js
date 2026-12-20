'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  ALLOWED_GEMINI_MODELS,
  DEFAULT_AI_CONFIG,
  AI_CONFIG_CACHE_TTL_MS,
  clearAiConfigCache,
  sanitizeModelCascade,
  resolveAiConfig,
  classifyAiError,
  createTestAiConnectionHandler,
} = require('../lib/aiConfig');

function makeFakeFunctions() {
  class HttpsError extends Error {
    constructor(code, message) {
      super(message);
      this.code = code;
    }
  }
  return {
    runWith: () => ({
      https: {
        onCall: (fn) => fn,
      },
    }),
    https: { HttpsError },
  };
}

function makeFakeDb(docData, { exists = true, onRead } = {}) {
  return {
    doc: (docPath) => ({
      get: async () => {
        if (onRead) onRead(docPath);
        if (!exists) return { exists: false, data: () => undefined };
        return { exists: true, data: () => docData };
      },
    }),
  };
}

test('sanitizeModelCascade enforces strict allowlist, deduplicates, and guarantees non-empty cascade', () => {
  assert.deepEqual(
    sanitizeModelCascade(['gpt-4o', 'claude-3.7', 'gemini-3.8-flash', 'gemini-3.8-flash', 'gemini-2.5-flash']),
    ['gemini-3.8-flash', 'gemini-2.5-flash']
  );

  // All invalid -> falls back safely to defaults
  assert.deepEqual(
    sanitizeModelCascade(['gpt-5', 'evil-model', null, 123]),
    [DEFAULT_AI_CONFIG.primaryModel, DEFAULT_AI_CONFIG.fallbackModel]
  );

  // Custom fallback cascade is also sanitized
  assert.deepEqual(
    sanitizeModelCascade([], ['bad-model', 'gemini-2.5-flash-lite']),
    ['gemini-2.5-flash-lite']
  );
});

test('resolveAiConfig returns frozen defaults when system_settings/ai_config is missing or malformed', async () => {
  clearAiConfigCache();
  const missingDb = makeFakeDb(null, { exists: false });
  const cfgMissing = await resolveAiConfig(missingDb);
  assert.equal(cfgMissing.primaryModel, 'gemini-4-helium');
  assert.equal(cfgMissing.fallbackModel, 'gemini-2.5-flash');
  assert.equal(cfgMissing.classifierModel, 'gemini-2.5-flash-lite');
  assert.deepEqual(cfgMissing.chatModels, ['gemini-4-helium', 'gemini-2.5-flash']);
  assert.equal(cfgMissing.configured, false);

  const malformedDb = makeFakeDb({
    primary_model: 'openai-gpt-4o',
    fallback_model: 'unknown-model',
    classifier_model: '',
    chat_models: ['not-allowed'],
  });
  const cfgMalformed = await resolveAiConfig(malformedDb);
  assert.equal(cfgMalformed.primaryModel, DEFAULT_AI_CONFIG.primaryModel);
  assert.equal(cfgMalformed.fallbackModel, DEFAULT_AI_CONFIG.fallbackModel);
  assert.equal(cfgMalformed.classifierModel, DEFAULT_AI_CONFIG.classifierModel);
  assert.deepEqual(cfgMalformed.chatModels, ['gemini-4-helium', 'gemini-2.5-flash']);
  assert.equal(cfgMalformed.configured, true);
});

test('resolveAiConfig caches for 5 minutes and honors bypassCache', async () => {
  clearAiConfigCache();
  let reads = 0;
  let currentPrimary = 'gemini-4-hydrogen';

  const db = {
    doc: () => ({
      get: async () => {
        reads += 1;
        return {
          exists: true,
          data: () => ({
            primary_model: currentPrimary,
            fallback_model: 'gemini-2.5-flash',
          }),
        };
      },
    }),
  };

  const t0 = 1_000_000;
  const first = await resolveAiConfig(db, { now: t0 });
  assert.equal(first.primaryModel, 'gemini-4-hydrogen');
  assert.equal(reads, 1);

  currentPrimary = 'gemini-3.8-flash';
  const cached = await resolveAiConfig(db, { now: t0 + 60_000 });
  assert.equal(cached.primaryModel, 'gemini-4-hydrogen');
  assert.equal(reads, 1);

  const bypassed = await resolveAiConfig(db, { bypassCache: true, now: t0 + 60_000 });
  assert.equal(bypassed.primaryModel, 'gemini-3.8-flash');
  assert.equal(reads, 2);

  // After TTL expires, reads again
  currentPrimary = 'gemini-2.5-flash';
  const expired = await resolveAiConfig(db, { now: t0 + 60_000 + AI_CONFIG_CACHE_TTL_MS + 1 });
  assert.equal(expired.primaryModel, 'gemini-2.5-flash');
  assert.equal(reads, 3);
});

test('classifyAiError maps key, model, quota, timeout, and unknown errors cleanly', () => {
  assert.equal(classifyAiError({ errorCode: 'missing_api_key' }).errorCode, 'missing_api_key');
  assert.equal(classifyAiError({ status: 403, message: 'API_KEY_INVALID' }).errorCode, 'invalid_key');
  assert.equal(classifyAiError({ status: 404, message: 'models/foo not found' }).errorCode, 'model_unavailable');
  assert.equal(classifyAiError({ status: 429, message: 'RESOURCE_EXHAUSTED quota' }).errorCode, 'quota_exceeded');
  assert.equal(classifyAiError({ message: 'DEADLINE_EXCEEDED timeout' }).errorCode, 'timeout');
  assert.equal(classifyAiError({ message: 'weird failure' }).errorCode, 'unknown');
});

test('testAiConnection enforces authentication and admin authorization', async () => {
  const functions = makeFakeFunctions();
  const handler = createTestAiConnectionHandler({
    db: makeFakeDb(null, { exists: false }),
    functions,
    GoogleGenerativeAI: class {},
    resolveGeminiKey: async () => 'fake-test-key',
    isAdminCaller: async () => false,
  });

  await assert.rejects(
    () => handler({}, {}),
    (err) => err.code === 'unauthenticated'
  );

  await assert.rejects(
    () => handler({}, { auth: { uid: 'regular-user' } }),
    (err) => err.code === 'permission-denied'
  );
});

test('testAiConnection returns missing_api_key without throwing when key absent', async () => {
  const functions = makeFakeFunctions();
  let keyBypassCalled = false;
  const handler = createTestAiConnectionHandler({
    db: makeFakeDb(null, { exists: false }),
    functions,
    GoogleGenerativeAI: class {},
    resolveGeminiKey: async (opts) => {
      keyBypassCalled = Boolean(opts && opts.bypassCache);
      return null;
    },
    isAdminCaller: async () => true,
  });

  const out = await handler({}, { auth: { uid: 'admin-1' } });
  assert.equal(keyBypassCalled, true);
  assert.equal(out.ok, false);
  assert.equal(out.errorCode, 'missing_api_key');
  assert.equal(out.activeModel, null);
  assert.deepEqual(out.perModelResults, []);
});

test('testAiConnection reports primary OK, fallback OK (fallbackUsed=true), and never leaks API key', async () => {
  const functions = makeFakeFunctions();
  const SECRET_KEY = 'TEST-SECRET-GEMINI-KEY-DO-NOT-LEAK'; // secret-scan:allow

  // Case 1: primary OK
  class PrimaryOkGenAI {
    constructor(key) {
      this.key = key;
    }
    getGenerativeModel({ model }) {
      return {
        generateContent: async () => ({
          response: { text: () => 'OK' },
        }),
        model,
      };
    }
  }

  const okHandler = createTestAiConnectionHandler({
    db: makeFakeDb({ primary_model: 'gemini-3.8-flash', fallback_model: 'gemini-2.5-flash' }),
    functions,
    GoogleGenerativeAI: PrimaryOkGenAI,
    resolveGeminiKey: async () => SECRET_KEY,
    isAdminCaller: async () => true,
  });

  const okRes = await okHandler({}, { auth: { uid: 'owner-1' } });
  assert.equal(okRes.ok, true);
  assert.equal(okRes.activeModel, 'gemini-3.8-flash');
  assert.equal(okRes.fallbackUsed, false);
  assert.equal(okRes.errorCode, null);
  assert.equal(okRes.perModelResults.length, 1);
  assert.equal(okRes.perModelResults[0].ok, true);
  assert.equal(JSON.stringify(okRes).includes(SECRET_KEY), false);

  // Case 2: primary fails (429), fallback succeeds
  class FallbackOkGenAI {
    getGenerativeModel({ model }) {
      return {
        generateContent: async () => {
          if (model === 'gemini-3.8-flash') {
            const err = new Error(`429 RESOURCE_EXHAUSTED for ${SECRET_KEY}`);
            err.status = 429;
            throw err;
          }
          return { response: { text: () => 'OK' } };
        },
      };
    }
  }

  const fbHandler = createTestAiConnectionHandler({
    db: makeFakeDb({ primary_model: 'gemini-3.8-flash', fallback_model: 'gemini-2.5-flash' }),
    functions,
    GoogleGenerativeAI: FallbackOkGenAI,
    resolveGeminiKey: async () => SECRET_KEY,
    isAdminCaller: async () => true,
  });

  const fbRes = await fbHandler({}, { auth: { uid: 'owner-1' } });
  assert.equal(fbRes.ok, true);
  assert.equal(fbRes.activeModel, 'gemini-2.5-flash');
  assert.equal(fbRes.fallbackUsed, true);
  assert.equal(fbRes.perModelResults.length, 2);
  assert.equal(fbRes.perModelResults[0].status, 'quota_exceeded');
  assert.equal(fbRes.perModelResults[1].ok, true);
  assert.equal(JSON.stringify(fbRes).includes(SECRET_KEY), false);

  // Case 3: both fail -> structured errorCode + zero secret leak
  class BothFailGenAI {
    getGenerativeModel({ model }) {
      return {
        generateContent: async () => {
          const err = new Error(`404 model ${model} not found using key ${SECRET_KEY}`);
          err.status = 404;
          throw err;
        },
      };
    }
  }

  const failHandler = createTestAiConnectionHandler({
    db: makeFakeDb({ primary_model: 'gemini-3.8-flash', fallback_model: 'gemini-2.5-flash' }),
    functions,
    GoogleGenerativeAI: BothFailGenAI,
    resolveGeminiKey: async () => SECRET_KEY,
    isAdminCaller: async () => true,
  });

  const failRes = await failHandler({}, { auth: { uid: 'owner-1' } });
  assert.equal(failRes.ok, false);
  assert.equal(failRes.activeModel, null);
  assert.equal(failRes.fallbackUsed, false);
  assert.equal(failRes.errorCode, 'model_unavailable');
  assert.equal(failRes.perModelResults.length, 2);
  assert.equal(JSON.stringify(failRes).includes(SECRET_KEY), false);
});

test('ALLOWED_GEMINI_MODELS exposes all 5 vetted Gemini models', () => {
  assert.deepEqual(ALLOWED_GEMINI_MODELS, [
    'gemini-4-helium',
    'gemini-4-hydrogen',
    'gemini-3.8-flash',
    'gemini-2.5-flash',
    'gemini-2.5-flash-lite',
  ]);
});
