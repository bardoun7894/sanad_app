'use strict';

/**
 * Admin usage insights & User Journey analytics:
 * - Which app sections users actually visit and how long they spend there
 * - Peak entry hours (full 24h Riyadh breakdown) and busiest weekdays (7d)
 * - Active user counts (1d / 7d / window), retention & conversion funnel
 * - Customer targeting segments (high-intent unbooked, frequent AI users,
 *   at-risk inactive, power users, free engaged)
 * - Most active users (privacy-consent-aware) and first feature tried
 * - Platform breakdown (iOS / Android / Web)
 *
 * Merges historical records from existing collections with screen-visit /
 * dwell-time telemetry from `user_journey_events`.
 */

const { AI_PRIVACY_CONSENT_VERSION } = require('./aiPrivacyConsent');
const {
  buildConversionFunnel,
  buildTargetingSegments,
  buildPlatformAndEngagement,
  buildNavigationPaths,
} = require('./usageInsightsCohorts');

const DAY_MS = 24 * 60 * 60 * 1000;
const RIYADH_OFFSET_MS = 3 * 60 * 60 * 1000;

const SECTIONS = {
  mood: { ar: 'تسجيل المشاعر (المزاج)', en: 'Mood check-in' },
  challenges: { ar: 'التحديات اليومية', en: 'Daily challenges' },
  tests: { ar: 'الاختبارات النفسية', en: 'Psychological tests' },
  aiChat: { ar: 'المحادثة مع الذكاء الاصطناعي', en: 'AI chat' },
  bookings: { ar: 'حجز جلسات مع معالج', en: 'Therapist bookings' },
  therapistChat: { ar: 'المحادثة مع المعالج', en: 'Therapist chat' },
  community: { ar: 'المجتمع', en: 'Community posts' },
  support: { ar: 'الدعم الفني', en: 'Support chat' },
  home: { ar: 'الشاشة الرئيسية', en: 'Home screen' },
  therapists: { ar: 'استعراض المعالجين', en: 'Browse therapists' },
  reels: { ar: 'سند ريلز (فيديوهات قصيرة)', en: 'Sanad Reels' },
  content: { ar: 'المحتوى والمقالات والتمارين', en: 'Content & exercises' },
  journal: { ar: 'المذكرات اليومية', en: 'Private journal' },
  subscription: { ar: 'الاشتراكات والباقات', en: 'Subscriptions & plans' },
  profile: { ar: 'الملف الشخصي والإعدادات', en: 'Profile & settings' },
};

const PLATFORM_LABELS = {
  ios: { ar: 'آيفون (iOS)', en: 'iOS' },
  android: { ar: 'أندرويد (Android)', en: 'Android' },
  web: { ar: 'الويب (Web)', en: 'Web' },
  other: { ar: 'أخرى', en: 'Other' },
};

const WEEKDAY_NAMES_AR = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const WEEKDAY_NAMES_EN = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

const NOT_TRACKED = [
  { key: 'content_views', ar: 'مشاهدات المقالات والتمارين والفيديوهات', en: 'Article / exercise / video views' }, // secret-scan:allow
  { key: 'screen_path', ar: 'مسار التنقل بين الشاشات (أول شاشة يفتحها المستخدم وترتيب الشاشات)', en: 'Screen-by-screen navigation path' }, // secret-scan:allow
];

/** Accepts Firestore Timestamp, Date, millis or ISO string. */
function toMillis(value) {
  if (value == null) return null;
  if (typeof value === 'number') return Number.isFinite(value) ? value : null;
  if (value instanceof Date) return Number.isNaN(value.getTime()) ? null : value.getTime();
  if (typeof value.toMillis === 'function') return value.toMillis();
  if (typeof value.toDate === 'function') return value.toDate().getTime();
  if (typeof value === 'string') {
    const t = Date.parse(value);
    return Number.isNaN(t) ? null : t;
  }
  return null;
}

