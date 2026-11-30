# All-Month Gamification Plan (30/31-Day Cadence & Psychological Arcs)

**Feature Branch:** `feat/2026-12-update-redesign` (Companion to [`spec.md`](./spec.md) — Spec `008`)
**Grounded In:** Hooked + SDT Gamification Audit ([`2026-11-30-sanad-streaks-badges-gamification.md`](../../ai-knowledge-base/raw/hooked/2026-11-30-sanad-streaks-badges-gamification.md)), Uplevel X (`027`/`044`) streak discipline, and [`SOUND-AND-MOTION.md`](../012-soft-glass-ui-redesign/SOUND-AND-MOTION.md).

---

## 1. Monthly Core Loop & Calendar Normalization

Every calendar month runs as a self-contained **Mindful Season** (`YYYY-MM`) so users never feel permanently "behind" if a difficult month happens — Day 1 always brings a dignified fresh start while preserving every past badge forever in the **Badge Cabinet (`خزينة الأوسمة`)**.

### Exact Tier Thresholds by Calendar Length (Server-Enforced)
| Month Length | Bronze (`خطوة السند` — `>=50%`) | Silver (`الملتزم النفسي` — `>=66%`) | Gold (`بطل الشهر` — `100%`) |
|---|---|---|---|
| **28 days (Feb)** | `14–18` days | `19–27` days | `28/28` days |
| **29 days (Leap Feb)** | `15–19` days | `20–28` days | `29/29` days |
| **30 days (Apr/Jun/Sep/Nov)** | `15–19` days | `20–29` days | `30/30` days |
| **31 days (Jan/Mar/May/Jul/Aug/Oct/Dec)** | `16–20` days | `21–30` days | `31/31` days |

*Formula:* `completionRatio = completedDays / totalDaysInMonth` evaluated via `Math.ceil` safety? **No — exact percentage check:** `percent = (completedDays / totalDaysInMonth) * 100`:
- `completedDays == totalDaysInMonth` → **`gold`**
- `percent >= 66.0` → **`silver`**
- `percent >= 50.0` → **`bronze`**
- `percent < 50.0` → **`none`** (never removes a previously equipped historical badge!)

---

## 2. The 4 Weekly Psychological Arcs (Days 1–31)

Instead of random disconnected prompts, the month tells a **calm 4-week therapeutic progression** designed for real-world practice during the **10-hour verification window**:

- **Week 1 (Days 1–7) — `الرسو والوعي` (Grounding & Self-Awareness):** Low-friction somatic & sensory habits that build effortless early momentum (high Day-1 to Day-7 completion).
- **Week 2 (Days 8–14) — `تنظيم المشاعر والهدوء` (Emotional Regulation & Calm):** Practical CBT/mindfulness micro-shifts for stress, rumination, and sleep hygiene.
- **Week 3 (Days 15–21) — `الحدود والتواصل الصحي` (Healthy Boundaries & Connection):** Relational wellbeing, saying no kindly, and reaching out with presence. *(Crosses Bronze 50% on Day 15 and Silver 66% on Day 20!)*
- **Week 4 + Closing (Days 22–31) — `المرونة والامتنان والختام` (Resilience, Gratitude & Closure):** Deepening identity as someone who shows up for their own wellbeing, culminating in the Day-30/31 Gold Master finish.

---

## 3. Complete 31-Day Bilingual Challenge Seed Library

Ready to seed into Firestore `daily_challenges/` (`order: 1..31`, deterministic day-of-month lookup unless Admin sets an explicit `scheduled_date: "YYYY-MM-DD"` override):

