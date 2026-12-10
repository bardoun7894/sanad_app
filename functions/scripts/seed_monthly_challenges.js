'use strict';

/**
 * Idempotent 31-day Arabic/English daily wellness challenges seeder (Spec 008).
 *
 * Usage:
 *   node functions/scripts/seed_monthly_challenges.js [--month=2026-12] [--dry-run]
 *
 * Populates `daily_challenges` docs keyed deterministically (`monthly_YYYY-MM_DD`)
 * across 4 therapeutic weekly arcs with zero raw emojis.
 */

const admin = require('firebase-admin');

const CHALLENGES_31 = [
  // Week 1 — Grounding & Breath (Days 1..7)
  { day: 1, weekArc: 'grounding', duration: 5, titleAr: 'تنفس الصندوق الهادئ', titleEn: 'Calm Box Breathing', descAr: 'خصص 5 دقائق لتنفس متوازن: شهيق 4 ثوانٍ، حبس 4، زفير 4، راحة 4.', descEn: 'Spend 5 minutes on balanced 4-4-4-4 box breathing.' },
  { day: 2, weekArc: 'grounding', duration: 5, titleAr: 'تمرين الحواس الخمس', titleEn: '5-4-3-2-1 Grounding', descAr: 'لاحظ 5 أشياء تراها، 4 تلمسها، 3 تسمعها، 2 تشمها، وشيئاً واحداً تتذوقه.', descEn: 'Notice 5 things you see, 4 you feel, 3 you hear, 2 you smell, 1 you taste.' },
  { day: 3, weekArc: 'grounding', duration: 10, titleAr: 'مشي واعٍ بلا هاتف', titleEn: 'Mindful Phone-Free Walk', descAr: 'امشِ 10 دقائق مع ترك الهاتف بعيداً والتركيز على خطواتك وتنفسك.', descEn: 'Take a 10-minute walk without checking your phone.' },
  { day: 4, weekArc: 'grounding', duration: 5, titleAr: 'استرخاء الكتفين والفك', titleEn: 'Jaw & Shoulder Release', descAr: 'أرخِ فكك واخفض كتفيك ببطء مع 6 أنفاس عميقة عند منتصف اليوم.', descEn: 'Unclench your jaw and drop your shoulders with 6 slow breaths.' },
  { day: 5, weekArc: 'grounding', duration: 10, titleAr: 'كوب ماء ببطء ووعي', titleEn: 'Mindful Hydration Pause', descAr: 'اشرب كوب ماء ببطء وهدوء كاستراحة قصيرة تفصل بين مهامك.', descEn: 'Drink a glass of water slowly as an intentional pause.' },
  { day: 6, weekArc: 'grounding', duration: 10, titleAr: 'مسح الجسد قبل النوم', titleEn: 'Evening Body Scan', descAr: 'أرخِ عضلاتك تدريجياً من القدمين حتى الرأس قبل النوم.', descEn: 'Relax each muscle group from toes to head before sleep.' },
  { day: 7, weekArc: 'grounding', duration: 15, titleAr: 'ساعة هادئة بلا شاشات', titleEn: 'Quiet Screen-Free Hour', descAr: 'امنح عينيك وذهنك استراحة من الشاشات قبل النوم بساعة.', descEn: 'Give your mind a calm hour away from screens before bedtime.' },

  // Week 2 — Emotional Clarity (Days 8..14)
  { day: 8, weekArc: 'clarity', duration: 5, titleAr: 'سمِّ شعورك اليوم', titleEn: 'Name Your Feeling', descAr: 'اكتب في سطر واحد الشعور الأبرز اليوم دون حكم أو لوم.', descEn: 'Write down your main feeling today in one sentence without judgment.' },
  { day: 9, weekArc: 'clarity', duration: 10, titleAr: 'فصل الحقيقة عن الفكرة', titleEn: 'Fact vs. Thought Check', descAr: 'اختر فكرة مقلقة واسأل نفسك: ما الدليل الفعلي عليها؟', descEn: 'Pick one anxious thought and separate observable facts from assumptions.' },
  { day: 10, weekArc: 'clarity', duration: 5, titleAr: 'استراحة من الأخبار', titleEn: 'News & Feed Pause', descAr: 'خذ استراحة لمدة 4 ساعات من تصفح الأخبار والمحتوى المرهق.', descEn: 'Take a 4-hour break from stressful news and social feeds.' },
  { day: 11, weekArc: 'clarity', duration: 10, titleAr: 'تدوين ثلاث أفكار مطمئنة', titleEn: 'Three Grounding Truths', descAr: 'دوّن 3 حقائق بسيطة تطمئنك حين يشتد التوتر.', descEn: 'Note 3 simple grounding truths you can return to when stressed.' },
  { day: 12, weekArc: 'clarity', duration: 5, titleAr: 'ملاحظة مثيرات التوتر', titleEn: 'Spot One Stress Trigger', descAr: 'حدد موقفاً واحداً رفع توترك اليوم وكيف يمكنك تهدئة استجابتك له.', descEn: 'Identify one tension trigger today and one gentle response to it.' },
  { day: 13, weekArc: 'clarity', duration: 10, titleAr: 'رسالة لطف لنفسك', titleEn: 'Note of Self-Compassion', descAr: 'اكتب لنفسك جملتين باللطف نفسه الذي تمنحه لصديق عزيز.', descEn: 'Write two kind sentences to yourself as you would to a close friend.' },
  { day: 14, weekArc: 'clarity', duration: 10, titleAr: 'مراجعة أسبوع الوضوح', titleEn: 'Mid-Month Clarity Check', descAr: 'تأمل كيف تغير هدوؤك الذهني خلال الأسبوعين الماضيين.', descEn: 'Reflect on one calm habit that helped you most these two weeks.' },

  // Week 3 — Compassionate Boundaries (Days 15..21)
  { day: 15, weekArc: 'boundaries', duration: 5, titleAr: 'قول لا بلطف', titleEn: 'A Gentle No', descAr: 'احمِ طاقتك اليوم بالاعتذار المهذب عن التزام يفوق طاقتك.', descEn: 'Protect your energy today by politely declining one draining request.' },
  { day: 16, weekArc: 'boundaries', duration: 10, titleAr: 'حدود وقت العمل', titleEn: 'Clean Work Shutoff', descAr: 'حدد وقتاً واضحاً لإنهاء مهام اليوم وتجنب تفقد الرسائل بعدها.', descEn: 'Set a clear time to finish tasks and step away from messages.' },
  { day: 17, weekArc: 'boundaries', duration: 5, titleAr: 'مساحة صمت 10 دقائق', titleEn: 'Ten Minutes of Quiet', descAr: 'اجلس 10 دقائق في هدوء تام دون مهام أو مقاطعات.', descEn: 'Sit quietly for 10 uninterrupted minutes with no agenda.' },
  { day: 18, weekArc: 'boundaries', duration: 10, titleAr: 'تواصل دافئ مع شخص داعم', titleEn: 'Reach Out Warmly', descAr: 'أرسل رسالة اطمئنان قصيرة لشخص يضيف السكينة لحياتك.', descEn: 'Send a brief warm check-in message to someone who supports you.' },
  { day: 19, weekArc: 'boundaries', duration: 5, titleAr: 'تقليل الإشعارات المشتتة', titleEn: 'Trim Noisy Alerts', descAr: 'أوقف إشعارات تطبيق واحد يسبب لك تشتتاً متكرراً.', descEn: 'Mute notifications from one non-essential app today.' },
  { day: 20, weekArc: 'boundaries', duration: 10, titleAr: 'استراحة غداء واعية', titleEn: 'Unhurried Meal Break', descAr: 'تناول وجبة واحدة اليوم ببطء دون العمل أو التصفح.', descEn: 'Enjoy one meal slowly without multitasking or scrolling.' },
  { day: 21, weekArc: 'boundaries', duration: 10, titleAr: 'تقدير جهدك الصامت', titleEn: 'Honor Quiet Effort', descAr: 'اعترف بخطوة واحدة صعبة أنجزتها هذا الأسبوع مهما كانت صغيرة.', descEn: 'Acknowledge one quiet effort you made this week, however small.' },

  // Week 4 — Gratitude & Steady Reflection (Days 22..31)
  { day: 22, weekArc: 'gratitude', duration: 5, titleAr: 'ثلاث نعم صغيرة', titleEn: 'Three Small Gratitudes', descAr: 'اذكر 3 تفاصيل بسيطة أسعدتك اليوم أو سهّلت يومك.', descEn: 'Name 3 small everyday moments you appreciated today.' },
  { day: 23, weekArc: 'gratitude', duration: 5, titleAr: 'شكر شخص بصدق', titleEn: 'Thank Someone Sincerely', descAr: 'عبّر عن امتنانك لشخص ساعدك بكلمة صادقة ومختصرة.', descEn: 'Share a brief, genuine thank-you with someone who helped you.' },
  { day: 24, weekArc: 'gratitude', duration: 10, titleAr: 'ترتيب ركن هادئ', titleEn: 'Tidy One Calm Corner', descAr: 'رتّب مساحة صغيرة حولك لتمنح ذهنك إحساساً بالنظام والراحة.', descEn: 'Clear one small desk or corner to create visual calm.' },
  { day: 25, weekArc: 'gratitude', duration: 10, titleAr: 'تمدد لطيف للجسم', titleEn: 'Gentle Mobility Stretch', descAr: 'مارس 5 دقائق من التمدد الهادئ للرقبة والظهر.', descEn: 'Do 5 minutes of gentle neck and back stretching.' },
  { day: 26, weekArc: 'gratitude', duration: 5, titleAr: 'إنجاز مهمة مؤجلة صغيرة', titleEn: 'Finish One Small Task', descAr: 'أنهِ مهمة بسيطة تستغرق أقل من 10 دقائق لتخفيف العبء الذهني.', descEn: 'Complete one small lingering task to lighten your mental load.' },
  { day: 27, weekArc: 'gratitude', duration: 10, titleAr: 'ضوء الصباح الطبيعي', titleEn: 'Morning Daylight Moment', descAr: 'تعرض لضوء الشمس الطبيعي 10 دقائق في الصباح لتنشيط ساعتك البيولوجية.', descEn: 'Get 10 minutes of natural morning light to steady your rhythm.' },
  { day: 28, weekArc: 'gratitude', duration: 10, titleAr: 'عادة تحب الاستمرار بها', titleEn: 'Pick Your Keeper Habit', descAr: 'اختر تمريناً واحداً من هذا الشهر ترغب في إبقائه جزءاً من روتينك.', descEn: 'Choose one calm practice from this month you want to keep.' },
  { day: 29, weekArc: 'gratitude', duration: 5, titleAr: 'تسامح مع التقصير', titleEn: 'Release Perfectionism', descAr: 'ذكّر نفسك أن الاستمرارية الهادئة أهم من الكمال.', descEn: 'Remind yourself that gentle consistency matters more than perfection.' },
  { day: 30, weekArc: 'gratitude', duration: 10, titleAr: 'رسالة لشهرك القادم', titleEn: 'Note to Next Month', descAr: 'اكتب نية واحدة هادئة تريد أن تصحبك في الشهر القادم.', descEn: 'Write one calm intention to carry into next month.' },
  { day: 31, weekArc: 'gratitude', duration: 10, titleAr: 'احتفاء بنهاية الشهر', titleEn: 'Month-End Reflection', descAr: 'توقف دقيقة لتقدير التزامك وعنايتك بنفسك طوال الشهر.', descEn: 'Pause to appreciate every calm step you took this month.' },
];

