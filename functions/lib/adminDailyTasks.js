'use strict';

const admin = require('firebase-admin');
const functions = require('firebase-functions');
const { isDemoOrGuestUser, isIncompleteProfileUser } = require('./adminNotifications');

const ADMIN_DAILY_TASKS_COLLECTION = 'admin_daily_tasks';
const RIYADH_OFFSET_MS = 3 * 60 * 60 * 1000; // Asia/Riyadh = UTC+3 (no DST)
const MAX_INDIVIDUAL_COIN_TASKS = 5;
const UPCOMING_CALENDAR_LOOKAHEAD_DAYS = 3;

const SUPER_ADMIN_EMAILS = new Set([
  'mbardouni44@gmail.com',
  'sanadpsy@gmail.com',
]);
const SUPER_ADMIN_UIDS = new Set([
  'LUAqWpsZf8S8Qf020gaWB9wRSD82',
  '45VN8ZuxncaU65FIjx4PN6YSGP02',
]);

/**
 * Formats a Date into YYYY-MM-DD in Asia/Riyadh (UTC+3).
 */
function getRiyadhDateKey(now = new Date()) {
  const shifted = new Date(now.getTime() + RIYADH_OFFSET_MS);
  const y = String(shifted.getUTCFullYear()).padStart(4, '0');
  const m = String(shifted.getUTCMonth() + 1).padStart(2, '0');
  const d = String(shifted.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

/**
 * Returns YYYY-MM-DD keys for today + (days - 1) upcoming days in Asia/Riyadh.
 */
function getUpcomingRiyadhDateKeys(now = new Date(), days = UPCOMING_CALENDAR_LOOKAHEAD_DAYS) {
  const keys = [];
  for (let i = 0; i < days; i++) {
    const dt = new Date(now.getTime() + i * 24 * 60 * 60 * 1000);
    keys.push(getRiyadhDateKey(dt));
  }
  return keys;
}

function toJsDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === 'function') return value.toDate();
  if (typeof value === 'string') {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
  }
  if (typeof value._seconds === 'number') {
    return new Date(value._seconds * 1000);
  }
  return null;
}

function sanitizeIdPart(raw) {
  return String(raw || '')
    .trim()
    .replace(/[^a-zA-Z0-9_-]/g, '_')
    .slice(0, 64);
}

function autoTaskDocId(dateKey, autoKey) {
  return `${dateKey}__auto__${sanitizeIdPart(autoKey)}`;
}

function formatArabicCount(count, singular, dual, plural3to10, plural11Plus) {
  if (count === 1) return singular;
  if (count === 2) return dual;
  if (count >= 3 && count <= 10) return `${count} ${plural3to10}`;
  return `${count} ${plural11Plus}`;
}

function rewardLabelArForThreshold(threshold, fallback) {
  if (fallback && String(fallback).trim()) return String(fallback).trim();
  if (threshold >= 60) return 'جلسة مجانية';
  if (threshold >= 30) return 'خصم 20%';
  return 'خصم 10%';
}

function rewardLabelEnForThreshold(threshold, fallback) {
  if (fallback && String(fallback).trim()) return String(fallback).trim();
  if (threshold >= 60) return 'Free session';
  if (threshold >= 30) return '20% discount';
  return '10% discount';
}

/**
 * Pure builder: turns live Firestore signals into actionable daily task specs.
 * Zero-noise rule: categories with count === 0 produce NO task.
 */
