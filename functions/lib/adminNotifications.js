'use strict';

/**
 * Pure business logic for Admin Notification Campaigns:
 * - Audience segmentation & live recipient count estimation
 * - Campaign payload & scheduling validation
 * - Notification document construction for FCM fanout (`onNotificationCreated`)
 */

const {
  CAMPAIGN_SOURCE_ADMIN,
  isValidCampaignId,
} = require('./campaignTelemetry');

const AUDIENCE_SEGMENTS = Object.freeze([
  'all',
  'premium',
  'free',
  'incomplete_profile',
  'active_7d',
  'inactive_14d',
  'therapists',
  'push_enabled',
]);

const MAX_TITLE_LENGTH = 80;
const MAX_BODY_LENGTH = 300;
const MIN_SCHEDULE_LEAD_MS = 60 * 1000; // at least 1 minute in the future

/**
 * Normalizes Firestore Timestamp / Date / ISO string / epoch ms into a Date or null.
 */
function parseTimestamp(value) {
  if (!value) return null;
  if (value instanceof Date) {
    return Number.isNaN(value.getTime()) ? null : value;
  }
  if (typeof value.toDate === 'function') {
    const d = value.toDate();
    return d instanceof Date && !Number.isNaN(d.getTime()) ? d : null;
  }
  if (typeof value === 'number' && Number.isFinite(value)) {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'string' && value.trim()) {
    const d = new Date(value.trim());
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'object' && typeof value._seconds === 'number') {
    return new Date(value._seconds * 1000);
  }
  return null;
}

/**
 * Returns true when a user has an active/premium subscription.
 */
function isPremiumUser(user) {
  if (!user || typeof user !== 'object') return false;
  if (user.is_premium === true) return true;
  const status = String(user.subscription_status || '').toLowerCase();
  return status === 'active' || status === 'premium' || status === 'trialing';
}

function hasRealProfileName(user) {
  const candidates = [
    user.display_name,
    user.name,
    user.full_name,
    [user.first_name, user.last_name].filter(Boolean).join(' '),
  ];
  return candidates.some((raw) => {
    if (typeof raw !== 'string') return false;
    const t = raw.trim().toLowerCase();
    return t.length > 0 && t !== 'user' && t !== 'مستخدم';
  });
}

/**
 * Returns true when a user profile is missing any of the 3 core profile fields
 * (real name, phone/WhatsApp number, or valid email address).
 * Matches AdminUser.hasBasicProfile in the Admin Users screen.
 */
function isIncompleteProfileUser(user) {
  if (!user || typeof user !== 'object') return false;
  const role = String(user.role || 'user').toLowerCase();
  if (role === 'admin' || role === 'therapist') return false;
  const hasName = hasRealProfileName(user);
  const phone = String(
    user.phone || user.phone_number || user.whatsapp_number || ''
  ).trim();
  const email = String(user.email || '').trim();
  const hasEmail =
    email.length > 0 &&
    email.toLowerCase() !== 'no email' &&
    email.includes('@');
  return !(hasName && phone.length > 0 && hasEmail);
}

/**
 * Returns the user's most recent activity timestamp, if present.
 */
function getLastActivityDate(user) {
  if (!user || typeof user !== 'object') return null;
  const candidates = [
    user.last_active_at,
    user.last_active,
    user.last_login,
    user.last_seen,
    user.updated_at,
    user.created_at,
  ];
  for (const c of candidates) {
    const parsed = parseTimestamp(c);
    if (parsed) return parsed;
  }
  return null;
}

/**
 * Matches AdminDashboard (`isDemoUser` / `isGuestUserData`) and Users List
 * (`isGuestUser`) so every screen uses one single definition of real users.
 */
function isDemoOrGuestUser(user) {
  if (!user || typeof user !== 'object') return true;
  if (user.is_demo === true) return true;
  const authProvider = String(user.auth_provider || '').trim().toLowerCase();
  if (authProvider === 'anonymous') return true;
  const email = String(user.email || '').trim();
  const phone = String(
    user.phone_number || user.phone || user.whatsapp_number || ''
  ).trim();
  const noEmail = !email || email === 'No Email';
  const noPhone = !phone;
  const unknownProvider = !authProvider || authProvider === 'unknown';
  return unknownProvider && noEmail && noPhone;
}

/**
 * Returns true when the user explicitly disabled push notifications.
 */
