'use strict';

/**
 * Spec 022 — Centralized Gemini Model Config Resolver, Error Classifier &
 * Live Admin Connection Probe (`testAiConnection`).
 *
 * Single source of truth for all Sanad Cloud Functions:
 * - Reads `system_settings/ai_config` with a 5-minute in-memory TTL cache.
 * - Strictly enforces `ALLOWED_GEMINI_MODELS` allowlist (rejects unknown strings).
 * - Maps Gemini SDK/HTTP errors into structured `errorCode` + Arabic guidance.
 * - Provides admin-only `testAiConnection` callable bypassing all caches.
 */

const ALLOWED_GEMINI_MODELS = Object.freeze([
  'gemini-4-helium',
  'gemini-4-hydrogen',
  'gemini-3.8-flash',
  'gemini-2.5-flash',
  'gemini-2.5-flash-lite',
]);

const ALLOWED_MODEL_SET = new Set(ALLOWED_GEMINI_MODELS);

const DEFAULT_AI_CONFIG = Object.freeze({
  provider: 'gemini',
  primaryModel: 'gemini-4-helium',
  fallbackModel: 'gemini-2.5-flash',
  classifierModel: 'gemini-2.5-flash-lite',
  chatModels: Object.freeze(['gemini-4-helium', 'gemini-2.5-flash']),
  adminModels: Object.freeze(['gemini-4-helium', 'gemini-2.5-flash']),
  reportModels: Object.freeze(['gemini-4-helium', 'gemini-2.5-flash']),
  classifierModels: Object.freeze(['gemini-2.5-flash-lite', 'gemini-2.5-flash']),
  configured: false,
});

const AI_CONFIG_CACHE_TTL_MS = 5 * 60_000;
const DEFAULT_PROBE_TIMEOUT_MS = 15_000;

let _cacheByDb = new WeakMap();
let _fallbackCache = null;

function clearAiConfigCache() {
  _cacheByDb = new WeakMap();
  _fallbackCache = null;
}

function isAllowedGeminiModel(model) {
  return typeof model === 'string' && ALLOWED_MODEL_SET.has(model.trim());
}

/**
 * Filters a raw list of model IDs strictly against `ALLOWED_GEMINI_MODELS`,
 * deduplicating while preserving order, and guarantees a non-empty cascade.
 */
function sanitizeModelCascade(
  rawList,
  fallbackList = [DEFAULT_AI_CONFIG.primaryModel, DEFAULT_AI_CONFIG.fallbackModel]
) {
  const seen = new Set();
  const out = [];

  if (Array.isArray(rawList)) {
    for (const item of rawList) {
      if (typeof item !== 'string') continue;
      const trimmed = item.trim();
      if (ALLOWED_MODEL_SET.has(trimmed) && !seen.has(trimmed)) {
        seen.add(trimmed);
        out.push(trimmed);
      }
    }
  }

  if (out.length > 0) return Object.freeze(out);

  if (Array.isArray(fallbackList)) {
    for (const item of fallbackList) {
      if (typeof item !== 'string') continue;
      const trimmed = item.trim();
      if (ALLOWED_MODEL_SET.has(trimmed) && !seen.has(trimmed)) {
        seen.add(trimmed);
        out.push(trimmed);
      }
    }
  }

  if (out.length > 0) return Object.freeze(out);

  return Object.freeze([
    DEFAULT_AI_CONFIG.primaryModel,
    DEFAULT_AI_CONFIG.fallbackModel,
  ]);
}

function normalizeAiConfigDoc(raw, configured) {
  const doc = raw && typeof raw === 'object' ? raw : {};

  const rawPrimary = doc.primary_model ?? doc.primaryModel;
  const rawFallback = doc.fallback_model ?? doc.fallbackModel;
  const rawClassifier = doc.classifier_model ?? doc.classifierModel;

  const primaryModel = isAllowedGeminiModel(rawPrimary)
    ? rawPrimary.trim()
    : DEFAULT_AI_CONFIG.primaryModel;
  const fallbackModel = isAllowedGeminiModel(rawFallback)
    ? rawFallback.trim()
    : DEFAULT_AI_CONFIG.fallbackModel;
  const classifierModel = isAllowedGeminiModel(rawClassifier)
    ? rawClassifier.trim()
    : DEFAULT_AI_CONFIG.classifierModel;

  const baseCascade = sanitizeModelCascade([primaryModel, fallbackModel]);
  const baseClassifierCascade = sanitizeModelCascade(
    [classifierModel, fallbackModel],
    [DEFAULT_AI_CONFIG.classifierModel, DEFAULT_AI_CONFIG.fallbackModel]
  );

  const chatModels = sanitizeModelCascade(
    doc.chat_models ?? doc.chatModels,
    baseCascade
  );
  const adminModels = sanitizeModelCascade(
    doc.admin_models ?? doc.adminModels,
    baseCascade
  );
  const reportModels = sanitizeModelCascade(
    doc.report_models ?? doc.reportModels,
    baseCascade
  );
  const classifierModels = sanitizeModelCascade(
    doc.classifier_models ?? doc.classifierModels,
    baseClassifierCascade
  );

  return Object.freeze({
    provider: 'gemini',
    primaryModel,
    fallbackModel,
    classifierModel,
    chatModels,
    adminModels,
    reportModels,
    classifierModels,
    configured: Boolean(configured),
  });
}