function buildDailyTaskSpecs(signals, dateKey) {
  const s = signals || {};
  const specs = [];
  let order = 0;

  const pushSpec = (spec) => {
    specs.push({
      id: autoTaskDocId(dateKey, spec.autoKey),
      auto_key: spec.autoKey,
      source: 'auto',
      date_key: dateKey,
      order: order++,
      category: spec.category,
      priority: spec.priority || 'normal',
      title: spec.titleAr,
      title_ar: spec.titleAr,
      title_en: spec.titleEn,
      subtitle_ar: spec.subtitleAr || '',
      subtitle_en: spec.subtitleEn || '',
      route: spec.route,
      count: spec.count,
      entity_id: spec.entityId || null,
    });
  };

  // 1. Critical Crisis & Risk Alerts (clinical + Musaid Sanad)
  const riskAlerts = Array.isArray(s.riskAlerts) ? s.riskAlerts : [];
  const musaidRiskAlerts = Array.isArray(s.musaidRiskAlerts) ? s.musaidRiskAlerts : [];
  const totalRiskCount = riskAlerts.length + musaidRiskAlerts.length;
  if (totalRiskCount > 0) {
    const first = riskAlerts[0] || musaidRiskAlerts[0];
    const firstName = first && first.userName ? String(first.userName).trim() : '';
    const arCount = formatArabicCount(
      totalRiskCount,
      'تنبيه خطر واحد عاجل',
      'تنبيها خطر عاجلان',
      'تنبيهات خطر عاجلة',
      'تنبيه خطر عاجل'
    );
    const nameSuffixAr = firstName ? (totalRiskCount === 1 ? `: ${firstName}` : ` (أبرزها: ${firstName})`) : '';
    const nameSuffixEn = firstName ? (totalRiskCount === 1 ? `: ${firstName}` : ` (incl. ${firstName})`) : '';
    pushSpec({
      autoKey: 'risk_alerts',
      category: 'risk',
      priority: 'critical',
      titleAr: `مراجعة ${arCount}${nameSuffixAr}`,
      titleEn: `Review ${totalRiskCount} urgent risk ${totalRiskCount === 1 ? 'alert' : 'alerts'}${nameSuffixEn}`,
      subtitleAr: `${riskAlerts.length} تنبيه أزمات • ${musaidRiskAlerts.length} تنبيه مساعد سند`,
      subtitleEn: `${riskAlerts.length} crisis alerts • ${musaidRiskAlerts.length} Musaid alerts`,
      route: riskAlerts.length > 0 ? '/admin/crisis-alerts' : '/admin/musaid-sanad',
      count: totalRiskCount,
      entityId: first && first.userId ? first.userId : null,
    });
  }

  // 2. Gold Coin Milestone Alerts (15 / 30 / 60 coins) — individual named items
  const coinAlerts = Array.isArray(s.coinMilestoneAlerts) ? s.coinMilestoneAlerts : [];
  const visibleCoins = coinAlerts.slice(0, MAX_INDIVIDUAL_COIN_TASKS);
  for (const alert of visibleCoins) {
    const uid = String(alert.uid || '').trim();
    if (!uid) continue;
    const threshold = Number(alert.threshold || 15);
    const coins = Number(alert.coins || threshold);
    const userName = String(alert.userName || 'مستخدم').trim();
    const rewardAr = rewardLabelArForThreshold(threshold, alert.rewardLabelAr);
    const rewardEn = rewardLabelEnForThreshold(threshold, alert.rewardLabelEn);
    pushSpec({
      autoKey: `coin_${uid}_${threshold}`,
      category: 'coin_milestone',
      priority: threshold >= 60 ? 'high' : 'normal',
      titleAr: `مستخدم بلغ ${threshold} عملة: ${userName} — يستحق ${rewardAr}`,
      titleEn: `User reached ${threshold} coins: ${userName} — eligible for ${rewardEn}`,
      subtitleAr: `الرصيد الحالي: ${coins} عملة ذهبية • اضغط لفتح الملف`,
      subtitleEn: `Current balance: ${coins} gold coins • tap to open profile`,
      route: alert.route || `/admin/users/${uid}`,
      count: 1,
      entityId: uid,
    });
  }
  if (coinAlerts.length > MAX_INDIVIDUAL_COIN_TASKS) {
    const extraCount = coinAlerts.length - MAX_INDIVIDUAL_COIN_TASKS;
    pushSpec({
      autoKey: 'coin_milestones_overflow',
      category: 'coin_milestone',
      priority: 'normal',
      titleAr: `متابعة ${extraCount} مستخدمين إضافيين بلغوا حد استحقاق العملات الذهبية`,
      titleEn: `Follow up ${extraCount} more users who reached gold coin milestones`,
      subtitleAr: `إجمالي التنبيهات غير المعالجة: ${coinAlerts.length}`,
      subtitleEn: `Total unacknowledged alerts: ${coinAlerts.length}`,
      route: '/admin/users',
      count: extraCount,
    });
  }

  // 3. Unread Support Chats
  const unreadChats = Array.isArray(s.unreadSupportChats) ? s.unreadSupportChats : [];
  if (unreadChats.length > 0) {
    const first = unreadChats[0];
    const firstName = first && first.userName ? String(first.userName).trim() : '';
    const arCount = formatArabicCount(
      unreadChats.length,
      'محادثة دعم واحدة بلا رد',
      'محادثتا دعم بلا رد',
      'محادثات دعم بلا رد',
      'محادثة دعم بلا رد'
    );
    const suffixAr = unreadChats.length === 1 && firstName ? `: ${firstName}` : '';
    const suffixEn = unreadChats.length === 1 && firstName ? `: ${firstName}` : '';
    pushSpec({
      autoKey: 'support_chats',
      category: 'support',
      priority: 'high',
      titleAr: `الرد على ${arCount}${suffixAr}`,
      titleEn: `Reply to ${unreadChats.length} unread support ${unreadChats.length === 1 ? 'chat' : 'chats'}${suffixEn}`,
      subtitleAr: 'رسائل عملاء بانتظار رد الإدارة',
      subtitleEn: 'Client messages awaiting admin reply',
      route: unreadChats.length === 1 && first && first.userId
        ? `/admin/chat/detail/${first.userId}`
        : '/admin/chat',
      count: unreadChats.length,
      entityId: unreadChats.length === 1 && first ? first.userId : null,
    });
  }

  // 4. Incomplete Profiles Escalated (>= 4 reminders without completion)
  const escalatedProfiles = Array.isArray(s.escalatedIncompleteProfiles)
    ? s.escalatedIncompleteProfiles
    : [];
  if (escalatedProfiles.length > 0) {
    const names = escalatedProfiles
      .slice(0, 2)
      .map((u) => String(u.displayName || u.email || u.uid || '').trim())
      .filter(Boolean);
    const namesAr = names.length > 0 ? `: ${names.join('، ')}${escalatedProfiles.length > 2 ? '…' : ''}` : '';
    const namesEn = names.length > 0 ? `: ${names.join(', ')}${escalatedProfiles.length > 2 ? '…' : ''}` : '';
    const arCount = formatArabicCount(
      escalatedProfiles.length,
      'مستخدم واحد',
      'مستخدمان',
      'مستخدمين',
      'مستخدماً'
    );
    pushSpec({
      autoKey: 'incomplete_4x',
      category: 'incomplete_profiles',
      priority: 'high',
      titleAr: `${arCount} بلغ 4 تذكيرات دون إكمال الملف${namesAr}`,
      titleEn: `${escalatedProfiles.length} ${escalatedProfiles.length === 1 ? 'user' : 'users'} reached 4+ reminders without completing profile${namesEn}`,
      subtitleAr: 'يحتاجون مراجعة أو حذفاً يدوياً من لوحة صحة التسجيل',
      subtitleEn: 'Ready for manual review or cleanup in Signup Health',
      route: escalatedProfiles.length === 1 && escalatedProfiles[0].uid
        ? `/admin/users/${escalatedProfiles[0].uid}`
        : '/admin/signup-health',
      count: escalatedProfiles.length,
      entityId: escalatedProfiles.length === 1 ? escalatedProfiles[0].uid : null,
    });
  }

  // 5. General Incomplete Profiles needing follow-up
  const incompleteProfilesCount = Number(s.incompleteProfilesCount || 0);
  if (incompleteProfilesCount > 0) {
    const arCount = formatArabicCount(
      incompleteProfilesCount,
      'ملف واحد غير مكتمل',
      'ملفان غير مكتملين',
      'ملفات غير مكتملة',
      'ملفاً غير مكتمل'
    );
    pushSpec({
      autoKey: 'incomplete_profiles',
      category: 'incomplete_profiles',
      priority: 'normal',
      titleAr: `متابعة ${arCount} (ناقص الاسم أو البريد أو الهاتف)`,
      titleEn: `Follow up on ${incompleteProfilesCount} incomplete ${incompleteProfilesCount === 1 ? 'profile' : 'profiles'}`,
      subtitleAr: 'افتح صحة التسجيل لمراجعة الحقول الناقصة وإرسال التذكيرات',
      subtitleEn: 'Open Signup Health to review missing fields and send reminders',
      route: '/admin/signup-health',
      count: incompleteProfilesCount,
    });
  }

  // 6. Pending Bank Transfer / Payment Verifications
  const pendingVerificationsCount = Number(s.pendingVerificationsCount || 0);
  if (pendingVerificationsCount > 0) {
    const arCount = formatArabicCount(
      pendingVerificationsCount,
      'طلب تحقق دفع واحد',
      'طلبا تحقق دفع',
      'طلبات تحقق دفع',
      'طلب تحقق دفع'
    );
    pushSpec({
      autoKey: 'payment_verifications',
      category: 'billing',
      priority: 'high',
      titleAr: `مراجعة ${arCount} بانتظار الاعتماد`,
      titleEn: `Verify ${pendingVerificationsCount} pending payment ${pendingVerificationsCount === 1 ? 'submission' : 'submissions'}`,
      subtitleAr: 'تحويلات بنكية وإيصالات دفع بانتظار المراجعة',
      subtitleEn: 'Bank transfers and payment proofs awaiting approval',
      route: '/admin/verifications',
      count: pendingVerificationsCount,
    });
  }

  // 7. Pending Bookings
  const pendingBookingsCount = Number(s.pendingBookingsCount || 0);
  if (pendingBookingsCount > 0) {
    const arCount = formatArabicCount(
      pendingBookingsCount,
      'حجز واحد معلق',
      'حجزان معلقان',
      'حجوزات معلقة',
      'حجزاً معلقاً'
    );
    pushSpec({
      autoKey: 'bookings_pending',
      category: 'bookings',
      priority: 'normal',
      titleAr: `متابعة ${arCount} بانتظار التأكيد`,
      titleEn: `Review ${pendingBookingsCount} pending ${pendingBookingsCount === 1 ? 'booking' : 'bookings'}`,
      subtitleAr: 'مراجعة حالة الحجوزات الجديدة مع الأخصائيين',
      subtitleEn: 'Review new booking requests with therapists',
      route: '/admin/bookings',
      count: pendingBookingsCount,
    });
  }

  // 8. Pending Therapist Approvals
  const pendingTherapistsCount = Number(s.pendingTherapistsCount || 0);
  if (pendingTherapistsCount > 0) {
    const arCount = formatArabicCount(
      pendingTherapistsCount,
      'طلب انضمام أخصائي واحد',
      'طلبا انضمام أخصائيين',
      'طلبات انضمام أخصائيين',
      'طلب انضمام أخصائي'
    );
    pushSpec({
      autoKey: 'therapists_pending',
      category: 'therapists',
      priority: 'normal',
      titleAr: `مراجعة ${arCount} بانتظار الموافقة`,
      titleEn: `Review ${pendingTherapistsCount} pending therapist ${pendingTherapistsCount === 1 ? 'application' : 'applications'}`,
      subtitleAr: 'تحقق من المؤهلات واعتماد حسابات الأخصائيين',
      subtitleEn: 'Verify credentials and approve therapist accounts',
      route: '/admin/therapists',
      count: pendingTherapistsCount,
    });
  }

  // 9. Pending Community Moderation Reports
  const pendingCommunityReportsCount = Number(s.pendingCommunityReportsCount || 0);
  if (pendingCommunityReportsCount > 0) {
    const arCount = formatArabicCount(
      pendingCommunityReportsCount,
      'بلاغ مجتمع واحد',
      'بلاغا مجتمع',
      'بلاغات مجتمع',
      'بلاغ مجتمع'
    );
    pushSpec({
      autoKey: 'community_reports',
      category: 'community',
      priority: 'normal',
      titleAr: `مراجعة ${arCount} في المجتمع`,
      titleEn: `Moderate ${pendingCommunityReportsCount} pending community ${pendingCommunityReportsCount === 1 ? 'report' : 'reports'}`,
      subtitleAr: 'محتوى مُبلّغ عنه يحتاج قراراً إدارياً',
      subtitleEn: 'Reported community posts awaiting moderation',
      route: '/admin/community',
      count: pendingCommunityReportsCount,
    });
  }

  // 10. Upcoming 3-day Daily Quote Calendar Gaps
  const missingQuoteDates = Array.isArray(s.missingQuoteDates) ? s.missingQuoteDates : [];
  if (missingQuoteDates.length > 0) {
    const arCount = formatArabicCount(
      missingQuoteDates.length,
      'يوم واحد',
      'يومان',
      'أيام',
      'يوماً'
    );
    pushSpec({
      autoKey: 'calendar_quotes_gap',
      category: 'cms',
      priority: 'normal',
      titleAr: `إضافة اقتباس يومي لـ ${arCount} غير مجدولة (${missingQuoteDates.join('، ')})`,
      titleEn: `Schedule daily quotes for ${missingQuoteDates.length} uncovered ${missingQuoteDates.length === 1 ? 'day' : 'days'} (${missingQuoteDates.join(', ')})`,
      subtitleAr: 'فجوة في تقويم الاقتباسات للأيام الثلاثة القادمة',
      subtitleEn: 'Gap in upcoming 3-day daily quotes schedule',
      route: '/admin/cms/quotes',
      count: missingQuoteDates.length,
    });
  }

  // 11. Upcoming 3-day Daily Challenge Calendar Gaps
  const missingChallengeDates = Array.isArray(s.missingChallengeDates)
    ? s.missingChallengeDates
    : [];
  if (missingChallengeDates.length > 0) {
    const arCount = formatArabicCount(
      missingChallengeDates.length,
      'يوم واحد',
      'يومان',
      'أيام',
      'يوماً'
    );
    pushSpec({
      autoKey: 'calendar_challenges_gap',
      category: 'cms',
      priority: 'normal',
      titleAr: `إضافة تحدٍّ يومي لـ ${arCount} غير مجدولة (${missingChallengeDates.join('، ')})`,
      titleEn: `Schedule daily challenges for ${missingChallengeDates.length} uncovered ${missingChallengeDates.length === 1 ? 'day' : 'days'} (${missingChallengeDates.join(', ')})`,
      subtitleAr: 'فجوة في تقويم التحديات للأيام الثلاثة القادمة',
      subtitleEn: 'Gap in upcoming 3-day daily challenges schedule',
      route: '/admin/cms/challenges',
      count: missingChallengeDates.length,
    });
  }

  return specs;
}