const riyadhDayKey = (ms) => new Date(ms + RIYADH_OFFSET_MS).toISOString().slice(0, 10);
const riyadhHour = (ms) => new Date(ms + RIYADH_OFFSET_MS).getUTCHours();
const riyadhWeekday = (ms) => new Date(ms + RIYADH_OFFSET_MS).getUTCDay();

function displayName(u) {
  const full = [u.first_name, u.last_name].filter(Boolean).join(' ').trim();
  return (u.display_name || u.name || full || u.email || 'مستخدم').toString();
}

function isUserPremium(data) {
  if (!data) return false;
  if (data.is_premium === true) return true;
  const status = String(data.subscription_status || '').toLowerCase();
  return status === 'active' || status === 'premium' || status === 'trialing';
}

function hasRealUserName(data) {
  const candidates = [
    data.display_name,
    data.name,
    data.full_name,
    [data.first_name, data.last_name].filter(Boolean).join(' '),
  ];
  return candidates.some((raw) => {
    if (typeof raw !== 'string') return false;
    const t = raw.trim().toLowerCase();
    return t.length > 0 && t !== 'user' && t !== 'مستخدم';
  });
}

function isProfileComplete(data) {
  if (!data) return false;
  const hasName = hasRealUserName(data);
  const phone = String(
    data.phone || data.phone_number || data.whatsapp_number || ''
  ).trim();
  const email = String(data.email || '').trim();
  const hasEmail =
    email.length > 0 &&
    email.toLowerCase() !== 'no email' &&
    email.includes('@');
  if (hasName && phone.length > 0 && hasEmail) return true;
  if (data.has_complete_profile === true) {
    const explicitMissingEmail = 'email' in data && !hasEmail;
    const explicitMissingPhone =
      ('phone' in data || 'phone_number' in data || 'whatsapp_number' in data) &&
      !phone;
    return hasName && !explicitMissingEmail && !explicitMissingPhone;
  }
  return false;
}

function isDemoUserDoc(data) {
  return Boolean(data && data.is_demo === true);
}

/**
 * Matches AdminUsersProvider.isGuestUser & DashboardStats:
 * - auth_provider === 'anonymous'
 * - OR missing/unknown provider with neither email nor phone.
 */
function isGuestUserDoc(data) {
  if (!data) return true;
  const provider = String(data.auth_provider || '').trim().toLowerCase();
  if (provider === 'anonymous') return true;
  const email = String(data.email || '').trim();
  const phone = String(
    data.phone_number || data.phone || data.whatsapp_number || ''
  ).trim();
  const noEmail = !email || email === 'No Email';
  const noPhone = !phone;
  const unknownProvider = !provider || provider === 'unknown';
  return unknownProvider && noEmail && noPhone;
}

function isExcludedBasicUser(data) {
  if (!data) return false;
  if (data.is_deleted === true || data.account_deleted === true) return true;
  return isDemoUserDoc(data) || String(data.auth_provider || '').toLowerCase() === 'anonymous';
}

/**
 * Pure aggregation.
 *
 * @param {object} input
 * @param {Array<{id:string,data:object}>} input.users
 * @param {Array<{section:string,uid:string,at:any,weight?:number,hourly?:boolean}>} input.events
 * @param {Array<{section:string,uid:string,at:any,durationSeconds?:number,platform?:string}>} [input.journeyEvents=[]]
 * @param {number} input.now millis
 * @param {number} [input.windowDays=30]
 * @param {number} [input.topN=10]
 */
