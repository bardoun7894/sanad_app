'use strict';

/**
 * Spec 013 — Musaid Sanad («مساعد سند») Backend Handlers
 *
 * Guarantees:
 * - Zero-waste AI: last-resort JSON classifier only (`<= 300` chars input,
 *   `maxOutputTokens: 80`, zero chat history).
 * - Server-side daily quota (1/day Free, 5/day Premium) + monthly USD cap.
 * - Crisis privacy: `musaid_risk_alerts` & admin notifications NEVER include
 *   raw message text — ONLY client name + timestamp + status.
 * - One-time +1 Gold Coin award on first Musaid use via Firestore transaction.
 * - Zero-AI next-day follow-up notification scheduler.
 */

const ALLOWED_CATEGORIES = Object.freeze([
  'anxiety',
  'sleep',
  'relationships',
  'loneliness',
  'stress',
  'sadness',
  'anger',
  'fear_of_others',
  'family_burden',
  'unsure',
  'other',
  'danger',
]);

const MAX_INPUT_CHARS = 300;
const ESTIMATED_COST_PER_CLASSIFY_USD = 0.00015;
const DEFAULT_FREE_DAILY_LIMIT = 1;
const DEFAULT_PREMIUM_DAILY_LIMIT = 5;
const DEFAULT_MONTHLY_BUDGET_USD = 25.0;

const CRISIS_KEYWORDS = [
  'انتحر',
  'انتحار',
  'اقتل نفسي',
  'أقتل نفسي',
  'انهي حياتي',
  'أنهي حياتي',
  'اموت',
  'أموت',
  'اتمنى اموت',
  'أتمنى أموت',
  'ايذاء نفسي',
  'إيذاء نفسي',
  'اجرح نفسي',
  'أجرح نفسي',
  'اؤذي نفسي',
  'أؤذي نفسي',
  'ما عايز اعيش',
  'ما عايز أعيش',
  'ما داير اعيش',
  'ما داير أعيش',
  'عايز اموت',
  'داير اموت',
  'نفسي اموت',
  'اقتل شخص',
  'أقتل شخص',
  'suicide',
  'kill myself',
  'end my life',
  'want to die',
  'self harm',
  'self-harm',
  'hurt myself',
  'cutting myself',
  'overdose',
];

function normalizeArabicText(raw) {
  return String(raw || '')
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670]/g, '') // Arabic diacritics
    .replace(/[أإآ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/\s+/g, ' ')
    .trim();
}

function sanitizeInput(raw) {
  const cleaned = String(raw || '').replace(/\s+/g, ' ').trim();
  if (cleaned.length <= MAX_INPUT_CHARS) return cleaned;
  return cleaned.slice(0, MAX_INPUT_CHARS);
}

function detectLocalCrisis(raw) {
  const norm = normalizeArabicText(raw);
  if (!norm) return false;
  return CRISIS_KEYWORDS.some((kw) => norm.includes(normalizeArabicText(kw)));
}

function parseClassifierJson(rawText) {
  const text = String(rawText || '').trim();
  if (!text) return 'unsure';

  // Try direct JSON or fenced JSON block
  const stripped = text
    .replace(/^```(?:json)?\s*/i, '')
    .replace(/```\s*$/, '')
    .trim();

  try {
    const parsed = JSON.parse(stripped);
    const cat = String(parsed.category || '').trim().toLowerCase();
    if (ALLOWED_CATEGORIES.includes(cat)) return cat;
  } catch (_) {
    // Fall through to regex extraction
  }

  const match = stripped.match(/"category"\s*:\s*"([a-z_]+)"/i);
  if (match && match[1]) {
    const cat = match[1].toLowerCase();
    if (ALLOWED_CATEGORIES.includes(cat)) return cat;
  }

  // Last fallback: exact single-word category response
  const lower = stripped.toLowerCase();
  if (ALLOWED_CATEGORIES.includes(lower)) return lower;

  return 'unsure';
}

function buildClassifierPrompt(sanitizedText) {
  return (
    'Classify the user emotional support phrase into EXACTLY ONE category from this closed list:\n' +
    ALLOWED_CATEGORIES.join(', ') +
    '\nRules:\n' +
    '- Return ONLY valid JSON: {"category":"<value>"}\n' +
    '- Use "danger" ONLY for self-harm, suicide, or harm to others.\n' +
    '- Do NOT write advice, explanation, or extra keys.\n' +
    `Input: "${sanitizedText.replace(/"/g, "'")}"`
  );
}

/**
 * Builds a strictly privacy-safe admin notification payload for a crisis alert.
 * NEVER includes any raw message text or user input.
 */