async function safeQuery(promise, fallback) {
  try {
    return await promise;
  } catch (err) {
    console.warn('[adminDailyTasks] Non-fatal signal query error:', err && err.message ? err.message : err);
    return fallback;
  }
}

/**
 * Collects live operational signals from Firestore using bounded queries.
 */
async function collectDailyTaskSignals(db, now = new Date()) {
  const upcomingKeys = getUpcomingRiyadhDateKeys(now, UPCOMING_CALENDAR_LOOKAHEAD_DAYS);

  const [
    coinSnap,
    riskSnap,
    musaidRiskSnap,
    supportSnap,
    usersSnap,
    verificationsSnap,
    bookingsSnap,
    therapistsSnap,
    communityReportsSnap,
    quotesSnap,
    challengesSnap,
  ] = await Promise.all([
    safeQuery(
      db.collection('admin_coin_milestone_alerts').where('acknowledged', '==', false).limit(50).get(),
      { docs: [] }
    ),
    safeQuery(
      db.collection('risk_alerts').where('status', 'in', ['newAlert', 'acknowledged', 'assigned']).limit(50).get(),
      { docs: [] }
    ),
    safeQuery(
      db.collection('musaid_risk_alerts').where('status', '==', 'new').limit(50).get(),
      { docs: [] }
    ),
    safeQuery(
      db.collection('support_chats').where('unread_count_admin', '>', 0).limit(50).get(),
      { docs: [] }
    ),
    safeQuery(db.collection('users').limit(2500).get(), { docs: [] }),
    safeQuery(
      db.collection('payment_verifications').where('status', '==', 'pending').limit(100).get(),
      { docs: [] }
    ),
    safeQuery(
      db.collection('bookings').where('status', '==', 'pending').limit(100).get(),
      { docs: [] }
    ),
    safeQuery(
      db.collection('therapists').where('approval_status', '==', 'pending').limit(100).get(),
      { docs: [] }
    ),
    safeQuery(
      db.collection('community_reports').where('status', '==', 'pending').limit(100).get(),
      { docs: [] }
    ),
    safeQuery(db.collection('daily_quotes').limit(200).get(), { docs: [] }),
    safeQuery(db.collection('daily_challenges').limit(200).get(), { docs: [] }),
  ]);

  const coinMilestoneAlerts = coinSnap.docs
    .map((doc) => {
      const d = doc.data() || {};
      return {
        uid: d.uid || '',
        userName: d.user_name || 'مستخدم',
        coins: Number(d.coins || 0),
        threshold: Number(d.threshold || 15),
        rewardLabelAr: d.reward_label_ar || '',
        rewardLabelEn: d.reward_label_en || '',
        route: d.route || (d.uid ? `/admin/users/${d.uid}` : '/admin/users'),
      };
    })
    .sort((a, b) => b.threshold - a.threshold || b.coins - a.coins);

  const riskAlerts = riskSnap.docs.map((doc) => {
    const d = doc.data() || {};
    return { userId: d.user_id || '', userName: d.user_name || '' };
  });

  const musaidRiskAlerts = musaidRiskSnap.docs.map((doc) => {
    const d = doc.data() || {};
    return { userId: d.user_id || '', userName: d.user_name || '' };
  });

  const unreadSupportChats = supportSnap.docs.map((doc) => {
    const d = doc.data() || {};
    return {
      userId: doc.id,
      userName: d.user_name || d.user_email || '',
      unreadCount: Number(d.unread_count_admin || 0),
    };
  });

  let incompleteProfilesCount = 0;
  const escalatedIncompleteProfiles = [];
  for (const doc of usersSnap.docs) {
    const d = doc.data() || {};
    if (d.is_deleted === true || d.account_deleted === true) continue;
    if (isDemoOrGuestUser(d)) continue;
    if (!isIncompleteProfileUser(d)) continue;
    incompleteProfilesCount++;
    const reminderCount = Number(d.profile_reminder_count || 0);
    if (reminderCount >= 4) {
      escalatedIncompleteProfiles.push({
        uid: doc.id,
        displayName: d.display_name || d.name || d.full_name || d.email || doc.id,
        email: d.email || '',
        reminderCount,
      });
    }
  }

  const coveredQuoteDates = new Set();
  for (const doc of quotesSnap.docs) {
    const d = doc.data() || {};
    if (d.is_active === false) continue;
    if (typeof d.scheduled_date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(d.scheduled_date.trim())) {
      coveredQuoteDates.add(d.scheduled_date.trim());
    }
    const dt = toJsDate(d.publish_date);
    if (dt) coveredQuoteDates.add(getRiyadhDateKey(dt));
  }

  const coveredChallengeDates = new Set();
  for (const doc of challengesSnap.docs) {
    const d = doc.data() || {};
    if (d.is_active === false) continue;
    if (typeof d.scheduled_date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(d.scheduled_date.trim())) {
      coveredChallengeDates.add(d.scheduled_date.trim());
    }
    const dt = toJsDate(d.publish_date);
    if (dt) coveredChallengeDates.add(getRiyadhDateKey(dt));
  }

  const missingQuoteDates = upcomingKeys.filter((k) => !coveredQuoteDates.has(k));
  const missingChallengeDates = upcomingKeys.filter((k) => !coveredChallengeDates.has(k));

  return {
    coinMilestoneAlerts,
    riskAlerts,
    musaidRiskAlerts,
    unreadSupportChats,
    incompleteProfilesCount,
    escalatedIncompleteProfiles,
    pendingVerificationsCount: verificationsSnap.docs.length,
    pendingBookingsCount: bookingsSnap.docs.length,
    pendingTherapistsCount: therapistsSnap.docs.length,
    pendingCommunityReportsCount: communityReportsSnap.docs.length,
    missingQuoteDates,
    missingChallengeDates,
  };
}

