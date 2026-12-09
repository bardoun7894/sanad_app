'use strict';

/**
 * Cohort, conversion funnel, customer targeting segments, platform breakdown,
 * and engagement summary builders for User Journey analytics.
 */

const DAY_MS = 24 * 60 * 60 * 1000;

function pct(part, total) {
  if (!total || total <= 0) return 0;
  return Math.round((part / total) * 1000) / 10;
}

function buildConversionFunnel({
  totalPatients,
  profileCompletedCount,
  coreFeatureEverCount,
  repeatActiveCount,
  bookedEverCount,
  subscribedCount,
}) {
  const rawStages = [
    { key: 'registered', labelAr: 'إجمالي المستخدمين المسجلين', labelEn: 'Registered users', count: totalPatients }, // secret-scan:allow
    { key: 'profileCompleted', labelAr: 'أكملوا الملف الشخصي', labelEn: 'Completed profile', count: profileCompletedCount }, // secret-scan:allow
    { key: 'triedCoreFeature', labelAr: 'جرّبوا ميزة أساسية واحدة على الأقل', labelEn: 'Tried a core feature', count: coreFeatureEverCount }, // secret-scan:allow
    { key: 'repeatActive', labelAr: 'نشطون بشكل متكرر (3+ أيام في الفترة)', labelEn: 'Repeat active (3+ days)', count: repeatActiveCount }, // secret-scan:allow
    { key: 'bookedSession', labelAr: 'حجزوا جلسة مع معالج', labelEn: 'Booked a therapy session', count: bookedEverCount }, // secret-scan:allow
    { key: 'subscribed', labelAr: 'مشتركون بالباقة المميزة', labelEn: 'Active premium subscribers', count: subscribedCount }, // secret-scan:allow
  ];

  return rawStages.map((stage, idx) => ({
    ...stage,
    rateFromTotal: pct(stage.count, totalPatients),
    rateFromPrev: idx === 0 ? 100 : pct(stage.count, rawStages[idx - 1].count),
  }));
}