function computeUsageInsights({ users, events, journeyEvents = [], now, windowDays = 30, topN = 10 }) {
  const since = now - windowDays * DAY_MS;
  const excludedIds = new Set();
  const realUsers = [];
  for (const u of users) {
    if (isExcludedBasicUser(u.data)) {
      excludedIds.add(u.id);
    } else {
      realUsers.push(u);
    }
  }
  const userById = new Map(realUsers.map((u) => [u.id, u.data || {}]));
  const isPatient = (uid) => userById.has(uid) && (userById.get(uid).role || 'user') === 'user';

  // ── Active users from presence fields ──────────────────────────────────
  const lastSeenById = new Map();
  let active1 = 0;
  let active7 = 0;
  let active30 = 0;
  let newUsers = 0;
  let totalPatients = 0;
  let profileCompletedCount = 0;
  let subscribedCount = 0;

  for (const { id, data } of realUsers) {
    const seen = Math.max(toMillis(data.last_seen) || 0, toMillis(data.last_login) || 0) || null;
    if (seen) lastSeenById.set(id, seen);
    if (seen && seen >= now - DAY_MS) active1++;
    if (seen && seen >= now - 7 * DAY_MS) active7++;
    if (seen && seen >= since) active30++;
    const created = toMillis(data.created_at);
    if (created && created >= since) newUsers++;

    if ((data.role || 'user') === 'user') {
      totalPatients++;
      if (isProfileComplete(data)) profileCompletedCount++;
      if (isUserPremium(data)) subscribedCount++;
    }
  }

  // ── Per-section usage, per-user activity, first feature, peak hours ────
  const section = {};
  for (const key of Object.keys(SECTIONS)) {
    section[key] = {
      events: 0,
      eventsAllTime: 0,
      users: new Set(),
      usersAllTime: new Set(),
      visits: 0,
      totalDurationSeconds: 0,
    };
  }
  const perUser = new Map(); // uid -> { days:Set, bySection:{}, events, totalDurationSeconds, durationBySection:{} }
  const firstEvent = new Map(); // uid -> { at, section }
  const bookedEver = new Set();
  const coreFeatureEver = new Set();

  const hours = new Array(24).fill(0);
  const hourDurations = new Array(24).fill(0);
  const weekdays = new Array(7).fill(0);
  const weekdayDurations = new Array(7).fill(0);
  const seenHourSlots = new Set();
  const seenDaySlots = new Set();

  const ensurePerUser = (uid) => {
    let u = perUser.get(uid);
    if (!u) {
      u = { days: new Set(), bySection: {}, events: 0, totalDurationSeconds: 0, durationBySection: {} };
      perUser.set(uid, u);
    }
    return u;
  };

  for (const ev of events) {
    const s = section[ev.section];
    const at = toMillis(ev.at);
    if (!s || !ev.uid || excludedIds.has(ev.uid) || !at || at > now + DAY_MS) continue;
    const weight = Math.max(1, Number(ev.weight) || 1);

    s.eventsAllTime += weight;
    s.usersAllTime.add(ev.uid);
    if (isPatient(ev.uid)) {
      coreFeatureEver.add(ev.uid);
      if (ev.section === 'bookings') bookedEver.add(ev.uid);
    }
    const first = firstEvent.get(ev.uid);
    if (!first || at < first.at) firstEvent.set(ev.uid, { at, section: ev.section });

    if (at < since) continue;
    s.events += weight;
    s.users.add(ev.uid);

    const u = ensurePerUser(ev.uid);
    u.days.add(riyadhDayKey(at));
    u.bySection[ev.section] = (u.bySection[ev.section] || 0) + weight;
    u.events += weight;

    if (ev.hourly !== false) {
      // One count per user per hour slot / per day, so a few heavy chatters
      // can't dominate the "when are people active" answer.
      const day = riyadhDayKey(at);
      const hr = riyadhHour(at);
      const hourKey = `${ev.uid}|${day}|${hr}`;
      if (!seenHourSlots.has(hourKey)) {
        seenHourSlots.add(hourKey);
        hours[hr]++;
      }
      const dayKey = `${ev.uid}|${day}`;
      if (!seenDaySlots.has(dayKey)) {
        seenDaySlots.add(dayKey);
        weekdays[riyadhWeekday(at)]++;
      }
    }
  }

  // ── Merge screen visits & dwell-time telemetry (user_journey_events) ───
  const platformMap = new Map(); // key -> { visits, users: Set, durationSeconds }
  let totalTrackedSeconds = 0;
  let totalTrackedVisits = 0;

  for (const je of journeyEvents) {
    const s = section[je.section];
    const at = toMillis(je.at);
    if (!s || !je.uid || excludedIds.has(je.uid) || !at || at > now + DAY_MS) continue;
    const durRaw = Number(je.durationSeconds);
    const duration = Number.isFinite(durRaw) ? Math.max(1, Math.min(3600, Math.round(durRaw))) : 0;

    s.usersAllTime.add(je.uid);
    if (at < since) continue;

    s.visits += 1;
    s.totalDurationSeconds += duration;
    s.users.add(je.uid);

    totalTrackedVisits += 1;
    totalTrackedSeconds += duration;

    const u = ensurePerUser(je.uid);
    const day = riyadhDayKey(at);
    u.days.add(day);
    u.totalDurationSeconds += duration;
    u.durationBySection[je.section] = (u.durationBySection[je.section] || 0) + duration;

    const hr = riyadhHour(at);
    const wd = riyadhWeekday(at);
    hourDurations[hr] += duration;
    weekdayDurations[wd] += duration;

    const hourKey = `${je.uid}|${day}|${hr}`;
    if (!seenHourSlots.has(hourKey)) {
      seenHourSlots.add(hourKey);
      hours[hr]++;
    }
    const dayKey = `${je.uid}|${day}`;
    if (!seenDaySlots.has(dayKey)) {
      seenDaySlots.add(dayKey);
      weekdays[wd]++;
    }

    const platKey = PLATFORM_LABELS[je.platform] ? je.platform : 'other';
    let plat = platformMap.get(platKey);
    if (!plat) {
      plat = { visits: 0, users: new Set(), durationSeconds: 0 };
      platformMap.set(platKey, plat);
    }
    plat.visits += 1;
    plat.users.add(je.uid);
    plat.durationSeconds += duration;
  }

  const sections = Object.entries(section)
    .map(([key, s]) => ({
      key,
      labelAr: SECTIONS[key].ar,
      labelEn: SECTIONS[key].en,
      events: s.events,
      uniqueUsers: s.users.size,
      eventsAllTime: s.eventsAllTime,
      uniqueUsersAllTime: s.usersAllTime.size,
      visits: s.visits,
      totalDurationSeconds: s.totalDurationSeconds,
      avgDurationSeconds: s.visits > 0 ? Math.round(s.totalDurationSeconds / s.visits) : 0,
    }))
    .sort((a, b) => b.uniqueUsers - a.uniqueUsers || b.events - a.events || b.totalDurationSeconds - a.totalDurationSeconds);

  // Presence counts as an active day too, so someone who only browses still ranks.
  for (const [uid, seen] of lastSeenById) {
    if (seen < since) continue;
    const u = ensurePerUser(uid);
    u.days.add(riyadhDayKey(seen));
  }

  const patientActivityEntries = [...perUser.entries()].filter(([uid]) => isPatient(uid));

  const topUsers = patientActivityEntries
    .map(([uid, u]) => {
      const data = userById.get(uid);
      const consent = data.ai_privacy_consent;
      const topSec = Object.entries(u.bySection).sort((a, b) => b[1] - a[1])[0]?.[0] ||
        Object.entries(u.durationBySection).sort((a, b) => b[1] - a[1])[0]?.[0] ||
        null;
      return {
        uid,
        name: displayName(data),
        activeDays: u.days.size,
        events: u.events,
        totalDurationSeconds: u.totalDurationSeconds,
        topSectionKey: topSec,
        isPremium: isUserPremium(data),
        hasBooked: bookedEver.has(uid),
        bySection: u.bySection,
        lastSeen: lastSeenById.has(uid) ? new Date(lastSeenById.get(uid)).toISOString() : null,
        aiConsent: consent?.accepted === true && consent.version === AI_PRIVACY_CONSENT_VERSION,
      };
    })
    .sort((a, b) => b.activeDays - a.activeDays || b.events - a.events || b.totalDurationSeconds - a.totalDurationSeconds || (b.lastSeen || '').localeCompare(a.lastSeen || ''))
    .slice(0, topN);

  const firstFeatureCounts = {};
  for (const [uid, { section: key }] of firstEvent) {
    if (!isPatient(uid)) continue;
    firstFeatureCounts[key] = (firstFeatureCounts[key] || 0) + 1;
  }
  const firstFeature = Object.entries(firstFeatureCounts)
    .map(([key, usersCount]) => ({ key, labelAr: SECTIONS[key].ar, labelEn: SECTIONS[key].en, users: usersCount }))
    .sort((a, b) => b.users - a.users);

  const hourlyDistribution = hours.map((count, hour) => ({
    hour,
    count,
    durationSeconds: hourDurations[hour],
  }));

  const weekdayDistribution = weekdays.map((count, day) => ({
    day,
    labelAr: WEEKDAY_NAMES_AR[day],
    labelEn: WEEKDAY_NAMES_EN[day],
    count,
    durationSeconds: weekdayDurations[day],
  }));

  const peakHours = hours
    .map((count, hour) => ({ hour, count }))
    .filter((h) => h.count > 0)
    .sort((a, b) => b.count - a.count)
    .slice(0, 3);

  const busiestWeekdays = weekdays
    .map((count, day) => ({ day, labelAr: WEEKDAY_NAMES_AR[day], count }))
    .filter((d) => d.count > 0)
    .sort((a, b) => b.count - a.count)
    .slice(0, 3);

  const repeatActiveCount = patientActivityEntries.filter(([, u]) => u.days.size >= 3).length;
  const funnel = buildConversionFunnel({
    totalPatients,
    profileCompletedCount,
    coreFeatureEverCount: coreFeatureEver.size,
    repeatActiveCount,
    bookedEverCount: bookedEver.size,
    subscribedCount,
  });

  const segments = buildTargetingSegments({
    users: realUsers,
    perUser,
    lastSeenById,
    bookedEver,
    now,
    totalPatients,
    sectionsMeta: SECTIONS,
    toMillis,
    isUserPremium,
  });

  const { platforms, engagementSummary } = buildPlatformAndEngagement({
    platformMap,
    platformLabels: PLATFORM_LABELS,
    sections,
    journeyEvents,
    since,
    totalTrackedSeconds,
    totalTrackedVisits,
    toMillis,
  });

  const navigationFlow = buildNavigationPaths({
    journeyEvents,
    sectionsMeta: SECTIONS,
    since,
    now,
    toMillis,
  });

  return {
    generatedAt: new Date(now).toISOString(),
    windowDays,
    totals: { users: realUsers.length, active1d: active1, active7d: active7, active30d: active30, newUsers },
    sections,
    topUsers,
    firstFeature,
    peakHours,
    busiestWeekdays,
    hourlyDistribution,
    weekdayDistribution,
    funnel,
    segments,
    platforms,
    engagementSummary,
    navigationFlow,
    timezone: 'Asia/Riyadh',
    notTracked: totalTrackedVisits > 0 ? [] : NOT_TRACKED,
  };
}