/**
 * Reconciles `admin_daily_tasks` for `dateKey` against live signals:
 * - Upserts active auto tasks while preserving admin `done`, `dismissed`, and manual edits.
 * - Removes stale uncompleted auto tasks whose underlying signal dropped to 0.
 * - Never touches manual tasks (`source !== 'auto'`).
 */
async function reconcileAdminDailyTasksForDate(
  db,
  { now = new Date(), dateKey = getRiyadhDateKey(now), generatedBy = 'system' } = {}
) {
  const signals = await collectDailyTaskSignals(db, now);
  const specs = buildDailyTaskSpecs(signals, dateKey);

  const col = db.collection(ADMIN_DAILY_TASKS_COLLECTION);
  const existingSnap = await col.where('date_key', '==', dateKey).get();

  const existingById = new Map();
  for (const doc of existingSnap.docs) {
    existingById.set(doc.id, doc.data() || {});
  }

  const activeAutoIds = new Set(specs.map((s) => s.id));
  const batch = db.batch();
  let upsertedCount = 0;
  let removedCount = 0;
  const serverNow = admin.firestore.FieldValue.serverTimestamp();

  for (const spec of specs) {
    const existing = existingById.get(spec.id);
    if (existing && existing.dismissed === true) {
      // Respect admin's explicit dismissal for today.
      continue;
    }

    const docRef = col.doc(spec.id);
    const payload = {
      source: 'auto',
      auto_key: spec.auto_key,
      date_key: dateKey,
      order: spec.order,
      category: spec.category,
      priority: spec.priority,
      route: spec.route,
      count: spec.count,
      entity_id: spec.entity_id,
      subtitle_ar: spec.subtitle_ar,
      subtitle_en: spec.subtitle_en,
      generated_by: generatedBy,
      generated_at: serverNow,
    };

    if (!existing) {
      payload.title = spec.title;
      payload.title_ar = spec.title_ar;
      payload.title_en = spec.title_en;
      payload.done = false;
      payload.dismissed = false;
      payload.created_by = generatedBy;
      payload.created_at = serverNow;
      batch.set(docRef, payload);
    } else {
      // Preserve admin's manual title edits, done state, and completion metadata.
      if (existing.edited_manually !== true) {
        payload.title = spec.title;
        payload.title_ar = spec.title_ar;
        payload.title_en = spec.title_en;
      }
      batch.set(docRef, payload, { merge: true });
    }
    upsertedCount++;
  }

  for (const doc of existingSnap.docs) {
    const d = doc.data() || {};
    if (d.source === 'auto' && !activeAutoIds.has(doc.id) && d.done !== true) {
      batch.delete(doc.ref);
      removedCount++;
    }
  }

  if (upsertedCount > 0 || removedCount > 0) {
    await batch.commit();
  }

  return {
    dateKey,
    generatedCount: specs.length,
    upsertedCount,
    removedCount,
  };
}