| Day | Arc | Arabic Title (`title`) | English Title (`title_en`) | Real-World 10h Practice |
|---|---|---|---|---|
| **1** | W1 | تنفّس هادئ لثلاث دقائق | Three-Minute Calm Breath | Practice 4-4-6 breathing once today when transitioning tasks |
| **2** | W1 | لحظة حضور بلا شاشات | Screen-Free Morning Pause | Spend the first 15 minutes of your day away from notifications |
| **3** | W1 | تسمية الشعور السائد | Name Today's Primary Feeling | Pause midday and write one honest word describing your state |
| **4** | W1 | إرخاء الكتفين والفك | Shoulder & Jaw Release | Notice physical tension twice today and consciously soften it |
| **5** | W1 | كوب ماء بوعي تام | Mindful Hydration Moment | Drink one glass of water slowly without multitasking |
| **6** | W1 | المشي الهادئ لعشر دقائق | Ten-Minute Unhurried Walk | Walk 10 minutes noticing 3 sounds and 3 colors around you |
| **7** | W1 | تدوين إنجاز صغير | Note One Quiet Win | Write down one small thing you handled well this week |
| **8** | W2 | إيقاف فكرة مقلقة | Pause One Anxious Loop | Ask yourself: *"Is this a fact or a worry?"* once today |
| **9** | W2 | تقليل ضجيج الإشعارات | Quiet Non-Essential Alerts | Silence non-urgent notifications for 2 focused hours |
| **10** | W2 | رسالة لطف للنفس | One Kind Line to Yourself | Speak to yourself as gently as you would to a close friend |
| **11** | W2 | تفريغ الذهن على ورق | Five-Minute Brain Dump | Put swirling thoughts on paper before evening |
| **12** | W2 | طقس تهدئة قبل النوم | Gentle Wind-Down Ritual | Dim lights and step off screens 20 minutes before sleep |
| **13** | W2 | قبول ما خارج السيطرة | Release One Uncontrollable | Identify one stressor outside your control and let it rest |
| **14** | W2 | استراحة منتصف اليوم | Midday Reset Break | Take 5 silent minutes mid-afternoon with eyes closed |
| **15** | W3 | حدّ لطيف وواضح | One Kind Boundary | Protect your time once today with a calm, respectful *"later"* |
| **16** | W3 | رسالة اطمئنان لصديق | Reach Out with Warmth | Send a sincere check-in message to someone you appreciate |
| **17** | W3 | الإنصات دون مقاطعة | Present Listening | Listen fully to one person today without checking your phone |
| **18** | W3 | التخفّف من المقارنة | Step Off Comparison | Notice one social-comparison trigger and return to your pace |
| **19** | W3 | طلب مساعدة صغيرة | Ask for One Small Support | Share a small need honestly instead of carrying everything alone |
| **20** | W3 | تقدير شخص في حياتك | Express Genuine Gratitude | Tell one person specifically why you are grateful for them |
| **21** | W3 | مساحة هدوء شخصية | Protect 20 Minutes for You | Carve out 20 guilt-free minutes for an activity that restores you |
| **22** | W4 | إعادة صياغة تحدٍ | Reframe One Difficulty | Find one lesson or strength revealed by a recent challenge |
| **23** | W4 | ترتيب ركن واحد | Clear One Visual Corner | Tidy your desk or bedside to calm your visual space |
| **24** | W4 | ثلاث نعم يومية | Three Everyday Blessings | List 3 ordinary details from today that brought quiet comfort |
| **25** | W4 | التأمّل في رحلة الشهر | Reflect on Your Month | Look back at your completed days and note how your mood shifted |
| **26** | W4 | فعل لطف صامت | One Quiet Act of Kindness | Offer a small thoughtful gesture without expecting return |
| **27** | W4 | وجبة بلا تشتّت | One Unhurried Meal | Eat one meal today at a calm pace without scrolling |
| **28** | W4 | التسامح مع التقصير | Forgive One Imperfection | Release self-criticism over one unfinished task this month |
| **29** | W4 | رسالة لذاتك القادمة | Note to Next Month's Self | Write one gentle intention you want to carry into next month |
| **30** | W4 | احتفاء بالاستمرارية | Honor Your Consistency | Acknowledge the discipline you showed across this entire month |
| **31** | W4 | ختام الشهر بامتنان | Grateful Month Closing | Close the 31-day season with 3 deep breaths and quiet pride |

*(All titles pass Apple iOS wellbeing wording checks — zero medical/diagnostic claims — and Arabic CLDR / `arabic-ui` standards.)*

---

## 4. Month-Long Milestones, Notifications, Sound & Motion Matrix