/** Reads the existing collections + user_journey_events and flattens them. */
async function loadUsageInsights(db, { now = Date.now(), windowDays = 30, topN = 10 } = {}) {
  const parentUid = (doc) => doc.ref.parent.parent && doc.ref.parent.parent.id;
  const sinceDate = new Date(now - windowDays * DAY_MS);

  const loadJourneyEvents = async () => {
    try {
      let q = db
        .collection('user_journey_events')
        .where('entered_at', '>=', sinceDate)
        .select('uid', 'section', 'duration_seconds', 'entered_at', 'platform');
      if (typeof q.limit === 'function') {
        q = q.limit(10000);
      }
      const snap = await q.get();
      return snap.docs.map((d) => ({
        uid: d.get('uid'),
        section: d.get('section'),
        durationSeconds: d.get('duration_seconds'),
        at: d.get('entered_at'),
        platform: d.get('platform') || 'other',
      }));
    } catch (err) {
      console.warn('[usageInsights] Could not read user_journey_events:', err.message);
      return [];
    }
  };

  // Private journal text stays 100% locally encrypted on-device; aggregate
  // privacy-safe journal check-in / visit flags from monthly_challenge_logs.
  const loadJournalChallengeVisits = async () => {
    try {
      const snap = await db
        .collectionGroup('monthly_challenge_logs')
        .select('journal_visited', 'completed_at', 'updated_at')
        .get();
      const out = [];
      for (const d of snap.docs) {
        if (d.get('journal_visited') === true) {
          out.push({
            section: 'journal',
            uid: parentUid(d),
            at: d.get('completed_at') || d.get('updated_at'),
          });
        }
      }
      return out;
    } catch (err) {
      console.warn('[usageInsights] Could not read monthly_challenge_logs for journal visits:', err.message);
      return [];
    }
  };

  const [
    usersSnap,
    moodSnap,
    challengeSnap,
    testSnap,
    aiSnap,
    bookingSnap,
    therapistSnap,
    postSnap,
    messageSnap,
    journeyEvents,
    journalChallengeEvents,
  ] = await Promise.all([
    db
      .collection('users')
      .select(
        'created_at',
        'last_seen',
        'last_login',
        'role',
        'auth_provider',
        'is_demo',
        'display_name',
        'name',
        'first_name',
        'last_name',
        'email',
        'phone',
        'phone_number',
        'has_complete_profile',
        'is_premium',
        'subscription_status',
        'ai_privacy_consent'
      )
      .get(),
    db.collectionGroup('mood_entries').select('date').get(),
    db.collectionGroup('challenge_completions').select('completed_at').get(),
    db.collectionGroup('test_results').select('created_at').get(),
    db.collection('ai_chats').select('user_id', 'created_at', 'updated_at', 'message_count').get(),
    db.collection('bookings').select('client_id', 'created_at').get(),
    db.collection('therapist_chats').select('user_id').get(),
    db.collection('posts').select('author_id', 'created_at').get(),
    // Support + therapist chat messages. Only messages the user wrote count:
    // support threads also hold admin broadcasts and welcome messages.
    db.collectionGroup('messages').select('sender_id', 'timestamp').get(),
    loadJourneyEvents(),
    loadJournalChallengeVisits(),
  ]);

  const includedUsers = [];
  const excludedUserIds = new Set();
  for (const d of usersSnap.docs) {
    const data = d.data();
    if (isDemoUserDoc(data) || isGuestUserDoc(data)) {
      excludedUserIds.add(d.id);
    } else {
      includedUsers.push({ id: d.id, data });
    }
  }

  const events = [];
  moodSnap.docs.forEach((d) => events.push({ section: 'mood', uid: parentUid(d), at: d.get('date') }));
  challengeSnap.docs.forEach((d) => events.push({ section: 'challenges', uid: parentUid(d), at: d.get('completed_at') }));
  testSnap.docs.forEach((d) => events.push({ section: 'tests', uid: parentUid(d), at: d.get('created_at') }));
  journalChallengeEvents.forEach((ev) => events.push(ev));
  aiSnap.docs.forEach((d) => {
    const uid = d.get('user_id');
    events.push({ section: 'aiChat', uid, at: d.get('created_at') });
    // Thread-level activity: latest message time, weighted by message count.
    const updated = d.get('updated_at');
    if (toMillis(updated) !== toMillis(d.get('created_at'))) {
      events.push({
        section: 'aiChat',
        uid,
        at: updated,
        weight: Math.max(0, (Number(d.get('message_count')) || 1) - 1),
        hourly: false,
      });
    }
  });
  bookingSnap.docs.forEach((d) => events.push({ section: 'bookings', uid: d.get('client_id'), at: d.get('created_at') }));
  postSnap.docs.forEach((d) => events.push({ section: 'community', uid: d.get('author_id'), at: d.get('created_at') }));

  const therapistChatUser = new Map(therapistSnap.docs.map((d) => [d.id, d.get('user_id')]));
  messageSnap.docs.forEach((d) => {
    const chat = d.ref.parent.parent;
    if (!chat) return;
    const sender = d.get('sender_id');
    if (chat.parent.id === 'support_chats' && sender === chat.id) {
      events.push({ section: 'support', uid: sender, at: d.get('timestamp') });
    } else if (chat.parent.id === 'therapist_chats' && sender && sender === therapistChatUser.get(chat.id)) {
      events.push({ section: 'therapistChat', uid: sender, at: d.get('timestamp') });
    }
  });

  const filteredEvents = events.filter((ev) => !excludedUserIds.has(ev.uid));
  const filteredJourneyEvents = journeyEvents.filter((je) => !excludedUserIds.has(je.uid));

  return computeUsageInsights({
    users: includedUsers,
    events: filteredEvents,
    journeyEvents: filteredJourneyEvents,
    now,
    windowDays,
    topN,
  });
}