function buildTargetingSegments({
  users,
  perUser,
  lastSeenById,
  bookedEver,
  now,
  totalPatients,
  sectionsMeta,
  toMillis,
  isUserPremium,
}) {
  const buckets = {
    highIntentUnbooked: {
      labelAr: 'مهتمون بحجز جلسة ولم يحجزوا بعد',
      labelEn: 'High-intent unbooked users',
      descriptionAr: 'مستخدمون نشطون جداً في المزاج أو الاختبارات أو الذكاء الاصطناعي أو تصفح المعالجين دون حجز جلسة — فرصة مثالية لعرض استشارة أولى.',
      descriptionEn: 'Active in mood, tests, AI chat, or therapist browsing without a booking — prime targets for first-session offers.',
      count: 0,
      sectionHits: {},
    },
    frequentAiUsers: {
      labelAr: 'مستخدمو الذكاء الاصطناعي بكثافة',
      labelEn: 'Frequent AI chat users',
      descriptionAr: 'تفاعلوا 3 مرات أو أكثر مع مساعد سند الذكي خلال الفترة — مناسبون لترقية الباقة أو التحويل لجلسات علاجية.',
      descriptionEn: '3+ AI chat interactions in the window — ideal for premium upgrades or therapist referrals.',
      count: 0,
      sectionHits: {},
    },
    freeEngaged: {
      labelAr: 'نشطون على الباقة المجانية',
      labelEn: 'Engaged free-tier users',
      descriptionAr: 'يتفاعلون داخل التطبيق حالياً ولم يشتركوا بعد — شريحة عالية القيمة لحملات الاشتراك.',
      descriptionEn: 'Actively engaging on the free plan — high-converting audience for subscription campaigns.',
      count: 0,
      sectionHits: {},
    },
    powerUsers: {
      labelAr: 'المستخدمون الأكثر ولاءً (5+ أيام نشاط)',
      labelEn: 'Loyal power users (5+ active days)',
      descriptionAr: 'مواظبون على التطبيق 5 أيام فأكثر — مناسبون لبرامج السفراء والتقييمات والميزات الجديدة.',
      descriptionEn: 'Active 5+ days in the window — great candidates for reviews, referrals, and beta features.',
      count: 0,
      sectionHits: {},
    },
    atRiskInactive: {
      labelAr: 'معرّضون للانقطاع (خاملون 14-60 يوماً)',
      labelEn: 'At-risk inactive (14–60 days)',
      descriptionAr: 'مستخدمون مسجلون لم يظهر لهم نشاط منذ 14 إلى 60 يوماً — يُنصح بإرسال إشعار عودة مخصص.',
      descriptionEn: 'Registered users with no activity for 14–60 days — target with personalized win-back push notifications.',
      count: 0,
      sectionHits: {},
    },
  };

  const recordSections = (bucket, u) => {
    if (!u) return;
    for (const [k, v] of Object.entries(u.bySection)) {
      bucket.sectionHits[k] = (bucket.sectionHits[k] || 0) + v;
    }
    for (const [k, v] of Object.entries(u.durationBySection)) {
      if (v > 0) bucket.sectionHits[k] = (bucket.sectionHits[k] || 0) + 1;
    }
  };

  for (const { id: uid, data } of users) {
    if ((data.role || 'user') !== 'user') continue;
    const u = perUser.get(uid);
    const seen = lastSeenById.get(uid);
    const created = toMillis(data.created_at);
    const premium = isUserPremium(data);
    const hasBooked = bookedEver.has(uid);

    if (u) {
      const intentHits =
        (u.bySection.aiChat || 0) +
        (u.bySection.tests || 0) +
        (u.bySection.mood || 0) +
        (u.durationBySection.therapists ? 2 : 0);
      if (!hasBooked && (intentHits >= 3 || u.days.size >= 2)) {
        buckets.highIntentUnbooked.count++;
        recordSections(buckets.highIntentUnbooked, u);
      }
      if ((u.bySection.aiChat || 0) >= 3) {
        buckets.frequentAiUsers.count++;
        recordSections(buckets.frequentAiUsers, u);
      }
      if (!premium && (u.events >= 2 || u.days.size >= 2)) {
        buckets.freeEngaged.count++;
        recordSections(buckets.freeEngaged, u);
      }
      if (u.days.size >= 5) {
        buckets.powerUsers.count++;
        recordSections(buckets.powerUsers, u);
      }
    }

    const inactiveRef = seen || created;
    if (inactiveRef) {
      const daysSince = (now - inactiveRef) / DAY_MS;
      if (daysSince >= 14 && daysSince <= 60) {
        buckets.atRiskInactive.count++;
      }
    }
  }

  return Object.entries(buckets).map(([key, b]) => ({
    key,
    labelAr: b.labelAr,
    labelEn: b.labelEn,
    descriptionAr: b.descriptionAr,
    descriptionEn: b.descriptionEn,
    count: b.count,
    shareOfUsers: pct(b.count, totalPatients),
    topSections: Object.entries(b.sectionHits)
      .sort((a, b2) => b2[1] - a[1])
      .slice(0, 3)
      .map(([secKey]) => ({
        key: secKey,
        labelAr: sectionsMeta[secKey]?.ar || secKey,
        labelEn: sectionsMeta[secKey]?.en || secKey,
      })),
  }));
}

function buildPlatformAndEngagement({
  platformMap,
  platformLabels,
  sections,
  journeyEvents,
  since,
  totalTrackedSeconds,
  totalTrackedVisits,
  toMillis,
}) {
  const platforms = [...platformMap.entries()]
    .map(([platform, p]) => ({
      platform,
      labelAr: platformLabels[platform]?.ar || platform,
      labelEn: platformLabels[platform]?.en || platform,
      visits: p.visits,
      uniqueUsers: p.users.size,
      durationSeconds: p.durationSeconds,
    }))
    .sort((a, b) => b.visits - a.visits);

  const topTimeSection =
    [...sections]
      .filter((s) => s.totalDurationSeconds > 0)
      .sort((a, b) => b.totalDurationSeconds - a.totalDurationSeconds)[0] || null;

  const trackedUserCount = new Set(
    journeyEvents
      .filter((je) => je.uid && toMillis(je.at) >= since)
      .map((je) => je.uid)
  ).size;

  const engagementSummary = {
    totalTrackedSeconds,
    totalTrackedMinutes: Math.round((totalTrackedSeconds / 60) * 10) / 10,
    totalVisits: totalTrackedVisits,
    trackedUsers: trackedUserCount,
    avgSecondsPerActiveUser:
      trackedUserCount > 0 ? Math.round(totalTrackedSeconds / trackedUserCount) : 0,
    topTimeSectionKey: topTimeSection ? topTimeSection.key : null,
    topTimeSectionAr: topTimeSection ? topTimeSection.labelAr : null,
    topTimeSectionEn: topTimeSection ? topTimeSection.labelEn : null,
    hasScreenTelemetry: totalTrackedVisits > 0,
  };

  return { platforms, engagementSummary };
}

module.exports = {
  buildConversionFunnel,
  buildTargetingSegments,
  buildPlatformAndEngagement,
};
