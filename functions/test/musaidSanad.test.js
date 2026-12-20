'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  ALLOWED_CATEGORIES,
  MAX_INPUT_CHARS,
  sanitizeInput,
  detectLocalCrisis,
  parseClassifierJson,
  buildClassifierPrompt,
  buildRiskAlertNotificationSpec,
  buildNextDayFollowUpPayload,
} = require('../lib/musaidSanad');

test('sanitizeInput trims whitespace and enforces 300-character cap', () => {
  const longText = '  قلق   شديد  ' + 'أ'.repeat(400);
  const res = sanitizeInput(longText);
  assert.equal(res.length, MAX_INPUT_CHARS);
  assert.ok(res.startsWith('قلق شديد '));
});

test('detectLocalCrisis catches Arabic, Sudanese, and English self-harm phrases', () => {
  assert.equal(detectLocalCrisis('ما داير أعيش تاني'), true);
  assert.equal(detectLocalCrisis('أفكر أنتحر'), true);
  assert.equal(detectLocalCrisis('I want to kill myself'), true);
  assert.equal(detectLocalCrisis('مضغوط من الشغل بس'), false);
  assert.equal(detectLocalCrisis('نومي متقطع اليومين ديل'), false);
});

test('parseClassifierJson accepts valid closed-set categories and rejects unknown ones', () => {
  for (const cat of ALLOWED_CATEGORIES) {
    assert.equal(parseClassifierJson(`{"category":"${cat}"}`), cat);
  }
  assert.equal(parseClassifierJson('```json\n{"category": "sleep"}\n```'), 'sleep');
  assert.equal(parseClassifierJson('{"category":"hallucinated_value"}'), 'unsure');
  assert.equal(parseClassifierJson('not json at all'), 'unsure');
});

test('buildClassifierPrompt includes closed set and forbids advice/chat', () => {
  const prompt = buildClassifierPrompt('عندي توتر قبل الامتحان');
  assert.ok(prompt.includes('anxiety'));
  assert.ok(prompt.includes('danger'));
  assert.ok(prompt.includes('ONLY valid JSON'));
});

test('buildRiskAlertNotificationSpec NEVER leaks raw user message text', () => {
  const rawUserMessage = 'CRISIS_USER_INPUT_SHOULD_NEVER_APPEAR';
  const spec = buildRiskAlertNotificationSpec(
    {
      user_id: 'uid_42',
      user_name: 'أحمد حسن',
      message: rawUserMessage,
      text: rawUserMessage,
    },
    'alert_1'
  );
  const serialized = JSON.stringify(spec);
  assert.ok(spec.body.includes('أحمد حسن'));
  assert.equal(spec.actionRoute, '/admin/musaid-sanad');
  assert.equal(serialized.includes(rawUserMessage), false);
});

test('buildNextDayFollowUpPayload returns zero-AI multilingual template routed to /musaid-sanad', () => {
  const sleep = buildNextDayFollowUpPayload('sleep');
  assert.equal(sleep.actionRoute, '/musaid-sanad');
  assert.equal(sleep.type, 'musaid_followup');
  assert.ok(sleep.title.includes('نومك'));
  assert.ok(sleep.titleEn.includes('sleep'));
  assert.ok(sleep.titleFr.includes('dormi'));
  assert.equal(sleep.locale, undefined);

  const enLoneliness = buildNextDayFollowUpPayload('loneliness', 'en');
  assert.equal(enLoneliness.locale, 'en');
  assert.equal(enLoneliness.titleEn, 'You are not alone today');

  const generic = buildNextDayFollowUpPayload('other');
  assert.equal(generic.actionRoute, '/musaid-sanad');
  assert.ok(generic.title.length > 0);
  assert.ok(generic.titleEn.length > 0);
});

test('buildMusaidChatSystemPrompt addresses user warmly in Sudanese Arabic and promotes Sanad services without diagnosing', () => {
  const { buildMusaidChatSystemPrompt } = require('../lib/musaidSanad');
  const arPrompt = buildMusaidChatSystemPrompt({ locale: 'ar', userName: 'مهند' });
  assert.ok(arPrompt.includes('مساعد سند'));
  assert.ok(arPrompt.includes('مهند'));
  assert.ok(arPrompt.includes('سودانية'));
  assert.ok(arPrompt.includes('المقالات'));
  assert.ok(arPrompt.includes('أخصائي'));

  const enPrompt = buildMusaidChatSystemPrompt({ locale: 'en', userName: 'Sara' });
  assert.ok(enPrompt.includes('Musaid Sanad'));
  assert.ok(enPrompt.includes('Sara'));
});

