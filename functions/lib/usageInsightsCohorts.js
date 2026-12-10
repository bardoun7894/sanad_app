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

const SESSION_GAP_MS = 30 * 60 * 1000;

/**
 * Reconstructs user sessions (30-min inactivity gap, collapsing consecutive
 * duplicate screens) from `user_journey_events` and computes:
 * - sessionStats (total sessions, avg duration, avg screens/session)
 * - firstAfterEntry (first section entered after home, or entry screen)
 * - transitions (top consecutive From -> To section pairs)
 * - commonPaths (top multi-step navigation sequences, up to 4 stops)
 */
function buildNavigationPaths({
  journeyEvents = [],
  sectionsMeta = {},
  since,
  now,
  toMillis,
}) {
  const byUser = new Map();
  for (const je of journeyEvents) {
    if (!je || !je.uid || !sectionsMeta[je.section]) continue;
    const at = toMillis(je.at);
    if (!at || at < since || at > now + DAY_MS) continue;
    const durRaw = Number(je.durationSeconds);
    const duration = Number.isFinite(durRaw)
      ? Math.max(1, Math.min(3600, Math.round(durRaw)))
      : 0;
    let list = byUser.get(je.uid);
    if (!list) {
      list = [];
      byUser.set(je.uid, list);
    }
    list.push({ section: je.section, at, duration });
  }

  let totalSessions = 0;
  let totalSessionSeconds = 0;
  let totalSessionScreens = 0;

  const firstMap = new Map();
  const transitionMap = new Map();
  const outgoingTotals = new Map();
  const pathMap = new Map();

  const recordSession = (uid, steps) => {
    if (!steps.length) return;
    totalSessions += 1;
    const sessionDur = steps.reduce((acc, s) => acc + s.duration, 0);
    totalSessionSeconds += sessionDur;
    totalSessionScreens += steps.length;

    const firstTarget =
      steps[0].section === 'home' && steps.length >= 2
        ? steps[1].section
        : steps[0].section;
    let fEntry = firstMap.get(firstTarget);
    if (!fEntry) {
      fEntry = { sessions: 0, users: new Set() };
      firstMap.set(firstTarget, fEntry);
    }
    fEntry.sessions += 1;
    fEntry.users.add(uid);

    for (let i = 0; i < steps.length - 1; i++) {
      const from = steps[i].section;
      const to = steps[i + 1].section;
      outgoingTotals.set(from, (outgoingTotals.get(from) || 0) + 1);
      const pairId = `${from}->${to}`;
      let tr = transitionMap.get(pairId);
      if (!tr) {
        tr = { from, to, count: 0, users: new Set() };
        transitionMap.set(pairId, tr);
      }
      tr.count += 1;
      tr.users.add(uid);
    }

    if (steps.length >= 2) {
      const prefix = steps.slice(0, 4).map((s) => s.section);
      const sig = prefix.join('>');
      let pEntry = pathMap.get(sig);
      if (!pEntry) {
        pEntry = { steps: prefix, sessions: 0, users: new Set(), totalDuration: 0 };
        pathMap.set(sig, pEntry);
      }
      pEntry.sessions += 1;
      pEntry.users.add(uid);
      pEntry.totalDuration += sessionDur;
    }
  };

  for (const [uid, list] of byUser.entries()) {
    list.sort((a, b) => a.at - b.at);
    let currentSteps = [];
    let prevEndMs = null;

    for (const ev of list) {
      if (prevEndMs !== null && ev.at - prevEndMs > SESSION_GAP_MS) {
        recordSession(uid, currentSteps);
        currentSteps = [];
      }
      const last = currentSteps[currentSteps.length - 1];
      if (last && last.section === ev.section) {
        last.duration += ev.duration;
      } else {
        currentSteps.push({ section: ev.section, duration: ev.duration });
      }
      prevEndMs = Math.max(ev.at, ev.at + ev.duration * 1000);
    }
    recordSession(uid, currentSteps);
  }

  const labelAr = (sec) => sectionsMeta[sec]?.ar || sec;
  const labelEn = (sec) => sectionsMeta[sec]?.en || sec;

  const firstAfterEntry = [...firstMap.entries()]
    .map(([sec, f]) => ({
      section: sec,
      labelAr: labelAr(sec),
      labelEn: labelEn(sec),
      sessions: f.sessions,
      uniqueUsers: f.users.size,
      sharePct: pct(f.sessions, totalSessions),
    }))
    .sort((a, b) => b.sessions - a.sessions || b.uniqueUsers - a.uniqueUsers)
    .slice(0, 8);

  const transitions = [...transitionMap.values()]
    .map((tr) => ({
      from: tr.from,
      to: tr.to,
      fromAr: labelAr(tr.from),
      fromEn: labelEn(tr.from),
      toAr: labelAr(tr.to),
      toEn: labelEn(tr.to),
      count: tr.count,
      uniqueUsers: tr.users.size,
      pctFromSource: pct(tr.count, outgoingTotals.get(tr.from) || 0),
    }))
    .sort((a, b) => b.count - a.count || b.uniqueUsers - a.uniqueUsers)
    .slice(0, 15);

  const commonPaths = [...pathMap.values()]
    .map((p) => ({
      steps: p.steps,
      stepsAr: p.steps.map(labelAr),
      stepsEn: p.steps.map(labelEn),
      sessions: p.sessions,
      uniqueUsers: p.users.size,
      avgDurationSeconds: p.sessions > 0 ? Math.round(p.totalDuration / p.sessions) : 0,
    }))
    .sort((a, b) => b.sessions - a.sessions || b.uniqueUsers - a.uniqueUsers)
    .slice(0, 12);

  return {
    sessionStats: {
      totalSessions,
      avgSessionDurationSeconds:
        totalSessions > 0 ? Math.round(totalSessionSeconds / totalSessions) : 0,
      avgScreensPerSession:
        totalSessions > 0 ? Math.round((totalSessionScreens / totalSessions) * 10) / 10 : 0,
    },
    firstAfterEntry,
    transitions,
    commonPaths,
  };
}

module.exports = {
  buildConversionFunnel,
  buildTargetingSegments,
  buildPlatformAndEngagement,
  buildNavigationPaths,
};
