'use strict';

/**
 * AI Comprehensive User Journey Analysis Report
 *
 * Consumes aggregated User Journey insights (KPIs, 24h entry distribution,
 * busiest weekdays, section visits & dwell time, first-feature onboarding,
 * conversion funnel, customer targeting segments, platforms) and generates
 * an executive-grade bilingual (Arabic/English) markdown report via Gemini.
 *
 * Privacy guarantee: never includes names or emails of users without
 * explicit AI privacy consent (`aiConsent === true`).
 */

const { loadUsageInsights } = require('./usageInsights');
const { resolveAiConfig, classifyAiError } = require('./aiConfig');

function formatDurationHuman(seconds, isAr) {
  const s = Math.max(0, Math.round(Number(seconds) || 0));
  if (s < 60) return isAr ? `${s} ثانية` : `${s}s`;
  const mins = Math.floor(s / 60);
  const rem = s % 60;
  if (mins < 60) {
    return isAr
      ? rem > 0 ? `${mins} د ${rem} ث` : `${mins} دقيقة`
      : rem > 0 ? `${mins}m ${rem}s` : `${mins}m`;
  }
  const hrs = Math.floor(mins / 60);
  const remMins = mins % 60;
  return isAr
    ? `${hrs} ساعة ${remMins} د`
    : `${hrs}h ${remMins}m`;
}

/**
 * Formats aggregated insights into a privacy-safe prompt for Gemini.
 * Never exposes non-consenting user names.
 */