async function readAiConfigSnapshot(db) {
  if (!db || typeof db !== 'object') return null;
  if (typeof db.doc === 'function') {
    return db.doc('system_settings/ai_config').get();
  }
  if (typeof db.collection === 'function') {
    return db.collection('system_settings').doc('ai_config').get();
  }
  return null;
}

/**
 * Resolves `system_settings/ai_config` with a 5-minute TTL cache.
 * Falls back cleanly to `DEFAULT_AI_CONFIG` when the doc is missing, malformed,
 * or unreadable.
 */
async function resolveAiConfig(db, { bypassCache = false, now = Date.now() } = {}) {
  const hasObjDb = Boolean(db && typeof db === 'object');
  if (!bypassCache) {
    const cached = hasObjDb ? _cacheByDb.get(db) : _fallbackCache;
    if (cached && now - cached.fetchedAt < AI_CONFIG_CACHE_TTL_MS) {
      return cached.value;
    }
  }

  let value = DEFAULT_AI_CONFIG;
  try {
    const snap = await readAiConfigSnapshot(db);
    if (snap && snap.exists) {
      const data = typeof snap.data === 'function' ? snap.data() : null;
      value = normalizeAiConfigDoc(data, true);
    }
  } catch (err) {
    console.warn('[aiConfig] Failed reading system_settings/ai_config:', err && err.message);
    value = DEFAULT_AI_CONFIG;
  }

  const entry = { value, fetchedAt: now };
  if (hasObjDb) {
    _cacheByDb.set(db, entry);
  } else {
    _fallbackCache = entry;
  }
  return value;
}

/**
 * Maps Gemini SDK / HTTP errors to a structured error code and clear Arabic
 * diagnostic message without leaking API keys or stack traces.
 */
function classifyAiError(err) {
  if (!err) {
    return {
      errorCode: 'unknown',
      arabicMessage: 'تعذر الاتصال بخدمة الذكاء الاصطناعي حالياً. يرجى المحاولة مجدداً بعد قليل.',
    };
  }

  const explicitCode = String(err.errorCode || '').trim().toLowerCase();
  const statusNum = Number(err.status ?? err.statusCode);
  const codeStr = String(err.code || '').toLowerCase();
  const msg = String(err.message || err || '').toLowerCase();

  if (
    explicitCode === 'missing_api_key' ||
    msg.includes('missing_api_key') ||
    msg.includes('api key is not configured') ||
    msg.includes('api key not configured')
  ) {
    return {
      errorCode: 'missing_api_key',
      arabicMessage: 'مفتاح Gemini API غير مضاف بعد. أضفه من قسم مفاتيح الربط في الإعدادات.',
    };
  }

  if (
    explicitCode === 'invalid_key' ||
    statusNum === 401 ||
    statusNum === 403 ||
    codeStr === 'unauthenticated' ||
    codeStr === 'permission-denied' ||
    msg.includes('api_key_invalid') ||
    msg.includes('api key not valid') ||
    msg.includes('invalid api key') ||
    msg.includes('401') ||
    msg.includes('403')
  ) {
    return {
      errorCode: 'invalid_key',
      arabicMessage: 'مفتاح Gemini API غير صالح أو لا يملك الصلاحيات المطلوبة. تحقق من المفتاح ثم أعد الاختبار.',
    };
  }

  if (
    explicitCode === 'quota_exceeded' ||
    statusNum === 429 ||
    statusNum === 402 ||
    codeStr === 'resource-exhausted' ||
    msg.includes('resource_exhausted') ||
    msg.includes('quota') ||
    msg.includes('rate limit') ||
    msg.includes('prepayment credit') ||
    msg.includes('429') ||
    msg.includes('402')
  ) {
    return {
      errorCode: 'quota_exceeded',
      arabicMessage: 'تم تجاوز الحصة أو رصيد الاستخدام لـ Gemini API. تحقق من الفوترة أو حاول مجدداً بعد قليل.',
    };
  }

  if (
    explicitCode === 'model_unavailable' ||
    statusNum === 404 ||
    msg.includes('not found') ||
    msg.includes('model_unavailable') ||
    msg.includes('not supported for generatecontent') ||
    msg.includes('404')
  ) {
    return {
      errorCode: 'model_unavailable',
      arabicMessage: 'النموذج المحدد غير متاح حالياً لدى Google AI. جرّب اختيار نموذج آخر من القائمة.',
    };
  }

  if (
    explicitCode === 'timeout' ||
    statusNum === 504 ||
    codeStr === 'deadline-exceeded' ||
    msg.includes('deadline_exceeded') ||
    msg.includes('timeout') ||
    msg.includes('timed out') ||
    msg.includes('etimedout') ||
    msg.includes('aborted')
  ) {
    return {
      errorCode: 'timeout',
      arabicMessage: 'انتهت مهلة الاتصال بخدمة Gemini (15 ثانية). تحقق من الشبكة ثم أعد المحاولة.',
    };
  }

  return {
    errorCode: 'unknown',
    arabicMessage: 'تعذر الاتصال بخدمة الذكاء الاصطناعي حالياً. يرجى المحاولة مجدداً بعد قليل.',
  };
}