function isUserNotificationsOptedOut(user) {
  if (!user || typeof user !== 'object') return false;
  if (user.notifications_enabled === false || user.push_enabled === false) {
    return true;
  }
  const prefs = user.notification_preferences;
  return Boolean(prefs && typeof prefs === 'object' && prefs.push_enabled === false);
}

/**
 * Returns true when the user has not disabled push notifications and has an
 * associated FCM token (either on the user doc or in `pushTokenUserIds`).
 */
function isUserPushEligible(user, pushTokenUserIds = null) {
  if (!user || typeof user !== 'object') return false;
  if (isUserNotificationsOptedOut(user)) {
    return false;
  }
  const uid = String(user.uid || user.id || '');
  if (pushTokenUserIds && uid && pushTokenUserIds.has(uid)) {
    return true;
  }
  if (typeof user.fcm_token === 'string' && user.fcm_token.trim().length > 0) {
    return true;
  }
  if (Array.isArray(user.fcm_tokens) && user.fcm_tokens.length > 0) {
    return true;
  }
  return false;
}

/**
 * Deterministic audience segment matcher.
 */
function matchesAudienceSegment(user, segment, now = new Date(), pushTokenUserIds = null) {
  if (!user || typeof user !== 'object') return false;
  if (user.is_deleted === true || user.account_deleted === true) return false;
  if (isDemoOrGuestUser(user)) return false;

  const normalizedSegment = String(segment || 'all').trim();
  const role = String(user.role || 'user').toLowerCase();

  switch (normalizedSegment) {
    case 'all':
      return true;
    case 'premium':
      return isPremiumUser(user);
    case 'free':
      return role !== 'admin' && role !== 'therapist' && !isPremiumUser(user);
    case 'incomplete_profile':
      return isIncompleteProfileUser(user);
    case 'active_7d': {
      const last = getLastActivityDate(user);
      if (!last) return false;
      const diffMs = now.getTime() - last.getTime();
      return diffMs >= 0 && diffMs <= 7 * 24 * 60 * 60 * 1000;
    }
    case 'inactive_14d': {
      if (role === 'admin') return false;
      const last = getLastActivityDate(user);
      if (!last) return true;
      return now.getTime() - last.getTime() >= 14 * 24 * 60 * 60 * 1000;
    }
    case 'therapists':
      return role === 'therapist';
    case 'push_enabled':
      return isUserPushEligible(user, pushTokenUserIds);
    default:
      return false;
  }
}

/**
 * Computes expected recipient counts and push-reachable counts across all
 * supported audience segments in a single pass.
 */
function estimateAudienceCounts(users, now = new Date(), pushTokenUserIds = null) {
  const list = Array.isArray(users) ? users : [];
  const segmentCounts = {};
  const pushReachableCounts = {};

  for (const seg of AUDIENCE_SEGMENTS) {
    segmentCounts[seg] = 0;
    pushReachableCounts[seg] = 0;
  }

  let totalActiveUsers = 0;
  let notificationsOffCount = 0;
  let excludedDemoOrGuestCount = 0;
  for (const user of list) {
    if (!user || user.is_deleted === true || user.account_deleted === true) {
      continue;
    }
    if (isDemoOrGuestUser(user)) {
      excludedDemoOrGuestCount += 1;
      continue;
    }
    totalActiveUsers += 1;
    if (isUserNotificationsOptedOut(user)) {
      notificationsOffCount += 1;
    }
    const pushReady = isUserPushEligible(user, pushTokenUserIds);
    for (const seg of AUDIENCE_SEGMENTS) {
      if (matchesAudienceSegment(user, seg, now, pushTokenUserIds)) {
        segmentCounts[seg] += 1;
        if (pushReady) {
          pushReachableCounts[seg] += 1;
        }
      }
    }
  }

  return {
    totalUsers: totalActiveUsers,
    notificationsOffCount,
    excludedDemoOrGuestCount,
    segmentCounts,
    pushReachableCounts,
  };
}

/**
 * Validates and normalizes an external http/https URL, returning null if unsafe.
 */