function buildUserJourneyPrompt(insights, locale = 'ar') {
  const isAr = String(locale || 'ar').toLowerCase().startsWith('ar');
  const totals = insights.totals || {};
  const eng = insights.engagementSummary || {};
  const sections = insights.sections || [];
  const hourly = (insights.hourlyDistribution || []).filter((h) => h.count > 0 || h.durationSeconds > 0);
  const weekdays = insights.weekdayDistribution || [];
  const firstFeature = insights.firstFeature || [];
  const funnel = insights.funnel || [];
  const segments = insights.segments || [];
  const platforms = insights.platforms || [];
  const topUsers = insights.topUsers || [];

  const sectionLines = sections.map((s, i) =>
    `${i + 1}. ${s.labelAr} (${s.labelEn}): ${s.uniqueUsers} active users, ${s.events} actions, ` +
    `${s.visits || 0} tracked visits, total dwell ${formatDurationHuman(s.totalDurationSeconds, false)} ` +
    `(avg ${formatDurationHuman(s.avgDurationSeconds, false)}/visit), all-time ${s.uniqueUsersAllTime} users / ${s.eventsAllTime} actions`
  ).join('\n');

  const hourLines = hourly.length > 0
    ? hourly.map((h) => `${String(h.hour).padStart(2, '0')}:00 -> ${h.count} active user-slots, dwell ${formatDurationHuman(h.durationSeconds, false)}`).join(' | ')
    : 'No hourly activity recorded in this window.';

  const weekdayLines = weekdays.map((d) =>
    `${d.labelEn} (${d.labelAr}): ${d.count} active user-days, dwell ${formatDurationHuman(d.durationSeconds, false)}`
  ).join(' | ');

  const funnelLines = funnel.map((f, i) =>
    `${i + 1}. ${f.labelEn} (${f.labelAr}): ${f.count} users (${f.rateFromTotal}% of total, ${f.rateFromPrev}% from previous stage)`
  ).join('\n');

  const segmentLines = segments.map((seg) => {
    const topSecs = (seg.topSections || []).map((t) => t.labelEn).join(', ') || 'N/A';
    return `- ${seg.labelEn} (${seg.labelAr}): ${seg.count} users (${seg.shareOfUsers}% of patients) | Top interests: ${topSecs}`;
  }).join('\n');

  const firstLines = firstFeature.length > 0
    ? firstFeature.map((f) => `${f.labelEn}: ${f.users}`).join(', ')
    : 'No first-feature data yet.';

  const platformLines = platforms.length > 0
    ? platforms.map((p) => `${p.labelEn}: ${p.uniqueUsers} users, ${p.visits} visits, ${formatDurationHuman(p.durationSeconds, false)}`).join(' | ')
    : 'No platform screen telemetry yet.';

  const nav = insights.navigationFlow || {};
  const sess = nav.sessionStats || {};
  const firstAfterLines = (nav.firstAfterEntry || []).slice(0, 5).map(
    (f) => `${f.labelEn}: ${f.sessions} sessions (${f.sharePct}%)`
  ).join(' | ');
  const pathLines = (nav.commonPaths || []).slice(0, 6).map(
    (p, i) => `${i + 1}. ${(p.stepsEn || p.steps || []).join(' -> ')}: ${p.sessions} sessions, ${p.uniqueUsers} users, avg ${formatDurationHuman(p.avgDurationSeconds, false)}`
  ).join('\n');
  const transLines = (nav.transitions || []).slice(0, 8).map(
    (tr) => `- ${tr.fromEn} -> ${tr.toEn}: ${tr.count}x (${tr.pctFromSource}% of exits from ${tr.fromEn}, ${tr.uniqueUsers} users)`
  ).join('\n');

  // Strictly anonymized / cohort summary of top active users — never send non-consenting PII.
  const topUserLines = topUsers.slice(0, 10).map((u, i) => {
    const label = u.aiConsent === true ? `Consenting User (${u.name})` : `Anonymous User #${i + 1}`;
    return `${i + 1}. ${label}: ${u.activeDays} active days, ${u.events} actions, dwell ${formatDurationHuman(u.totalDurationSeconds, false)}, premium=${Boolean(u.isPremium)}, booked=${Boolean(u.hasBooked)}`;
  }).join('\n');

  const outputInstruction = isAr
    ? `اكتب تقريراً استراتيجياً شاملاً باللغة العربية الفصحى المهنية الواضحة لإدارة تطبيق "سند" (تطبيق صحة نفسية واستشارات).
يجب أن يغطي التقرير جميع الحقول أعلاه بدقة وبالأرقام الحقيقية دون اختلاق أي رقم غير موجود، وبالتنسيق التالي حرفياً:
## 1. الملخص التنفيذي والصحة العامة للتطبيق
## 2. تحليل أوقات الدخول والذروة (متى نرسل الإشعارات والحملات؟)
## 3. تركّز الزيارات، مسارات التنقل، والوقت المنقضي في الأقسام
## 4. رحلة المستخدم الجديد وقمع التحويل (أين يتسرب المستخدمون؟)
## 5. شرائح العملاء واستراتيجية الاستهداف التسويقي والخدمي
## 6. خطة عمل تنفيذية ذات أولوية للـ 30 يوماً القادمة (توصيات عملية محددة)`
    : `Write a comprehensive, executive-grade strategic report in clear professional English for the leadership of "Sanad" (a mental health & therapy app).
Cover every data section above using exact numbers without inventing any metric, using these exact headings:
## 1. Executive Summary & Overall App Health
## 2. Peak Entry Times & Notification Scheduling Strategy
## 3. Section Visits, Navigation Paths & Dwell Time Analysis
## 4. Onboarding First-Feature & Conversion Funnel Drop-Offs
## 5. Customer Segments & Service Targeting Strategy
## 6. Prioritized 30-Day Action Plan (Concrete Recommendations)`;

  return `You are a Senior Product Analytics & Growth Strategist reviewing real user-journey telemetry for Sanad Therapy (timezone: Asia/Riyadh, window: last ${insights.windowDays || 30} days).

=== DATA SNAPSHOT ===
Totals:
- Total registered accounts: ${totals.users || 0}
- Active last 24h: ${totals.active1d || 0}
- Active last 7d: ${totals.active7d || 0}
- Active in window (${insights.windowDays || 30}d): ${totals.active30d || 0}
- New users in window: ${totals.newUsers || 0}
- Screen telemetry active: ${Boolean(eng.hasScreenTelemetry)} | Tracked visits: ${eng.totalVisits || 0} | Total tracked dwell: ${formatDurationHuman(eng.totalTrackedSeconds || 0, false)} | Avg dwell/tracked user: ${formatDurationHuman(eng.avgSecondsPerActiveUser || 0, false)}

Sections (visits, actions & time spent):
${sectionLines}

Navigation Paths & Session Flows:
- Sessions: ${sess.totalSessions || 0} | Avg session duration: ${formatDurationHuman(sess.avgSessionDurationSeconds || 0, false)} | Avg screens/session: ${sess.avgScreensPerSession || 0}
- First destination after entry: ${firstAfterLines || 'No session path data yet.'}
- Top multi-step paths:
${pathLines || 'No multi-step paths yet.'}
- Top screen-to-screen transitions:
${transLines || 'No transitions yet.'}

24-Hour Entry Distribution (Asia/Riyadh):
${hourLines}

Weekday Distribution (Asia/Riyadh):
${weekdayLines}

First Feature Tried After Signup:
${firstLines}

Conversion Funnel:
${funnelLines}

Customer Targeting Segments:
${segmentLines}

Platform Breakdown:
${platformLines}

Top Active Users Cohort (privacy-safe):
${topUserLines || 'No active users in window.'}

=== INSTRUCTIONS ===
${outputInstruction}
- Ground every recommendation in the real numbers above.
- If screen dwell-time telemetry has 0 visits so far, note transparently that screen-time collection has just started and focus analysis on recorded actions while explaining what dwell-time will unlock.
- Use clean Markdown ("## ", "### ", "- ", **bold**). No raw JSON or code blocks.`;
}