const USAGE_INSIGHTS_CACHE_TTL_MS = 15 * 60 * 1000;

/**
 * Returns cached usage insights from `admin_cache/usage_insights_${windowDays}`
 * within 15m TTL unless `forceRefresh === true`, otherwise recomputes via
 * `loadUsageInsights` and updates the cache.
 */
async function getCachedUsageInsights(
  db,
  {
    now = Date.now(),
    windowDays = 30,
    topN = 10,
    forceRefresh = false,
    ttlMs = USAGE_INSIGHTS_CACHE_TTL_MS,
    loader = loadUsageInsights,
  } = {}
) {
  const cacheDocId = `usage_insights_${windowDays}`;
  const cacheRef = db.collection('admin_cache').doc(cacheDocId);

  if (!forceRefresh) {
    try {
      const snap = await cacheRef.get();
      if (snap && snap.exists) {
        const data = snap.data() || {};
        const generatedAtMs =
          typeof data.generatedAtMs === 'number'
            ? data.generatedAtMs
            : toMillis(data.generatedAt);
        const topNMatches = data.topN == null || data.topN === topN;
        if (
          generatedAtMs != null &&
          now - generatedAtMs < ttlMs &&
          topNMatches &&
          data.payload &&
          typeof data.payload === 'object'
        ) {
          return {
            ...data.payload,
            generatedAt: data.generatedAt || new Date(generatedAtMs).toISOString(),
            cached: true,
          };
        }
      }
    } catch (err) {
      console.warn('[usageInsights] cache read failed:', err.message);
    }
  }

  const result = await loader(db, { now, windowDays, topN });
  const generatedAt = new Date(now).toISOString();

  try {
    await cacheRef.set({
      payload: result,
      windowDays,
      topN,
      generatedAt,
      generatedAtMs: now,
    });
  } catch (err) {
    console.warn('[usageInsights] cache write failed:', err.message);
  }

  return {
    ...result,
    generatedAt,
    cached: false,
  };
}

module.exports = {
  computeUsageInsights,
  loadUsageInsights,
  getCachedUsageInsights,
  USAGE_INSIGHTS_CACHE_TTL_MS,
  toMillis,
  isDemoUserDoc,
  isGuestUserDoc,
  SECTIONS,
  NOT_TRACKED,
};