| Milestone | Trigger Condition | In-App Visual & Motion (`SOUND-AND-MOTION.md`) | Audio + Haptic | Push Notification (Max 1/day, Quiet Hours 23:00–07:00) |
|---|---|---|---|---|
| **Day 1 Launch** | `celebrated_at == null` on prior month's badge | **Day-1 Glassmorphic Celebration Modal** (`M10` halo rays + rising motes + Gold/Silver/Bronze crest) | `badge_fanfare` + triple wave haptic | *«بداية شهر جديد — شارتك عن الشهر الماضي جاهزة للتثبيت على ملفك»* |
| **Daily Start** | User taps `بدء التحدي` | 10h radial arc activates (`M7`) with live `HH:MM` countdown | `challenge_start` + medium impact | *(Silent — schedules 10h-ready check)* |
| **10h Verified Ready** | `serverNow >= unlock_at` | Radial arc sweeps to `100%` + calm teal pulse; CTA switches to `تسجيل الإنجاز` | `timer_unlock` + medium impact | *«مرّت 10 ساعات على بدء تحدي اليوم — يمكنك الآن تسجيل إنجازك»* |
| **Daily Complete** | `completeDailyChallenge` succeeds | SVG checkmark draw-in + emerald-teal ripple + counter odometer roll (`M8`) | `task_complete` + double pulse | *(None — cancel pending reminders)* |
| **Day 7 (Week 1)** | 7 days completed in month | Subtle calm toast: *«أسبوع كامل من الحضور والاتزان»* + optional 1 Earned Rest Day bank | `task_complete` | *(In-app only — no extra push)* |
| **Day 15 (50% Bronze)** | Reaches `>=50%` threshold | Bronze crest card in Cabinet illuminates with warm copper border glow | `timer_unlock` + double pulse | *«تجاوزت نصف الشهر — ضمنت مبدئياً شارة خطوة السند البرونزية»* |
| **Day 20 (66% Silver)** | Reaches `>=66%` threshold | Silver crest card illuminates with cool platinum-blue shimmer | `timer_unlock` + double pulse | *«إنجاز مميّز — وصلت إلى مستوى شارة الملتزم النفسي الفضية»* |
| **Day 25 (Final Stretch)** | 5–6 days left & within reach of next tier | Progress card shows exact distance: *«تبقّت 5 أيام للذهبية»* | *(Standard daily cue)* | *«أيام قليلة تفصلك عن ختام الشهر — خطواتك الهادئة تصنع الفرق»* |
| **Day 30/31 (100% Gold)** | Final day completed (`100%`) | Progress bar completes with champagne-gold shimmer; preview banner: *«أتممت 100% — شارتك الذهبية تنتظرك غداً»* | `badge_fanfare` | *(Celebrated formally on Day 1 at midnight evaluation)* |
| **Month-End Midnight** | Scheduled `evaluateMonthlyBadges` | Server computes final ratio, writes immutable `monthly_badges/{YYYY-MM}`, auto-equips ring on Profile | *(Triggers Day-1 modal on next open)* | Delivered next morning after `08:00` local time (never at 00:01!) |

---

## 5. Anti-Burnout, Edge-Case & Hooked Ethics Safeguards

1. **Zero-Shame Missed Day Recovery:** If a user misses a day (`streak` resets to `0`), **never** show red alarms, broken-heart graphics, or scolding copy. Display: *«لا بأس بيوم راحة — ما زالت الشارة الفضية والبرونزية في متناولك هذا الشهر»*.
2. **Late-Afternoon Starter Protection (24h Window):** Starting at `17:00` unlocks `تسجيل الإنجاز` at `03:00` next morning — the server keeps that day's completion window open for **24 hours from `started_at`** so real users are never punished by midnight!
3. **Mid-Month Joiners:** Evaluated against the full calendar month for badge fairness (so a Day-29 signup cannot claim "Gold Master 100%" in 2 days), while onboarding gently welcomes them with a clear note: *«ابدأ التمرّن هذا الشهر لتنطلق بقوة من اليوم الأول للشهر القادم»*.
4. **Optional Earned Rest Day (Client Sign-Off Item):** Following Uplevel X (`Spec 027`), completing 7 consecutive days can earn **1 non-purchasable Rest Day** (max 1/month) that preserves streak continuity without ever being sold for money — keeping Gold either pure `100%` or `100% with max 1 earned rest day` per client preference.
5. **Notification Fatigue Cap:** Maximum **1 challenge push per day** (preferring the 10h-ready nudge if started; otherwise a single opt-in morning invitation; auto-pauses after 3 ignored days until user re-engages).

---

## 6. Admin CMS Monthly Operations & KPIs

- **Zero-Effort Monthly Rollover:** Because the 31-day library cycles cleanly by day-of-month (`order 1..31`), the app **never runs out of challenges** even if Admin does nothing. Admin can override any date via `scheduled_date` (e.g., Ramadan, World Mental Health Day) in `lib/features/admin/`.
- **Success Metrics (`firebase_analytics`):**
  - `challenge_started` → `challenge_completed` 10h conversion rate (target `>= 62%`).
  - Monthly tier distribution (`bronze` / `silver` / `gold` earners as % of MAU).
  - Day-1 Celebration Modal `share_achievement` tap rate (organic growth loop).
  - Home vs. Profile streak parity assertion (`0` mismatch incidents).