/**
 * Deterministic fallback report when Gemini API key is unconfigured or unavailable.
 */
function buildFallbackUserJourneyReport(insights, locale = 'ar') {
  const isAr = String(locale || 'ar').toLowerCase().startsWith('ar');
  const t = insights.totals || {};
  const eng = insights.engagementSummary || {};
  const topSections = (insights.sections || []).filter((s) => s.uniqueUsers > 0 || s.events > 0 || s.visits > 0).slice(0, 5);
  const peakHours = insights.peakHours || [];
  const weekdays = insights.busiestWeekdays || [];
  const funnel = insights.funnel || [];
  const segments = insights.segments || [];
  const nav = insights.navigationFlow || {};
  const sess = nav.sessionStats || {};
  const topPaths = (nav.commonPaths || []).slice(0, 3);
  const topTrans = (nav.transitions || []).slice(0, 3);
  const days = insights.windowDays || 30;

  if (isAr) {
    const peakStr = peakHours.length
      ? peakHours.map((h) => `**${String(h.hour).padStart(2, '0')}:00** (${h.count})`).join('، ')
      : 'لا تتوفر بيانات كافية بعد';
    const dayStr = weekdays.length
      ? weekdays.map((d) => `**${d.labelAr}** (${d.count})`).join('، ')
      : 'لا تتوفر بيانات كافية بعد';
    const secLines = topSections.length
      ? topSections.map((s) => `- **${s.labelAr}**: ${s.uniqueUsers} مستخدم، ${s.events} نشاط، ${s.visits || 0} زيارة، متوسط المكوث ${formatDurationHuman(s.avgDurationSeconds, true)}.`).join('\n')
      : '- لا توجد أنشطة مسجلة خلال هذه الفترة.';
    const navLines = sess.totalSessions
      ? [
          `- عدد الجلسات: **${sess.totalSessions}** | متوسط مدة الجلسة: **${formatDurationHuman(sess.avgSessionDurationSeconds, true)}** | متوسط الشاشات/جلسة: **${sess.avgScreensPerSession}**.`,
          ...topPaths.map((p) => `- مسار شائع: **${(p.stepsAr || p.steps).join(' ← ')}** (${p.sessions} جلسة).`),
          ...topTrans.map((tr) => `- انتقال متكرر: **${tr.fromAr} ← ${tr.toAr}** (${tr.count} مرة، ${tr.pctFromSource}%).`),
        ].join('\n')
      : '- لم تتجمع مسارات تنقل كافية بعد؛ ستظهر تلقائياً مع زيارات النسخة المحدّثة.';
    const funnelLines = funnel.map((f) => `- **${f.labelAr}**: ${f.count} مستخدم (${f.rateFromTotal}% من الإجمالي).`).join('\n');
    const segLines = segments.map((s) => `- **${s.labelAr}**: ${s.count} مستخدم (${s.shareOfUsers}%) — ${s.descriptionAr}`).join('\n');

    return `## 1. الملخص التنفيذي والصحة العامة للتطبيق
- إجمالي الحسابات المسجلة: **${t.users || 0}**، منهم **${t.newUsers || 0}** مستخدم جديد خلال آخر **${days}** يوماً.
- النشطون خلال 24 ساعة: **${t.active1d || 0}** | خلال 7 أيام: **${t.active7d || 0}** | خلال الفترة: **${t.active30d || 0}**.
- إجمالي وقت التصفح المتتبع: **${formatDurationHuman(eng.totalTrackedSeconds, true)}** عبر **${eng.totalVisits || 0}** زيارة.

## 2. تحليل أوقات الدخول والذروة (توقيت الرياض)
- ساعات الذروة الأعلى تفاعلاً: ${peakStr}.
- أكثر أيام الأسبوع نشاطاً: ${dayStr}.
- **توصية:** جدولة الإشعارات التذكيرية وحملات العروض قبل ساعات الذروة بـ 30–60 دقيقة لرفع معدل الفتح.

## 3. تركّز الزيارات، مسارات التنقل، والوقت المنقضي في الأقسام
${secLines}
### مسارات التنقل داخل الجلسة
${navLines}

## 4. قمع التحويل ورحلة المستخدم
${funnelLines}

## 5. شرائح العملاء للاستهداف
${segLines}

## 6. خطة عمل مقترحة للـ 30 يوماً القادمة
- استهداف شريحة **المهتمين غير الحاجزين** بإشعار يحتوي على رابط مباشر للحجز أو عرض الجلسة الأولى.
- إطلاق حملة استعادة للمستخدمين **المعرضين للانقطاع (14–60 يوماً)** برسالة دعم دافئة ورابط سريع للتطبيق.
- تعزيز الأقسام الأعلى جذباً وتسهيل الوصول إليها من الشاشة الرئيسية.`;
  }

  const peakStr = peakHours.length
    ? peakHours.map((h) => `**${String(h.hour).padStart(2, '0')}:00** (${h.count})`).join(', ')
    : 'Not enough data yet';
  const secLines = topSections.length
    ? topSections.map((s) => `- **${s.labelEn}**: ${s.uniqueUsers} users, ${s.events} actions, ${s.visits || 0} visits, avg dwell ${formatDurationHuman(s.avgDurationSeconds, false)}.`).join('\n')
    : '- No recorded section activity in this window.';
  const navLines = sess.totalSessions
    ? [
        `- Sessions: **${sess.totalSessions}** | Avg session: **${formatDurationHuman(sess.avgSessionDurationSeconds, false)}** | Avg screens/session: **${sess.avgScreensPerSession}**.`,
        ...topPaths.map((p) => `- Top path: **${(p.stepsEn || p.steps).join(' -> ')}** (${p.sessions} sessions).`),
        ...topTrans.map((tr) => `- Top transition: **${tr.fromEn} -> ${tr.toEn}** (${tr.count}x, ${tr.pctFromSource}%).`),
      ].join('\n')
    : '- No session navigation paths collected yet; they will populate as updated app visits arrive.';
  const funnelLines = funnel.map((f) => `- **${f.labelEn}**: ${f.count} users (${f.rateFromTotal}% of total).`).join('\n');
  const segLines = segments.map((s) => `- **${s.labelEn}**: ${s.count} users (${s.shareOfUsers}%) — ${s.descriptionEn}`).join('\n');

  return `## 1. Executive Summary & Overall App Health
- Total accounts: **${t.users || 0}** (**${t.newUsers || 0}** new in the last **${days}** days).
- Active users: **${t.active1d || 0}** (24h) | **${t.active7d || 0}** (7d) | **${t.active30d || 0}** (${days}d).
- Total tracked dwell time: **${formatDurationHuman(eng.totalTrackedSeconds, false)}** across **${eng.totalVisits || 0}** visits.

## 2. Peak Entry Times (Asia/Riyadh)
- Top peak hours: ${peakStr}.
- **Recommendation:** Schedule push campaigns 30–60 minutes before peak windows to maximize open rates.

## 3. Section Visits, Navigation Paths & Dwell Time
${secLines}
### Session Navigation Flows
${navLines}

## 4. Conversion Funnel
${funnelLines}

## 5. Customer Targeting Segments
${segLines}

## 6. Prioritized 30-Day Action Plan
- Send targeted booking-link notifications to **High-intent unbooked users**.
- Trigger personalized win-back campaigns for **At-risk inactive users (14–60 days)**.
- Double down on top-engaging sections while simplifying navigation to under-visited features.`;
}

