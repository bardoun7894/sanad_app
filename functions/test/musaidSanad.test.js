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

test('buildNextDayFollowUpPayload returns zero-AI template routed to /musaid-sanad', () => {
  const sleep = buildNextDayFollowUpPayload('sleep');
  assert.equal(sleep.actionRoute, '/musaid-sanad');
  assert.equal(sleep.type, 'musaid_followup');
  assert.ok(sleep.title.includes('نومك'));

  const generic = buildNextDayFollowUpPayload('other');
  assert.equal(generic.actionRoute, '/musaid-sanad');
  assert.ok(generic.title.length > 0);
});

test('buildMusaidChatSystemPrompt addresses user warmly and promotes Sanad services without diagnosing', () => {
  const { buildMusaidChatSystemPrompt } = require('../lib/musaidSanad');
  const arPrompt = buildMusaidChatSystemPrompt({ locale: 'ar', userName: 'مهند' });
  assert.ok(arPrompt.includes('مساعد سند'));
  assert.ok(arPrompt.includes('مهند'));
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