function buildRiskAlertNotificationSpec(alertData, alertId) {
  const safeName = String(
    (alertData && alertData.user_name) || 'مستخدم'
  ).trim() || 'مستخدم';

  return {
    title: 'تنبيه سلامة عاجل — مساعد سند',
    body: `يحتاج العميل (${safeName}) إلى تواصل فوري من فريق الدعم.`,
    titleEn: 'Urgent Safety Alert — Musaid Sanad',
    bodyEn: `Client (${safeName}) triggered the Musaid Sanad safety protocol and needs immediate outreach.`,
    type: 'musaid_risk_alert',
    actionRoute: '/admin/musaid-sanad',
    alertId: String(alertId || ''),
    clientId: String((alertData && alertData.user_id) || ''),
    clientName: safeName,
  };
}

/**
 * Zero-AI gentle next-day follow-up notification templates.
 */
function buildNextDayFollowUpPayload(category) {
  const map = {
    sleep: {
      title: 'كيف كان نومك الليلة الفاتت؟ 🌙',
      body: 'تقدر ترجع لمساعد سند في أي وقت لخطوة هادئة قبل النوم.',
      titleEn: 'How did you sleep last night?',
      bodyEn: 'Musaid Sanad is always here whenever you want a calm evening step.',
    },
    anxiety: {
      title: 'كيف حالك اليوم؟ 🌿',
      body: 'مساعد سند معاك لو محتاج تمرين تنفس سريع أو خطوة تهدئ بالك.',
      titleEn: 'How are you feeling today?',
      bodyEn: 'Musaid Sanad is here anytime you want a quick calming step.',
    },
    loneliness: {
      title: 'أنت ما وحدك اليوم 💙',
      body: 'لو حاب تفضفض أو تاخد خطوة بسيطة، مساعد سند جاهز معاك.',
      titleEn: 'You are not alone today',
      bodyEn: 'Whenever you feel like taking a small supportive step, Musaid Sanad is here.',
    },
  };
  const chosen = map[String(category || '')] || {
    title: 'كيف حالك اليوم؟ 🌿',
    body: 'نطمن عليك — مساعد سند جاهز معاك بخطوة هادئة تناسب يومك.',
    titleEn: 'Checking in on you today',
    bodyEn: 'Musaid Sanad is ready whenever you want a calm step for your day.',
  };
  return {
    ...chosen,
    type: 'musaid_followup',
    actionRoute: '/musaid-sanad',
  };
}

function getDateKeys(now = new Date()) {
  const y = now.getUTCFullYear();
  const m = String(now.getUTCMonth() + 1).padStart(2, '0');
  const d = String(now.getUTCDate()).padStart(2, '0');
  return {
    dateKey: `${y}-${m}-${d}`,
    monthKey: `${y}-${m}`,
  };
}