function createUserJourneyAiHandler({ db, GoogleGenerativeAI, functions }) {
  return functions
    .runWith({ timeoutSeconds: 180, memory: '512MB' })
    .https.onCall(async (data, context) => {
      if (!context.auth) {
        throw new functions.https.HttpsError('unauthenticated', 'Sign in required');
      }
      const callerEmail = String(context.auth.token.email || '').toLowerCase();
      let isAdmin =
        context.auth.token.admin === true ||
        context.auth.token.owner === true ||
        callerEmail === 'mbardouni44@gmail.com' ||
        callerEmail === 'sanadpsy@gmail.com';
      if (!isAdmin) {
        const callerDoc = await db.collection('users').doc(context.auth.uid).get();
        const role = callerDoc.exists ? callerDoc.data().role : null;
        isAdmin = role === 'admin' || role === 'owner';
      }
      if (!isAdmin) {
        throw new functions.https.HttpsError('permission-denied', 'Admins only');
      }

      const requestedDays = Number(data && data.windowDays);
      const windowDays =
        Number.isInteger(requestedDays) && requestedDays >= 1 && requestedDays <= 365
          ? requestedDays
          : 30;
      const locale = String((data && data.locale) || 'ar').toLowerCase().startsWith('en')
        ? 'en'
        : 'ar';

      const insights = await loadUsageInsights(db, { windowDays, topN: 25 });
      const prompt = buildUserJourneyPrompt(insights, locale);

      let apiKey = null;
      try {
        const keyDoc = await db.collection('system_settings').doc('api_keys').get();
        if (keyDoc.exists) {
          apiKey = keyDoc.data().gemini_api_key || null;
        }
      } catch (err) {
        console.warn('[analyzeUserJourneyWithAi] Failed reading api_keys:', err.message);
      }

      if (!apiKey) {
        return {
          markdown: buildFallbackUserJourneyReport(insights, locale),
          model: 'fallback',
          fallbackUsed: false,
          aiUsed: false,
          errorCode: 'missing_api_key',
          generatedAt: new Date().toISOString(),
          windowDays,
          locale,
        };
      }

      const aiConfig = await resolveAiConfig(db);
      const modelsToTry = aiConfig.reportModels;
      const genAI = new GoogleGenerativeAI(apiKey);
      let lastError = null;

      for (let idx = 0; idx < modelsToTry.length; idx++) {
        const modelName = modelsToTry[idx];
        try {
          const model = genAI.getGenerativeModel({
            model: modelName,
            generationConfig: { maxOutputTokens: 4096, temperature: 0.35 },
          });
          const result = await model.generateContent(prompt);
          const response = await result.response;
          const markdown = response
            .text()
            .replace(/^```(?:markdown)?\s*/i, '')
            .replace(/```\s*$/, '')
            .trim();
          if (markdown) {
            return {
              markdown,
              model: modelName,
              fallbackUsed: idx > 0,
              aiUsed: true,
              generatedAt: new Date().toISOString(),
              windowDays,
              locale,
            };
          }
          lastError = new Error(`${modelName} returned empty text`);
        } catch (err) {
          lastError = err;
          console.warn(
            `[analyzeUserJourneyWithAi] ${modelName} failed (${err.status || err.message})`
          );
        }
      }

      const classified = classifyAiError(lastError);
      return {
        markdown: buildFallbackUserJourneyReport(insights, locale),
        model: 'fallback',
        fallbackUsed: false,
        aiUsed: false,
        errorCode: classified.errorCode,
        generatedAt: new Date().toISOString(),
        windowDays,
        locale,
      };
    });
}

module.exports = {
  buildUserJourneyPrompt,
  buildFallbackUserJourneyReport,
  createUserJourneyAiHandler,
  formatDurationHuman,
};