async function run() {
  const args = process.argv.slice(2);
  const dryRun = args.includes('--dry-run');
  const monthArg = args.find((a) => a.startsWith('--month='));
  const now = new Date();
  const yearMonth = monthArg
    ? monthArg.split('=')[1]
    : `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, '0')}`;

  if (dryRun) {
    console.log(`[dry-run] Would seed ${CHALLENGES_31.length} challenges for ${yearMonth}`);
    return;
  }

  if (!admin.apps.length) {
    admin.initializeApp();
  }
  const db = admin.firestore();
  const batch = db.batch();

  const arcToType = {
    grounding: 'breathing',
    clarity: 'mindfulness',
    boundaries: 'selfCare',
    gratitude: 'gratitude',
  };

  for (const item of CHALLENGES_31) {
    const dayStr = String(item.day).padStart(2, '0');
    const scheduledDate = `${yearMonth}-${dayStr}`;
    const docId = `monthly_${yearMonth}_${dayStr}`;
    const ref = db.collection('daily_challenges').doc(docId);

    batch.set(
      ref,
      {
        title: item.titleAr,
        title_en: item.titleEn,
        description: item.descAr,
        description_en: item.descEn,
        type: arcToType[item.weekArc] || 'mindfulness',
        duration_minutes: item.duration,
        week_arc: item.weekArc,
        scheduled_date: scheduledDate,
        order: item.day,
        is_active: true,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  await batch.commit();
  console.log(`Seeded ${CHALLENGES_31.length} monthly challenges for ${yearMonth}`);
}

if (require.main === module) {
  run().catch((err) => {
    console.error('seed_monthly_challenges failed:', err);
    process.exit(1);
  });
}

module.exports = { CHALLENGES_31 };
