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
