'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  normalizeLocale,
  resolveUserLocale,
  selectLocalizedNotification,
} = require('../lib/notificationLocale');

test('normalizeLocale maps ISO codes and language names accurately', () => {
  assert.equal(normalizeLocale('ar'), 'ar');
  assert.equal(normalizeLocale('ar-SA'), 'ar');
  assert.equal(normalizeLocale('العربية'), 'ar');
  assert.equal(normalizeLocale('en'), 'en');
  assert.equal(normalizeLocale('en_US'), 'en');
  assert.equal(normalizeLocale('English'), 'en');
  assert.equal(normalizeLocale('fr'), 'fr');
  assert.equal(normalizeLocale('Français'), 'fr');
  assert.equal(normalizeLocale(''), null);
  assert.equal(normalizeLocale(null), null);
});

test('resolveUserLocale defaults to Arabic and ignores legacy settings.language=English', () => {
  assert.equal(resolveUserLocale({ settings: { language: 'English' } }), 'ar');
  assert.equal(resolveUserLocale({}), 'ar');
  assert.equal(resolveUserLocale(null), 'ar');
});

test('resolveUserLocale respects app_language and per-message overrideLocale', () => {
  assert.equal(resolveUserLocale({ app_language: 'en' }), 'en');
  assert.equal(resolveUserLocale({ app_language: 'fr' }), 'fr');
  assert.equal(resolveUserLocale({ app_language: 'ar' }), 'ar');
  assert.equal(resolveUserLocale({ preferred_language: 'en-US' }), 'en');
  assert.equal(resolveUserLocale({ app_language: 'en' }, 'ar'), 'ar');
  assert.equal(resolveUserLocale({ app_language: 'ar' }, 'en'), 'en');
});

test('selectLocalizedNotification picks Arabic, English, or French copy with safe fallbacks', () => {
  const msg = {
    title: 'أنت ما وحدك اليوم 💙',
    body: 'مساعد سند جاهز معاك.',
    titleEn: 'You are not alone today',
    bodyEn: 'Musaid Sanad is here.',
    titleFr: "Vous n'êtes pas seul aujourd'hui",
    bodyFr: 'Musaid Sanad est là pour vous.',
  };

  assert.deepEqual(selectLocalizedNotification(msg, 'ar'), {
    title: 'أنت ما وحدك اليوم 💙',
    body: 'مساعد سند جاهز معاك.',
  });
  assert.deepEqual(selectLocalizedNotification(msg, 'en'), {
    title: 'You are not alone today',
    body: 'Musaid Sanad is here.',
  });
  assert.deepEqual(selectLocalizedNotification(msg, 'fr'), {
    title: "Vous n'êtes pas seul aujourd'hui",
    body: 'Musaid Sanad est là pour vous.',
  });
  // Fallback when English copy is absent
  assert.deepEqual(selectLocalizedNotification({ title: 'عربي', body: 'نص' }, 'en'), {
    title: 'عربي',
    body: 'نص',
  });
});