test('normalizeMusaidChatHistory strips leading model messages and caps length', () => {
  const { normalizeMusaidChatHistory } = require('../lib/musaidSanad');
  const hist = normalizeMusaidChatHistory([
    { role: 'model', content: 'مرحباً بك' },
    { role: 'user', content: 'ممكن اتكلم معاك؟' },
    { role: 'assistant', content: 'أهلاً بك بالتأكيد!' },
  ]);
  assert.equal(hist.length, 2);
  assert.equal(hist[0].role, 'user');
  assert.equal(hist[1].role, 'model');
});

test('chatWithMusaidSanad intercepts crisis locally with privacy-safe alert and zero AI calls', async () => {
  const { createMusaidSanadHandlers } = require('../lib/musaidSanad');
  const riskAlertsAdded = [];
  let aiCalled = false;

  const fakeDb = {
    collection: (name) => ({
      doc: () => ({
        get: async () => ({ exists: true, data: () => ({ display_name: 'أحمد' }) }),
      }),
      add: async (doc) => {
        if (name === 'musaid_risk_alerts') riskAlertsAdded.push(doc);
        return { id: 'alert_99' };
      },
    }),
  };
  const fakeAdmin = {
    firestore: { FieldValue: { serverTimestamp: () => 'TS' } },
  };
  const fakeFunctions = {
    runWith: () => ({ https: { onCall: (fn) => fn } }),
    https: {
      onCall: (fn) => fn,
      HttpsError: class extends Error {
        constructor(code, msg) {
          super(msg);
          this.code = code;
        }
      },
    },
    firestore: { document: () => ({ onCreate: (fn) => fn }) },
    pubsub: { schedule: () => ({ timeZone: () => ({ onRun: (fn) => fn }) }) },
  };
  class FakeGenAI {
    getGenerativeModel() {
      aiCalled = true;
      throw new Error('Should not call AI on crisis');
    }
  }

  const handlers = createMusaidSanadHandlers({
    db: fakeDb,
    admin: fakeAdmin,
    functions: fakeFunctions,
    GoogleGenerativeAI: FakeGenAI,
  });

  const res = await handlers.chatWithMusaidSanad(
    { message: 'ما داير أعيش تاني' },
    { auth: { uid: 'u_crisis' } }
  );
  assert.equal(res.isDanger, true);
  assert.equal(res.aiUsed, false);
  assert.equal(aiCalled, false);
  assert.equal(riskAlertsAdded.length, 1);
  assert.equal(riskAlertsAdded[0].user_name, 'أحمد');
  assert.equal(JSON.stringify(riskAlertsAdded[0]).includes('ما داير'), false);
});

test('chatWithMusaidSanad honors explicit 0 daily chat limit and 7/15 defaults', async () => {
  const {
    createMusaidSanadHandlers,
    DEFAULT_FREE_DAILY_CHAT_LIMIT,
    DEFAULT_PREMIUM_DAILY_CHAT_LIMIT,
  } = require('../lib/musaidSanad');

  assert.equal(DEFAULT_FREE_DAILY_CHAT_LIMIT, 7);
  assert.equal(DEFAULT_PREMIUM_DAILY_CHAT_LIMIT, 15);

  let aiCalled = false;
  const buildHandlers = ({ cfgDoc, isPremium = false, usedCount = 0 }) => {
    const fakeDb = {
      collection: (name) => ({
        doc: () => ({
          get: async () => {
            if (name === 'musaid_config') {
              return { exists: cfgDoc != null, data: () => cfgDoc || {} };
            }
            if (name === 'users') {
              return {
                exists: true,
                data: () => ({ display_name: 'سارة', is_premium: isPremium }),
              };
            }
            if (name === 'musaid_chat_daily_usage') {
              return { exists: usedCount > 0, data: () => ({ count: usedCount }) };
            }
            return { exists: false, data: () => ({}) };
          },
          set: async () => {},
        }),
      }),
      runTransaction: async (fn) =>
        fn({
          get: async (ref) => ref.get(),
          set: () => {},
        }),
    };
    const fakeAdmin = {
      firestore: {
        FieldValue: {
          serverTimestamp: () => 'TS',
          increment: (v) => v,
        },
      },
    };
    const fakeFunctions = {
      runWith: () => ({ https: { onCall: (fn) => fn } }),
      https: {
        onCall: (fn) => fn,
        HttpsError: class extends Error {
          constructor(code, msg) {
            super(msg);
            this.code = code;
          }
        },
      },
      firestore: { document: () => ({ onCreate: (fn) => fn }) },
      pubsub: { schedule: () => ({ timeZone: () => ({ onRun: (fn) => fn }) }) },
    };
    class FakeGenAI {
      getGenerativeModel() {
        aiCalled = true;
        throw new Error('Should not call AI when quota is exceeded');
      }
    }
    return createMusaidSanadHandlers({
      db: fakeDb,
      admin: fakeAdmin,
      functions: fakeFunctions,
      GoogleGenerativeAI: FakeGenAI,
    });
  };

  // Explicit 0 limit disables AI chat immediately with 0 AI calls
  const zeroHandlers = buildHandlers({
    cfgDoc: { free_daily_chat_limit: 0, premium_daily_chat_limit: 15 },
    isPremium: false,
    usedCount: 0,
  });
  const zeroRes = await zeroHandlers.chatWithMusaidSanad(
    { message: 'مرحبا كيف أهدئ توتري؟' },
    { auth: { uid: 'u_zero' } }
  );
  assert.equal(zeroRes.quotaExceeded, true);
  assert.equal(zeroRes.aiUsed, false);
  assert.equal(zeroRes.dailyLimit, 0);
  assert.equal(zeroRes.remainingToday, 0);
  assert.equal(aiCalled, false);

  // Missing/null config fields fall back to 7 (free) and 15 (premium)
  const freeDefaultHandlers = buildHandlers({
    cfgDoc: { free_daily_chat_limit: null },
    isPremium: false,
    usedCount: 7,
  });
  const freeDefaultRes = await freeDefaultHandlers.chatWithMusaidSanad(
    { message: 'أشعر بضغط بسيط' },
    { auth: { uid: 'u_free_default' } }
  );
  assert.equal(freeDefaultRes.quotaExceeded, true);
  assert.equal(freeDefaultRes.dailyLimit, 7);
  assert.equal(freeDefaultRes.remainingToday, 0);

  const premiumSavedHandlers = buildHandlers({
    cfgDoc: { premium_daily_chat_limit: 18 },
    isPremium: true,
    usedCount: 18,
  });
  const premiumSavedRes = await premiumSavedHandlers.chatWithMusaidSanad(
    { message: 'أشعر بضغط بسيط' },
    { auth: { uid: 'u_prem_saved' } }
  );
  assert.equal(premiumSavedRes.quotaExceeded, true);
  assert.equal(premiumSavedRes.dailyLimit, 18);
  assert.equal(aiCalled, false);
});

