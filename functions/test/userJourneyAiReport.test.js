'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { computeUsageInsights } = require('../lib/usageInsights');
const {
  buildUserJourneyPrompt,
  buildFallbackUserJourneyReport,
} = require('../lib/userJourneyAiReport');

const now = Date.parse('2026-11-09T10:00:00Z');
const daysAgo = (n) => now - n * 24 * 60 * 60 * 1000;
const consent = { accepted: true, version: '2026-10-01' };

const sampleInsights = computeUsageInsights({
  users: [
    { id: 'u1', data: { name: 'Consenting Amal', role: 'user', has_complete_profile: true, is_premium: true, last_seen: daysAgo(1), created_at: daysAgo(20), ai_privacy_consent: consent } },
    { id: 'u2', data: { name: 'Private Badr SecretName', role: 'user', has_complete_profile: true, is_premium: false, last_seen: daysAgo(2), created_at: daysAgo(25) } },
  ],
  events: [
    { section: 'mood', uid: 'u1', at: daysAgo(1) },
    { section: 'aiChat', uid: 'u2', at: daysAgo(1), weight: 5 },
  ],
  journeyEvents: [
    { section: 'home', uid: 'u1', at: daysAgo(1), durationSeconds: 20, platform: 'ios' },
    { section: 'reels', uid: 'u1', at: daysAgo(1) + 60 * 1000, durationSeconds: 95, platform: 'ios' },
    { section: 'therapists', uid: 'u1', at: daysAgo(1) + 3 * 60 * 1000, durationSeconds: 45, platform: 'ios' },
  ],
  now,
  windowDays: 30,
});

test('buildUserJourneyPrompt never leaks names of non-consenting users', () => {
  const prompt = buildUserJourneyPrompt(sampleInsights, 'ar');
  assert.ok(prompt.includes('Consenting Amal'));
  assert.equal(prompt.includes('Private Badr SecretName'), false);
  assert.ok(prompt.includes('Anonymous User #'));
  assert.ok(prompt.includes('24-Hour Entry Distribution'));
  assert.ok(prompt.includes('Navigation Paths & Session Flows'));
  assert.ok(prompt.includes('Home screen -> Sanad Reels -> Browse therapists'));
  assert.ok(prompt.includes('Conversion Funnel'));
  assert.ok(prompt.includes('Customer Targeting Segments'));
});

test('buildFallbackUserJourneyReport produces structured Arabic and English reports', () => {
  const arReport = buildFallbackUserJourneyReport(sampleInsights, 'ar');
  assert.ok(arReport.includes('## 1. الملخص التنفيذي'));
  assert.ok(arReport.includes('### مسارات التنقل داخل الجلسة'));
  assert.ok(arReport.includes('## 5. شرائح العملاء للاستهداف'));

  const enReport = buildFallbackUserJourneyReport(sampleInsights, 'en');
  assert.ok(enReport.includes('## 1. Executive Summary'));
  assert.ok(enReport.includes('### Session Navigation Flows'));
  assert.ok(enReport.includes('Home screen -> Sanad Reels -> Browse therapists'));
  assert.ok(enReport.includes('## 5. Customer Targeting Segments'));
});
