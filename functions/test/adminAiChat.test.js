'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  DEFAULT_ADMIN_AI_MODELS,
  normalizeAdminChatMessages,
  createAdminAiChatHandler,
} = require('../lib/adminAiChat');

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

test('normalizeAdminChatMessages trims leading model turns and normalizes assistant roles', () => {
  assert.equal(normalizeAdminChatMessages([]), null);
  assert.equal(normalizeAdminChatMessages(null), null);

  const parsed = normalizeAdminChatMessages([
    { role: 'model', content: 'أهلاً بك' },
    { role: 'user', content: 'كم عدد المستخدمين اليوم؟' },
    { role: 'assistant', content: '120 مستخدم نشط' },
    { role: 'user', content: 'وما هي التنبيهات الحرجة؟' },
  ]);

  assert.equal(parsed.history.length, 2);
  assert.equal(parsed.history[0].role, 'user');
  assert.equal(parsed.history[1].role, 'model');
  assert.equal(parsed.lastMessage, 'وما هي التنبيهات الحرجة؟');
});

test('adminAiChat enforces auth and admin/owner authorization', async () => {
  const functions = makeFakeFunctions();
  const handler = createAdminAiChatHandler({
    db: {},
    functions,
    GoogleGenerativeAI: class {},
    resolveGeminiKey: async () => 'fake-key',
    isAdminCaller: async () => false,
  });

  await assert.rejects(
    () => handler({ messages: [{ role: 'user', content: 'hi' }] }, {}),
    (err) => err.code === 'unauthenticated'
  );

  await assert.rejects(
    () =>
      handler(
        { messages: [{ role: 'user', content: 'hi' }] },
        { auth: { uid: 'regular-user', token: {} } }
      ),
    (err) => err.code === 'permission-denied'
  );
});

test('adminAiChat falls back cleanly when primary model fails or returns empty text', async () => {
  const functions = makeFakeFunctions();
  const attempted = [];

  class FakeGenAI {
    getGenerativeModel({ model }) {
      attempted.push(model);
      return {
        startChat: () => ({
          sendMessage: async () => {
            if (model === DEFAULT_ADMIN_AI_MODELS[0]) {
              throw new Error('503 overloaded');
            }
            return {
              response: {
                text: () => 'ملخص صباحي: كل الأنظمة تعمل بكفاءة.',
                usageMetadata: { totalTokenCount: 88 },
              },
            };
          },
        }),
      };
    }
  }

  const handler = createAdminAiChatHandler({
    db: {},
    functions,
    GoogleGenerativeAI: FakeGenAI,
    resolveGeminiKey: async () => 'fake-key',
    isAdminCaller: async () => true,
  });

  const out = await handler(
    {
      messages: [{ role: 'user', content: 'أعطني ملخص اليوم' }],
      systemPrompt: 'أنت مساعد لوحة إدارة سند',
    },
    { auth: { uid: 'owner-1', token: { owner: true } } }
  );

  assert.deepEqual(attempted, [
    DEFAULT_ADMIN_AI_MODELS[0],
    DEFAULT_ADMIN_AI_MODELS[1],
  ]);
  assert.equal(out.model, DEFAULT_ADMIN_AI_MODELS[1]);
  assert.equal(out.content, 'ملخص صباحي: كل الأنظمة تعمل بكفاءة.');
  assert.equal(out.tokensUsed, 88);
});