async function requireAdminCaller(db, context) {
  if (!context.auth || !context.auth.uid) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required');
  }
  const token = context.auth.token || {};
  const email = String(token.email || '').toLowerCase();
  let isAdmin =
    token.admin === true ||
    token.owner === true ||
    SUPER_ADMIN_EMAILS.has(email) ||
    SUPER_ADMIN_UIDS.has(context.auth.uid);

  if (!isAdmin) {
    const userDoc = await db.collection('users').doc(context.auth.uid).get();
    const role = userDoc.exists ? userDoc.data().role : null;
    isAdmin = role === 'admin' || role === 'owner';
  }
  if (!isAdmin) {
    throw new functions.https.HttpsError('permission-denied', 'Admin access required');
  }
  return { uid: context.auth.uid, email };
}

/**
 * Scheduled daily refresh at 00:05 Asia/Riyadh.
 */
const generateAdminDailyTasks = functions.pubsub
  .schedule('5 0 * * *')
  .timeZone('Asia/Riyadh')
  .onRun(async () => {
    const db = admin.firestore();
    const result = await reconcileAdminDailyTasksForDate(db, {
      now: new Date(),
      generatedBy: 'scheduled_daily_refresh',
    });
    console.log('[generateAdminDailyTasks] Reconciled:', JSON.stringify(result));
    return result;
  });

/**
 * On-demand admin callable to refresh today's data-driven daily tasks.
 */
const refreshAdminDailyTasks = functions.https.onCall(async (data, context) => {
  const db = admin.firestore();
  const caller = await requireAdminCaller(db, context);
  const dateKey =
    data && typeof data.dateKey === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(data.dateKey.trim())
      ? data.dateKey.trim()
      : getRiyadhDateKey(new Date());

  return reconcileAdminDailyTasksForDate(db, {
    now: new Date(),
    dateKey,
    generatedBy: caller.uid,
  });
});

module.exports = {
  ADMIN_DAILY_TASKS_COLLECTION,
  getRiyadhDateKey,
  getUpcomingRiyadhDateKeys,
  autoTaskDocId,
  buildDailyTaskSpecs,
  collectDailyTaskSignals,
  reconcileAdminDailyTasksForDate,
  generateAdminDailyTasks,
  refreshAdminDailyTasks,
};
