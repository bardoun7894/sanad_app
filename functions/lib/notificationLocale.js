'use strict';

const DEFAULT_LOCALE = 'ar';

/**
 * Normalizes a raw locale or language name into 'ar' | 'en' | 'fr' | null.
 */
function normalizeLocale(raw) {
  if (typeof raw !== 'string') return null;
  const val = raw.trim().toLowerCase();
  if (!val) return null;
  if (val === 'ar' || val.startsWith('ar-') || val.startsWith('ar_') || val === 'arabic' || val === 'العربية') {
    return 'ar';
  }
  if (val === 'en' || val.startsWith('en-') || val.startsWith('en_') || val === 'english') {
    return 'en';
  }
  if (val === 'fr' || val.startsWith('fr-') || val.startsWith('fr_') || val === 'french' || val === 'français' || val === 'francais') {
    return 'fr';
  }
  return null;
}

/**
 * Resolves the user's app notification language ('ar' | 'en' | 'fr').
 *
 * Priority:
 *  1. Explicit per-notification override (e.g. queue item `locale` captured from the app)
 *  2. Explicit Firestore app language fields (`app_language`, `preferred_language`, `locale`)
 *  3. Default: 'ar' (Sanad's default UI language)
 *
 * Intentionally ignores legacy `userData.settings.language` because historical
 * signups wrote `'English'` as a default for all users regardless of app UI language.
 */
function resolveUserLocale(userData, overrideLocale) {
  const fromOverride = normalizeLocale(overrideLocale);
  if (fromOverride) return fromOverride;

  if (userData && typeof userData === 'object') {
    const candidates = [
      userData.app_language,
      userData.preferred_language,
      userData.locale,
    ];
    for (const candidate of candidates) {
      const normalized = normalizeLocale(candidate);
      if (normalized) return normalized;
    }
  }

  return DEFAULT_LOCALE;
}

/**
 * Picks notification title and body matching the resolved app locale.
 * Expects `message.title`/`message.body` to be Arabic (default), with optional
 * `titleEn`/`bodyEn` and `titleFr`/`bodyFr`.
 */
function selectLocalizedNotification(message, locale) {
  const msg = message || {};
  const arTitle = String(msg.title || '');
  const arBody = String(msg.body || '');
  const enTitle = String(msg.titleEn || '');
  const enBody = String(msg.bodyEn || '');
  const frTitle = String(msg.titleFr || '');
  const frBody = String(msg.bodyFr || '');

  if (locale === 'en') {
    return {
      title: enTitle || arTitle,
      body: enBody || arBody,
    };
  }
  if (locale === 'fr') {
    return {
      title: frTitle || enTitle || arTitle,
      body: frBody || enBody || arBody,
    };
  }
  return {
    title: arTitle || enTitle,
    body: arBody || enBody,
  };
}

module.exports = {
  DEFAULT_LOCALE,
  normalizeLocale,
  resolveUserLocale,
  selectLocalizedNotification,
};