function normalizeSafeHttpUrl(rawUrl) {
  const trimmed = String(rawUrl || '').trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

/**
 * Validates a create-campaign payload for either immediate or scheduled send.
 */
function validateCampaignPayload(payload, now = new Date()) {
  if (!payload || typeof payload !== 'object') {
    throw new Error('Campaign payload is required');
  }

  const title = String(payload.title || '').trim();
  const body = String(payload.body || '').trim();
  if (!title) throw new Error('Notification title is required');
  if (!body) throw new Error('Notification body is required');
  if (title.length > MAX_TITLE_LENGTH) {
    throw new Error(`Title exceeds ${MAX_TITLE_LENGTH} characters`);
  }
  if (body.length > MAX_BODY_LENGTH) {
    throw new Error(`Body exceeds ${MAX_BODY_LENGTH} characters`);
  }

  const segment = String(payload.segment || 'all').trim();
  if (!AUDIENCE_SEGMENTS.includes(segment)) {
    throw new Error(`Unsupported audience segment: ${segment}`);
  }

  const scheduleMode = String(payload.scheduleMode || 'now').trim();
  if (scheduleMode !== 'now' && scheduleMode !== 'scheduled') {
    throw new Error(`Unsupported scheduleMode: ${scheduleMode}`);
  }

  let scheduledAt = null;
  if (scheduleMode === 'scheduled') {
    scheduledAt = parseTimestamp(payload.scheduledAt);
    if (!scheduledAt) {
      throw new Error('Valid scheduledAt ISO timestamp is required');
    }
    if (scheduledAt.getTime() < now.getTime() + MIN_SCHEDULE_LEAD_MS) {
      throw new Error('Scheduled time must be at least 1 minute in the future');
    }
  }

  const rawActionRoute = String(payload.actionRoute || '').trim();
  let actionRoute = null;
  if (rawActionRoute) {
    if (!rawActionRoute.startsWith('/')) {
      throw new Error('actionRoute must start with /');
    }
    actionRoute = rawActionRoute;
  }

  const rawLinkUrl = String(payload.linkUrl || '').trim();
  let linkUrl = null;
  if (rawLinkUrl) {
    linkUrl = normalizeSafeHttpUrl(rawLinkUrl);
    if (!linkUrl) {
      throw new Error('linkUrl must be a valid http(s) URL');
    }
  }

  const linkLabel = linkUrl
    ? String(payload.linkLabel || '').trim() || 'اضغط هنا'
    : null;

  // Enforce mutual exclusivity: external URL takes precedence if both somehow supplied
  if (linkUrl && actionRoute) {
    actionRoute = null;
  }

  const destinationLabel = String(payload.destinationLabel || '').trim();

  return {
    title,
    body,
    segment,
    scheduleMode,
    scheduledAt,
    actionRoute,
    linkUrl,
    linkLabel,
    destinationLabel,
  };
}

/**
 * Builds a single `notifications/{id}` document matching `onNotificationCreated`
 * and `AppNotification.fromFirestore`.
 */
function buildNotificationDoc({
  userId,
  title,
  body,
  campaignId = null,
  actionRoute = null,
  linkUrl = null,
  linkLabel = null,
  isTest = false,
  createdAt = null,
}) {
  const hasValidCampaignId =
    !isTest && campaignId !== null && campaignId !== undefined && campaignId !== '';
  if (hasValidCampaignId && !isValidCampaignId(campaignId)) {
    throw new Error(`Invalid campaignId: ${campaignId}`);
  }

  const dataPayload = {
    is_announcement: !isTest,
    ...(isTest ? { is_test: true } : {}),
    ...(hasValidCampaignId ? { campaign_id: campaignId } : {}),
    ...(linkUrl ? { link_url: linkUrl } : {}),
    ...(linkUrl && linkLabel ? { link_label: linkLabel } : {}),
  };

  return {
    user_id: userId,
    title: isTest && !title.startsWith('[تجربة]') ? `[تجربة] ${title}` : title,
    body,
    type: 'system',
    created_at: createdAt,
    is_read: false,
    data: dataPayload,
    ...(hasValidCampaignId ? { campaign_source: CAMPAIGN_SOURCE_ADMIN } : {}),
    ...(actionRoute ? { action_route: actionRoute } : {}),
    push_fcm: true,
  };
}

module.exports = {
  AUDIENCE_SEGMENTS,
  MAX_TITLE_LENGTH,
  MAX_BODY_LENGTH,
  MIN_SCHEDULE_LEAD_MS,
  parseTimestamp,
  isPremiumUser,
  isDemoOrGuestUser,
  isUserNotificationsOptedOut,
  isIncompleteProfileUser,
  getLastActivityDate,
  isUserPushEligible,
  matchesAudienceSegment,
  estimateAudienceCounts,
  normalizeSafeHttpUrl,
  validateCampaignPayload,
  buildNotificationDoc,
};