function withTimeout(promise, timeoutMs) {
  let timer = null;
  const timeoutPromise = new Promise((_, reject) => {
    timer = setTimeout(() => {
      const err = new Error(`AI connection probe timed out after ${timeoutMs}ms`);
      err.errorCode = 'timeout';
      reject(err);
    }, timeoutMs);
  });

  return Promise.race([promise, timeoutPromise]).finally(() => {
    if (timer) clearTimeout(timer);
  });
}

/**
 * Admin-only callable (`testAiConnection`) that bypasses key and config caches,
 * probes configured primary -> fallback models with a minimal prompt
 * (`maxOutputTokens: 16`, 15s timeout), and returns structured diagnostics
 * without ever leaking the API key.
 */
function createTestAiConnectionHandler({
  db,
  functions,
  GoogleGenerativeAI,
  resolveGeminiKey,
  isAdminCaller,
  timeoutMs = DEFAULT_PROBE_TIMEOUT_MS,
}) {
  return functions
    .runWith({ timeoutSeconds: 30, memory: '256MB' })
    .https.onCall(async (_data, context) => {
      if (!context || !context.auth || !context.auth.uid) {
        throw new functions.https.HttpsError(
          'unauthenticated',
          'Authentication required'
        );
      }

      const allowed = await isAdminCaller(db, context);
      if (!allowed) {
        throw new functions.https.HttpsError(
          'permission-denied',
          'Admin access required'
        );
      }

      const overallStart = Date.now();
      const [apiKey, config] = await Promise.all([
        resolveGeminiKey({ bypassCache: true }),
        resolveAiConfig(db, { bypassCache: true }),
      ]);

      if (!apiKey || !GoogleGenerativeAI) {
        const classified = classifyAiError({ errorCode: 'missing_api_key' });
        return {
          ok: false,
          activeModel: null,
          fallbackUsed: false,
          latencyMs: Math.max(0, Date.now() - overallStart),
          checkedAt: new Date().toISOString(),
          errorCode: classified.errorCode,
          arabicMessage: classified.arabicMessage,
          perModelResults: [],
        };
      }

      const genAI = new GoogleGenerativeAI(apiKey);
      const modelsToProbe = config.chatModels;
      const perModelResults = [];
      let lastError = null;

      for (let idx = 0; idx < modelsToProbe.length; idx++) {
        const modelName = modelsToProbe[idx];
        const modelStart = Date.now();
        try {
          const model = genAI.getGenerativeModel({
            model: modelName,
            generationConfig: {
              maxOutputTokens: 256,
              temperature: 0,
            },
          });
          const result = await withTimeout(
            model.generateContent('Reply with OK'),
            timeoutMs
          );
          const response = await result.response;
          const text = String((response && response.text && response.text()) || '').trim();
          const modelLatencyMs = Math.max(1, Date.now() - modelStart);

          if (!text) {
            const emptyErr = new Error(`${modelName} returned empty text`);
            lastError = emptyErr;
            perModelResults.push({
              model: modelName,
              ok: false,
              status: 'unknown',
              latencyMs: modelLatencyMs,
            });
            continue;
          }

          perModelResults.push({
            model: modelName,
            ok: true,
            status: 'ok',
            latencyMs: modelLatencyMs,
          });

          const fallbackUsed = idx > 0;
          return {
            ok: true,
            activeModel: modelName,
            fallbackUsed,
            latencyMs: modelLatencyMs,
            checkedAt: new Date().toISOString(),
            errorCode: null,
            arabicMessage: fallbackUsed
              ? `يعمل عبر النموذج الاحتياطي (${modelName}) خلال ${modelLatencyMs} مللي ثانية.`
              : `متصل ويعمل بنجاح (${modelName}) خلال ${modelLatencyMs} مللي ثانية.`,
            perModelResults,
          };
        } catch (err) {
          lastError = err;
          const classified = classifyAiError(err);
          perModelResults.push({
            model: modelName,
            ok: false,
            status: classified.errorCode,
            latencyMs: Math.max(0, Date.now() - modelStart),
          });
        }
      }

      const classified = classifyAiError(lastError);
      return {
        ok: false,
        activeModel: null,
        fallbackUsed: false,
        latencyMs: Math.max(0, Date.now() - overallStart),
        checkedAt: new Date().toISOString(),
        errorCode: classified.errorCode,
        arabicMessage: classified.arabicMessage,
        perModelResults,
      };
    });
}

module.exports = {
  ALLOWED_GEMINI_MODELS,
  DEFAULT_AI_CONFIG,
  AI_CONFIG_CACHE_TTL_MS,
  clearAiConfigCache,
  isAllowedGeminiModel,
  sanitizeModelCascade,
  resolveAiConfig,
  classifyAiError,
  createTestAiConnectionHandler,
};