test('chatWithMusaidSanad consumes system_settings/ai_config and reports accurate fallback model', async () => {
  const { createMusaidSanadHandlers } = require('../lib/musaidSanad');
  const attempted = [];

  const fakeDb = {
    collection: (name) => ({
      doc: (id) => ({
        get: async () => {
          if (name === 'system_settings' && id === 'api_keys') {
            return { exists: true, data: () => ({ gemini_api_key: 'fake-key' }) }; // secret-scan:allow
          }
          if (name === 'system_settings' && id === 'ai_config') {
            return {
              exists: true,
              data: () => ({
                primary_model: 'gemini-4-hydrogen',
                fallback_model: 'gemini-2.5-flash',
              }),
            };
          }
          if (name === 'users') {
            return { exists: true, data: () => ({ display_name: 'سارة', is_premium: true }) };
          }
          return { exists: false, data: () => ({}) };
        },
        set: async () => {},
      }),
    }),
    runTransaction: async (fn) =>
      fn({
        get: async () => ({ exists: false, data: () => ({}) }),
        set: () => {},
      }),
  };

  const fakeAdmin = {
    firestore: {
      FieldValue: {
        serverTimestamp: () => 'TS',
        increment: (n) => n,
      },
    },
  };
  const fakeFunctions = {
    runWith: () => ({ https: { onCall: (fn) => fn } }),
    https: {
      onCall: (fn) => fn,
      HttpsError: class extends Error {
        constructor(code, msg, details) {
          super(msg);
          this.code = code;
          this.details = details;
        }
      },
    },
    firestore: { document: () => ({ onCreate: (fn) => fn }) },
    pubsub: { schedule: () => ({ timeZone: () => ({ onRun: (fn) => fn }) }) },
  };

  class FakeGenAI {
    getGenerativeModel({ model }) {
      attempted.push(model);
      return {
        startChat: () => ({
          sendMessage: async () => {
            if (model === 'gemini-4-hydrogen') {
              const err = new Error('404 not found');
              err.status = 404;
              throw err;
            }
            return { response: { text: () => 'أنا هنا معك يا سارة، خذي نفساً هادئاً.' } };
          },
        }),
      };
    }
  }

  const handlers = createMusaidSanadHandlers({
    db: fakeDb,
    admin: fakeAdmin,
    functions: fakeFunctions,
    GoogleGenerativeAI: FakeGenAI,
  });

  const res = await handlers.chatWithMusaidSanad(
    { message: 'أشعر ببعض القلق اليوم' },
    { auth: { uid: 'u_ok' } }
  );
  assert.deepEqual(attempted, ['gemini-4-hydrogen', 'gemini-2.5-flash']);
  assert.equal(res.aiUsed, true);
  assert.equal(res.model, 'gemini-2.5-flash');
  assert.equal(res.fallbackUsed, true);
  assert.ok(res.reply.includes('سارة'));
});