function createMusaidSanadHandlers({
  db,
  admin,
  functions,
  GoogleGenerativeAI,
  sendNotificationToUser,
}) {
  /**
   * 1. classifyMusaidInput — Last-resort closed-set JSON classifier.
   */
  const classifyMusaidInput = functions
    .runWith({ timeoutSeconds: 30, memory: '256MB' })
    .https.onCall(async (data, context) => {
      if (!context.auth || !context.auth.uid) {
        throw new functions.https.HttpsError(
          'unauthenticated',
          'Authentication required'
        );
      }

      const uid = context.auth.uid;
      const sanitized = sanitizeInput(data && data.text);
      if (!sanitized) {
        return { category: 'unsure', aiUsed: false };
      }

      // Crisis pre-check BEFORE touching quotas or AI
      if (detectLocalCrisis(sanitized)) {
        return { category: 'danger', aiUsed: false, localCrisis: true };
      }

      const { dateKey, monthKey } = getDateKeys(new Date());

      // Load config + authoritative user premium status
      const [configSnap, userSnap] = await Promise.all([
        db.collection('musaid_config').doc('default').get(),
        db.collection('users').doc(uid).get(),
      ]);

      const cfg = configSnap.exists ? configSnap.data() || {} : {};
      const freeLimit =
        Number(cfg.free_daily_ai_limit) > 0
          ? Number(cfg.free_daily_ai_limit)
          : DEFAULT_FREE_DAILY_LIMIT;
      const premiumLimit =
        Number(cfg.premium_daily_ai_limit) > 0
          ? Number(cfg.premium_daily_ai_limit)
          : DEFAULT_PREMIUM_DAILY_LIMIT;
      const monthlyBudgetUsd =
        Number(cfg.monthly_budget_usd) > 0
          ? Number(cfg.monthly_budget_usd)
          : DEFAULT_MONTHLY_BUDGET_USD;

      const userData = userSnap.exists ? userSnap.data() || {} : {};
      const isPremium =
        userData.is_premium === true || userData.subscription_status === 'active';
      const dailyLimit = isPremium ? premiumLimit : freeLimit;

      // Enforce server-side daily quota & monthly budget atomically
      const dailyRef = db.collection('musaid_daily_usage').doc(`${uid}_${dateKey}`);
      const monthlyRef = db.collection('musaid_monthly_usage').doc(monthKey);

      const gate = await db.runTransaction(async (tx) => {
        const [dailySnap, monthlySnap] = await Promise.all([
          tx.get(dailyRef),
          tx.get(monthlyRef),
        ]);

        const usedToday = dailySnap.exists
          ? Number(dailySnap.data().count || 0)
          : 0;
        if (usedToday >= dailyLimit) {
          return { allowed: false, reason: 'quota_exceeded' };
        }

        const spentMonth = monthlySnap.exists
          ? Number(monthlySnap.data().estimated_cost_usd || 0)
          : 0;
        if (spentMonth + ESTIMATED_COST_PER_CLASSIFY_USD > monthlyBudgetUsd) {
          return { allowed: false, reason: 'monthly_cap' };
        }

        tx.set(
          dailyRef,
          {
            user_id: uid,
            date_key: dateKey,
            count: usedToday + 1,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
        tx.set(
          monthlyRef,
          {
            month_key: monthKey,
            ai_calls: admin.firestore.FieldValue.increment(1),
            estimated_cost_usd: Number(
              (spentMonth + ESTIMATED_COST_PER_CLASSIFY_USD).toFixed(6)
            ),
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
        return { allowed: true };
      });

      if (!gate.allowed) {
        if (gate.reason === 'monthly_cap') {
          return { category: 'other', monthlyCapReached: true, aiUsed: false };
        }
        return { category: 'other', quotaExceeded: true, aiUsed: false };
      }

      // Resolve Gemini API key from system_settings/api_keys or env
      let apiKey = process.env.GEMINI_API_KEY || null;
      try {
        const keyDoc = await db.collection('system_settings').doc('api_keys').get();
        if (keyDoc.exists && keyDoc.data().gemini_api_key) {
          apiKey = keyDoc.data().gemini_api_key;
        }
      } catch (err) {
        console.warn('[classifyMusaidInput] Failed reading api_keys:', err.message);
      }

      if (!apiKey || !GoogleGenerativeAI) {
        return { category: 'unsure', aiUsed: false };
      }

      const genAI = new GoogleGenerativeAI(apiKey);
      const prompt = buildClassifierPrompt(sanitized);
      const modelsToTry = [
        'gemini-2.5-flash-lite',
        'gemini-2.0-flash-lite',
        'gemini-3.8-flash',
      ];

      for (const modelName of modelsToTry) {
        try {
          const model = genAI.getGenerativeModel({
            model: modelName,
            generationConfig: {
              maxOutputTokens: 80,
              temperature: 0.0,
            },
          });
          const result = await model.generateContent(prompt);
          const text = result && result.response ? result.response.text() : '';
          const category = parseClassifierJson(text);
          return {
            category,
            aiUsed: true,
            model: modelName,
          };
        } catch (err) {
          console.warn(
            `[classifyMusaidInput] ${modelName} failed: ${err.status || err.message}`
          );
        }
      }

      return { category: 'unsure', aiUsed: false };
    });

  /**
   * 2. awardMusaidFirstUseCoin — Awards +1 Gold Coin strictly ONCE per user.
   */
  const awardMusaidFirstUseCoin = functions.https.onCall(
    async (_data, context) => {
      if (!context.auth || !context.auth.uid) {
        throw new functions.https.HttpsError(
          'unauthenticated',
          'Authentication required'
        );
      }

      const uid = context.auth.uid;
      const userRef = db.collection('users').doc(uid);
      const summaryRef = userRef.collection('gamification').doc('summary');
      const walletTxRef = userRef.collection('wallet_transactions').doc();
      const { dateKey, monthKey } = getDateKeys(new Date());

      const outcome = await db.runTransaction(async (tx) => {
        const [userSnap, summarySnap] = await Promise.all([
          tx.get(userRef),
          tx.get(summaryRef),
        ]);

        const userData = userSnap.exists ? userSnap.data() || {} : {};
        if (userData.musaid_first_coin_awarded === true) {
          return {
            awarded: false,
            alreadyAwarded: true,
            goldCoins: summarySnap.exists
              ? Number(summarySnap.data().gold_coins || 0)
              : 0,
          };
        }

        const summaryData = summarySnap.exists ? summarySnap.data() || {} : {};
        const currentCoins = Number(summaryData.gold_coins || 0);
        const nextCoins = currentCoins + 1;

        const {
          detectNewlyCrossedCoinMilestones,
          coinMilestoneAlertDocId,
          buildCoinMilestoneAlertDoc,
        } = require('./coinMilestoneAlerts');
        const existingNotified = Array.isArray(summaryData.notified_coin_thresholds)
          ? summaryData.notified_coin_thresholds
          : [];
        const crossedMilestones = detectNewlyCrossedCoinMilestones({
          previousCoins: currentCoins,
          nextCoins,
          notifiedThresholds: existingNotified,
        });
        const nextNotifiedThresholds = Array.from(
          new Set([
            ...existingNotified,
            ...crossedMilestones.map((m) => m.threshold),
          ])
        );
        const nowTs = admin.firestore.Timestamp.now();
        const userNameForAlert =
          userData.display_name ||
          userData.name ||
          userData.full_name ||
          userData.email ||
          uid;

        tx.set(
          userRef,
          {
            musaid_first_coin_awarded: true,
            musaid_first_coin_awarded_at:
              admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        tx.set(
          summaryRef,
          {
            gold_coins: nextCoins,
            notified_coin_thresholds: nextNotifiedThresholds,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );

        for (const milestone of crossedMilestones) {
          const alertId = coinMilestoneAlertDocId(uid, milestone.threshold);
          tx.set(
            db.collection('admin_coin_milestone_alerts').doc(alertId),
            buildCoinMilestoneAlertDoc({
              uid,
              userName: userNameForAlert,
              coins: nextCoins,
              milestone,
              nowTs,
            }),
            { merge: true }
          );
        }

        tx.set(walletTxRef, {
          uid,
          user_id: uid,
          amount: 1,
          delta: 1,
          balance_after: nextCoins,
          type: 'musaid_first_use',
          title_ar: 'مكافأة أول استخدام لمساعد سند',
          title_en: 'First Musaid Sanad Use Reward',
          reason: 'أول استخدام لمساعد سند',
          actor_type: 'system',
          actor_name: 'النظام تلقائياً',
          date_key: dateKey,
          year_month: monthKey,
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        });

        return { awarded: true, alreadyAwarded: false, goldCoins: nextCoins };
      });

      return outcome;
    }
  );

  /**
   * 3. onMusaidRiskAlertCreated — Immediately notifies all admins (name + time ONLY).
   */
  const onMusaidRiskAlertCreated = functions.firestore
    .document('musaid_risk_alerts/{alertId}')
    .onCreate(async (snap, context) => {
      const data = snap.data() || {};
      const alertId = context.params.alertId;
      const spec = buildRiskAlertNotificationSpec(data, alertId);

      const adminsSnap = await db
        .collection('users')
        .where('role', '==', 'admin')
        .get();
      if (adminsSnap.empty) return null;

      await Promise.all(
        adminsSnap.docs.map(async (adminDoc) => {
          if (typeof sendNotificationToUser === 'function') {
            await sendNotificationToUser(adminDoc.id, spec);
          }
          await db.collection('notifications').add({
            user_id: adminDoc.id,
            title: spec.title,
            title_en: spec.titleEn,
            body: spec.body,
            body_en: spec.bodyEn,
            type: spec.type,
            action_route: spec.actionRoute,
            data: {
              alertId: spec.alertId,
              clientId: spec.clientId,
              clientName: spec.clientName,
            },
            is_read: false,
            created_at: admin.firestore.FieldValue.serverTimestamp(),
          });
        })
      );

      return null;
    });

  /**
   * 4. sendMusaidNextDayFollowUps — Hourly zero-AI template follow-up dispatcher.
   */
  const sendMusaidNextDayFollowUps = functions.pubsub
    .schedule('every 60 minutes')
    .timeZone('Asia/Riyadh')
    .onRun(async () => {
      const nowTs = admin.firestore.Timestamp.now();
      const dueSnap = await db
        .collection('musaid_followup_queue')
        .where('sent', '==', false)
        .where('send_after', '<=', nowTs)
        .limit(100)
        .get();

      if (dueSnap.empty) return null;

      await Promise.all(
        dueSnap.docs.map(async (doc) => {
          const item = doc.data() || {};
          const uid = item.user_id;
          if (!uid) return;

          const payload = buildNextDayFollowUpPayload(item.category);
          if (typeof sendNotificationToUser === 'function') {
            await sendNotificationToUser(uid, payload);
          }
          await doc.ref.update({
            sent: true,
            sent_at: admin.firestore.FieldValue.serverTimestamp(),
          });
        })
      );

      return null;
    });

  return {
    classifyMusaidInput,
    awardMusaidFirstUseCoin,
    onMusaidRiskAlertCreated,
    sendMusaidNextDayFollowUps,
  };
}

module.exports = {
  ALLOWED_CATEGORIES,
  MAX_INPUT_CHARS,
  ESTIMATED_COST_PER_CLASSIFY_USD,
  normalizeArabicText,
  sanitizeInput,
  detectLocalCrisis,
  parseClassifierJson,
  buildClassifierPrompt,
  buildRiskAlertNotificationSpec,
  buildNextDayFollowUpPayload,
  getDateKeys,
  createMusaidSanadHandlers,
};
