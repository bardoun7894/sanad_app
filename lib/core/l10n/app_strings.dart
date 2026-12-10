/// Arabic strings for Sanad app
/// All UI text is in Arabic by default
class AppStrings {
  static const String aiPatientConsentRequired = 'تتطلب مشاركة بيانات هذا المريض مع Google Gemini موافقته الحالية. لا يمكن للمسؤول الموافقة نيابة عنه. تبقى خدمات الدعم البشري متاحة.';
  static const String aiPrivacyProcessorsTitle = 'مقدمو الخدمة ومعالجة البيانات';
  static const String aiPrivacyProcessorsBody = 'يستخدم سند Firebase للمصادقة وتخزين بيانات الحساب والمحادثات وتشغيل الخدمات. يعالج مقدمو الخدمات البيانات اللازمة لتقديم الخدمة. لا تُرسل بياناتك إلى Google Gemini إلا بعد موافقتك الحالية، للأغراض الموضحة أعلاه.';
  static const String aiPrivacyAccessTitle = 'الخصوصية والوصول المصرح به';
  static const String aiPrivacyAccessBody = 'يحمي سند بياناتك بضوابط الوصول. يمكن للمعالجين المخولين والموظفين المصرح لهم الوصول إلى المعلومات اللازمة لتقديم الرعاية وتشغيل الخدمة والدعم ومتابعة السلامة. قد تؤدي مؤشرات الخطر إلى تنبيه فريق الدعم أو اقتراح مساعدة بشرية. هذا الوصول مقيد بالدور والحاجة إلى تقديم الخدمة. لا نبيع بياناتك الشخصية.';

  static const String aiConsentRevokeError =
      'تعذر سحب الموافقة. لم يتم تأكيد تغييرها. حاول مرة أخرى.';
  static const String aiConsentTitle =
      'الموافقة على مشاركة البيانات مع الذكاء الاصطناعي';
  static const String aiConsentBody =
      'قبل استخدام الذكاء الاصطناعي، نحتاج موافقتك على إرسال رسائلك وسجل محادثاتك والمعلومات ذات الصلة من ملفك الشخصي والسياق الصحي (مثل المزاج والتقييمات والجلسات ومؤشرات الخطر) إلى Google Gemini لتوليد الردود وفحص السلامة. قد تؤدي مؤشرات الخطر إلى تنبيه فريق الدعم أو اقتراح مساعدة بشرية. الذكاء الاصطناعي ليس بديلاً عن المعالج أو خدمات الطوارئ. يمكنك اختيار «ليس الآن» ومواصلة المحادثات مع المعالجين والدعم البشري. يمكنك سحب موافقتك في أي وقت من صفحة الخصوصية؛ يوقف ذلك إرسال بيانات جديدة إلى الذكاء الاصطناعي ولا يحذف البيانات التي أُرسلت سابقاً.';
  static const String aiConsentAgree = 'أوافق';
  static const String aiConsentNotNow = 'ليس الآن';
  static const String aiCreditDepleted =
      'رصيد الذكاء الاصطناعي (Gemini) نفد. أضف رصيداً من aistudio.google.com/projects (مشروع sanad-app-beldify) ليعمل المساعد ومحادثة الذكاء الاصطناعي من جديد.';
  static const String aiConsentRequired =
      'تتطلب مشاركة البيانات مع Google Gemini موافقتك الحالية قبل استخدام الذكاء الاصطناعي. تبقى المحادثات مع المعالجين والدعم البشري متاحة.';
  static const String aiConsentError =
      'تعذر التحقق من الموافقة أو حفظها. لم تُرسل بيانات إلى الذكاء الاصطناعي. حاول مرة أخرى.';
  static const String aiConsentRevoke = 'سحب الموافقة على الذكاء الاصطناعي';
  static const String aiConsentEnabled =
      'مشاركة البيانات مع الذكاء الاصطناعي مفعلة';
  static const String aiConsentDisabled =
      'مشاركة البيانات مع الذكاء الاصطناعي متوقفة';
  static const String aiConsentRevoked =
      'تم سحب الموافقة. لن تُرسل بيانات جديدة إلى الذكاء الاصطناعي. تبقى المحادثات البشرية متاحة.';
  static const String aiConsentSignIn =
      'سجّل الدخول للموافقة على مشاركة البيانات مع الذكاء الاصطناعي.';


  static const String clearChatConfirmTitle = 'مسح المحادثة بالكامل؟';
  static const String clearChatConfirmBody = 'سيتم حذف جميع رسائل هذه المحادثة نهائيًا لك وللطرف الآخر، ولا يمكن استرجاعها. سيبقى الاسم في قائمة المحادثات ويمكنكما بدء محادثة جديدة.';
  static const String clearChatDelete = 'حذف';
  static const String clearChatSuccess = 'تم مسح المحادثة للطرفين';
  static const String clearChatError = 'تعذر مسح المحادثة. يرجى المحاولة مرة أخرى.';
  // App name
  static const String appName = 'سند ثيرابي';
  static const String appSlogan = 'سندك في كل خطوة';

  // Authentication - Login
  static const String welcomeBack = 'أهلاً بعودتك';
  static const String signInToContinue =
      'قم بتسجيل الدخول للمتابعة في رحلتك الصحية';
  static const String email = 'البريد الإلكتروني';
  static const String password = 'كلمة المرور';
  static const String signIn = 'تسجيل الدخول';
  static const String forgotPassword = 'هل نسيت كلمة المرور؟';
  static const String orContinueWith = 'أو المتابعة باستخدام';
  static const String signInWithGoogle = 'تسجيل الدخول عبر جوجل';
  static const String signInWithApple = 'تسجيل الدخول عبر آبل';
  static const String signInWithEmail = 'تسجيل الدخول بالبريد';
  static const String google = 'جوجل';
  static const String apple = 'آبل';
  static const String enterEmail = 'أدخل بريدك الإلكتروني';
  static const String enterPassword = 'أدخل كلمة المرور';
  static const String continueText = 'متابعة';
  static const String dontHaveAccount = 'ليس لديك حساب؟ ';
  static const String signUp = 'إنشاء حساب';
  static const String signUpWithEmail = 'إنشاء حساب بالبريد';
  static const String rememberMe = 'تذكرني';

  // Authentication - Signup
  static const String createAccount = 'إنشاء حساب';
  static const String joinSanad = 'انضم إلى سند لبدء رحلتك الصحية';
  static const String confirmPassword = 'تأكيد كلمة المرور';
  static const String passwordsDoNotMatch = 'كلمات المرور غير متطابقة';
  static const String agreeToTerms = 'أوافق على شروط الخدمة وسياسة الخصوصية';
  static const String orSignUpWith = 'أو الإنشاء باستخدام';
  static const String alreadyHaveAccount = 'هل لديك حساب بالفعل؟ ';
  static const String and = 'و';
  static const String agreeToWhatsApp =
      'أوافق على تلقي رسائل الدعم والإعلانات عبر الواتساب';
  static const String hasWhatsAppOnSameNumber = 'لدي واتساب على نفس الرقم';
  static const String noWhatsAppOnSameNumber = 'ليس لدي واتساب على نفس الرقم';
  static const String enterWhatsAppNumber = 'أدخل رقم الواتساب';
  static const String sameNumber = 'نفس الرقم';
  static const String differentNumber = 'رقم آخر';
  static const String resetPassword = 'إعادة تعيين كلمة المرور';
  static const String enterEmailReset =
      'أدخل بريدك الإلكتروني وسنرسل لك رابط لإعادة تعيين كلمة المرور';

  static const String sendResetLink = 'إرسال رابط إعادة التعيين';
  static const String backToLogin = 'العودة لتسجيل الدخول';
  static const String checkYourEmail = 'تحقق من بريدك الإلكتروني';
  static const String resetEmailSent =
      'لقد أرسلنا رابط إعادة تعيين كلمة المرور إلى ';
  static const String followEmailInstructions =
      'يرجى التحقق من بريدك الإلكتروني واتبع التعليمات لإعادة تعيين كلمة المرور.';

  // Authentication - Profile Completion
  static const String completeProfile = 'أكمل ملفك الشخصي';
  static const String helpUsKnowYou = 'ساعدنا لنتعرف عليك أكثر';
  static const String fullName = 'الاسم الكامل';
  static const String enterFullName = 'أدخل اسمك الكامل';
  static const String phoneNumber = 'رقم الهاتف';
  static const String enterPhoneNumber = 'أدخل رقم هاتفك';
  static const String dateOfBirth = 'تاريخ الميلاد';
  static const String gender = 'النوع';
  static const String male = 'ذكر';
  static const String female = 'أنثى';
  static const String other = 'آخر';
  static const String any = 'الكل';
  static const String veryImportant = 'مهم جداً';
  static const String somewhatImportant = 'مهم نوعاً ما';
  static const String notImportant = 'غير مهم';
  static const String single = 'أعزب';
  static const String married = 'متزوج';
  static const String divorced = 'مطلق';
  static const String widowed = 'أرمل';
  static const String selectOption = 'اختر الخيار';
  static const String optional = 'اختياري';
  static const String preferNotToSay = 'أفضل عدم الإفصاح';
  static const String skipForNow = 'تخطي الآن';

  // Authentication - Validation
  static const String fieldRequired = 'هذا الحقل مطلوب';
  static const String invalidEmail = 'يرجى إدخال بريد إلكتروني صحيح';
  static const String passwordTooShort =
      'يجب أن تكون كلمة المرور 6 أحرف على الأقل';
  static const String passwordTooWeak =
      'كلمة المرور ضعيفة جداً (6 أحرف على الأقل)';
  static const String validNameRequired = 'يرجى إدخال اسم صحيح';
  static const String invalidPhone = 'رقم الهاتف غير صالح';
  static const String phoneLengthError =
      'رقم الهاتف يجب أن يكون {n} أرقام بدون الصفر في البداية';
  static const String phoneInvalidNoZero =
      'رقم الهاتف غير صالح، اكتبه بدون الصفر في البداية';
  static const String phoneHintNoLeadingZero =
      'رقم الهاتف بدون الصفر في البداية';
  static const String nameTooShort = 'الاسم قصير جداً';
  static const String enterFullDualName =
      'يرجى إدخال الاسم الثنائي (الاسم واللقب)';

  // Authentication - Errors
  static const String authErrorUserNotFound =
      'لم يتم العثور على مستخدم بهذا البريد الإلكتروني';
  static const String authErrorWrongPassword = 'كلمة المرور غير صحيحة';
  static const String authErrorEmailExists = 'البريد الإلكتروني مسجل بالفعل';
  static const String authErrorWeakPassword = 'كلمة المرور ضعيفة جداً';
  static const String authErrorInvalidEmail = 'بريد إلكتروني غير صحيح';
  static const String authErrorUserDisabled = 'تم تعطيل حسابك';
  static const String authErrorTooManyRequests =
      'محاولات تسجيل دخول كثيرة. يرجى المحاولة لاحقاً';
  static const String authErrorNetworkError =
      'خطأ في الشبكة. يرجى التحقق من اتصالك';
  static const String authErrorGeneral = 'حدث خطأ في المصادقة';

  // Phone Authentication & OTP
  static const String safeSpaceForMentalHealth = 'مساحتك الآمنة للصحة النفسية';
  static const String invalidPhoneNumber = 'رقم الهاتف غير صالح';
  static const String createNewAccount = 'إنشاء حساب جديد';
  static const String dataSecureEncrypted = 'بياناتك آمنة ومشفّرة بالكامل';
  static const String verifyPhoneNumber = 'تأكيد رقم الهاتف';
  static const String enterOtpSentTo = 'أدخل رمز التحقق المرسل إلى';
  static const String didntReceiveCode = 'لم تستلم الرمز؟';
  static const String resend = 'إعادة الإرسال';
  static const String resendIn = 'إعادة الإرسال خلال';
  static const String seconds = ' ثانية';
  static const String verify = 'تحقق';
  static const String firstName = 'الاسم الأول';
  static const String lastName = 'الاسم الثاني';
  static const String enterFirstName = 'أدخل اسمك الأول';
  static const String enterLastName = 'أدخل اسمك الثاني';
  static const String dualName = 'الاسم الثنائي (حقيقي أو مستعار)';
  static const String enterDualName = 'أدخل اسمك الثنائي';
  static const String phoneNumberMandatory = 'رقم الهاتف (إجباري)';

  // Common
  static const String loading = 'جاري التحميل...';
  static const String error = 'حدث خطأ';
  static const String retry = 'إعادة المحاولة';
  static const String cancel = 'إلغاء';
  static const String save = 'حفظ';
  static const String done = 'تم';
  static const String next = 'التالي';
  static const String back = 'رجوع';
  static const String close = 'إغلاق';
  static const String search = 'بحث';
  static const String seeAll = 'عرض الكل';
  static const String comingSoon = 'قريباً';

  // Guest Mode
  static const String loginRequired = 'تسجيل الدخول مطلوب';
  static const String loginToAccess = 'يرجى تسجيل الدخول للوصول إلى';
  static const String continueAsGuest = 'المتابعة كضيف';
  static const String guestUser = 'مستخدم ضيف';
  static const String loginToChat = 'سجل الدخول للتحدث مع المساعد';
  static const String loginToTrackMood = 'سجل الدخول لتتبع مزاجك';
  static const String loginToBook = 'سجل الدخول لحجز جلسة';
  static const String loginToPost = 'سجل الدخول للنشر في المجتمع';
  static const String loginToViewProfile = 'سجل الدخول لعرض ملفك الشخصي';
  static const String exploreAsGuest = 'استكشف التطبيق كضيف';
  static const String guestWelcome = 'مرحباً بك في سند';
  static const String guestDescription =
      'يمكنك استكشاف التطبيق والتعرف على خدماتنا. سجل الدخول للاستفادة من جميع المميزات.';

  // Bottom Navigation
  static const String navHome = 'الرئيسية';
  static const String navTherapists = 'المعالجين';
  static const String navMessages = 'الرسائل';
  static const String navCommunity = 'المجتمع';
  static const String navProfile = 'الملف';
  static const String navMore = 'المزيد';

  // Home Screen
  static const String greeting = 'مرحباً';
  static const String howAreYouFeeling = 'كيف تشعر اليوم؟';
  static const String viewMoodHistory = 'عرض سجل المزاج';
  static const String recommendedForYou = 'موصى به لك';
  static const String featuredForYou = 'مختارات لك';
  static const String promoTherapistTag = 'معالج متاح';
  static const String promoBookCta = 'احجز جلستك';
  static const String promoPremiumTitle = 'اشترك في بريميوم';
  static const String promoPremiumSubtitle = 'محادثات وجلسات علاجية غير محدودة';
  static const String nudgeBecauseYouFelt = 'لأنك شعرت بـ';
  static const String nudgeBecauseYouCareAbout = 'لأنك مهتم بـ';
  static const String nudgeGenericTitle = 'خطوتك القادمة نحو الأفضل';
  static const String nudgeSupportLine =
      'تحدث مع مختص يفهمك ويساعدك على التقدم';
  static const String nudgeSubscribeCta = 'اشترك الآن';
  static const String nudgeBookCta = 'احجز جلسة';
  static const String nudgeMaybeLater = 'ليس الآن';
  static const String upcomingSession = 'الجلسة القادمة';
  static const String noUpcomingSessions = 'لا توجد جلسات قادمة';
  static const String bookSession = 'احجز جلسة';
  static const String needToTalk = 'تحتاج للتحدث؟';
  static const String specialistsAvailable =
      'متخصصونا متاحون على مدار الساعة للاستماع إليك';
  static const String chatWithAI = 'تحدث مع المساعد الذكي';
  static const String startChat = 'ابدأ المحادثة';
  static const String startInstantChat = 'ابدأ محادثة فورية';

  // Moods
  static const String moodHappy = 'سعيد';
  static const String moodCalm = 'هادئ';
  static const String moodAnxious = 'قلق';
  static const String moodSad = 'حزين';
  static const String moodAngry = 'غاضب';
  static const String moodTired = 'متعب';

  // Mood Tracker
  static const String moodTracker = 'متتبع المزاج';
  static const String todaysMood = 'مزاج اليوم';
  static const String logYourMood = 'سجل مزاجك';
  static const String logMood = 'سجل المزاج';
  static const String logMyMood = 'سجل مزاجي';
  static const String howDoYouFeel = 'كيف تشعر الآن؟';
  static const String howAreYouFeelingToday = 'كيف تشعر اليوم؟';
  static const String selectMoodAndNote = 'اختر مزاجك وأضف ملاحظة اختيارية';
  static const String takeAMoment = 'خذ لحظة للتواصل مع نفسك';
  static const String addNote = 'أضف ملاحظة (اختياري)';
  static const String notePlaceholder = 'اكتب ما يدور في ذهنك...';
  static const String moodLogged = 'تم تسجيل المزاج!';
  static const String keepTracking = 'استمر في التتبع لمعرفة أنماطك';
  static const String weeklyOverview = 'نظرة أسبوعية';
  static const String recentHistory = 'السجل الأخير';
  static const String monthlyReport = 'التقرير الشهري';
  static const String viewMonthlyReport = 'عرض التقرير الشهري';
  static const String completionRate = 'نسبة الإكمال';
  static const String daysLogged = 'يوم مسجل';
  static const String moodDistribution = 'توزيع المزاج';
  static const String dominantMood = 'المزاج السائد';
  static const String moodCalendar = 'تقويم المزاج';
  static const String youLoggedMood = 'سجلت مزاجك';
  static const String outOf = 'من أصل';
  static const String noMoodToday = 'لم تقم بتسجيل حالتك المزاجية اليوم';
  static const String noMoodEntries = 'لا توجد سجلات للمزاج بعد';
  static const String startTracking = 'ابدأ بتتبع مزاجك لترى سجلك هنا';
  static const String tapToLog = 'اضغط لتسجيل المزاج';
  static const String thisWeek = 'هذا الأسبوع';
  static const String thisMonth = 'هذا الشهر';
  static const String week = 'أسبوع';
  static const String history = 'السجل';
  static const String journalEntry = 'تدوين';
  static const String howWasYourDay = 'كيف كان يومك؟';
  static const String journalPrompt = 'اكتب بحرية أو اختر سؤالاً...';
  static const String selectPrompt = 'اختر سؤالاً للتفكر';
  static const String promptGratitude = 'ما الذي يجعلك ممتناً اليوم؟';
  static const String promptChallenge = 'ما هو أكبر تحدٍ واجهته اليوم؟';
  static const String promptAnxiety = 'ما الذي يجعلك تشعر بالقلق الآن؟';
  static const String promptWin = 'ما هو الإنجاز الصغير الذي حققته اليوم؟';
  static const String saveJournal = 'حفظ التدوينة';
  static const String journalSaved = 'تم حفظ التدوينة!';
  static const String writeMore = 'اكتب المزيد...';

  // Switch Therapist
  static const String switchTherapist = 'تبديل المعالج';
  static const String whySwitch = 'لماذا تريد تبديل المعالج؟';
  static const String reasonNotHappy = 'لست سعيداً بأسلوب التواصل';
  static const String reasonPrice = 'السعر مرتفع جداً';
  static const String reasonAvailability = 'المواعيد غير مناسبة';
  static const String reasonOther = 'سبب آخر';
  static const String rematchMe = 'أعد مطابقتي مع معالج آخر';
  static const String browseTherapists = 'تصفح قائمة المعالجين';
  static const String switchConfirm = 'تأكيد التبديل';
  static const String switchSuccess = 'تم تقديم طلب التبديل بنجاح';

  // Enhanced Onboarding
  static const String matchingQuestionnaire = 'استبيان المطابقة';
  static const String culturalBackground =
      'ما مدى أهمية الخلفية الثقافية للمعالج؟';
  static const String primaryGoals = 'ما هي أهدافك الأساسية من العلاج؟';
  static const String relationshipStatus = 'الحالة الاجتماعية';
  static const String medicalHistory =
      'هل لديك تاريخ طبي متعلق بالصحة النفسية؟';
  static const String preferredGender = 'الجنس المفضل للمعالج';
  static const String religiousPreference = 'تفضيلات دينية (اختياري)';

  // Daily Quote
  static const String dailyQuote = 'اقتباس اليوم';
  static const String dailyTip = 'نصيحة يومية';
  static const String shareQuote = 'مشاركة';
  static const String shareThisQuote = 'مشاركة الاقتباس';
  static const String sharedViaSanad = 'تمت المشاركة عبر تطبيق سند';

  // Chat
  static const String chatTitle = 'الدردشة';
  static const String chatSubtitle = 'مساعدك الشخصي';
  static const String status = 'الحالة';
  static const String message = 'رسالة';
  static const String messages = 'الرسائل';
  static const String typeMessage = 'اكتب رسالتك...';
  static const String send = 'إرسال';
  static const String talkToTherapist = 'التحدث مع معالج';
  static const String aiDisclaimer =
      'هذا مساعد ذكي وليس بديلاً عن المعالج المتخصص';
  static const String sanadSupport = 'دعم سند';
  static const String sanadAi = 'سند AI';
  static const String online = 'متصل';
  static const String connectWithProfessional =
      'تواصل مع متخصص مرخص يمكنه تقديم دعم شخصي لك.';
  static const String continueChatting = 'متابعة المحادثة';
  static const String quickResponses = 'ردود سريعة';

  // Quick Replies
  static const String quickReplyAnxious = 'أشعر بالقلق';
  static const String quickReplySad = 'أشعر بالحزن';
  static const String quickReplyStressed = 'أنا متوتر';
  static const String quickReplyTalk = 'أريد التحدث';
  static const String quickReplyHelp = 'أحتاج مساعدة';

  // Community
  static const String community = 'المجتمع';
  static const String newPost = 'منشور جديد';
  static const String shareWithCommunity = 'شارك مع المجتمع';
  static const String yourThoughtsMatter = 'أفكارك مهمة. شارك ما يدور في ذهنك.';
  static const String whatsOnYourMind = 'ما الذي يدور في ذهنك؟';
  static const String sharePlaceholder =
      'شارك أفكارك، مشاعرك، أو اطلب الدعم...';
  static const String postAnonymously = 'نشر كمجهول';
  static const String nameHidden = 'سيتم إخفاء اسمك من الآخرين';
  static const String sharePost = 'نشر';
  static const String postShared = 'تم نشر المنشور!';
  static const String thankYouSharing = 'شكراً لمشاركتك مع المجتمع';
  static const String react = 'تفاعل';
  static const String comment = 'تعليق';
  static const String comments = 'التعليقات';
  static const String commenting = 'التعليق';
  static const String loginToComment =
      'يرجى تسجيل الدخول لمشاركة أفكارك ودعم المجتمع';
  static const String noComments = 'لا توجد تعليقات';
  static const String beFirstSupport = 'كن أول من يقدم الدعم';
  static const String addComment = 'أضف تعليقاً داعماً...';
  static const String postsFound = 'منشور موجود';
  static const String noPosts = 'لا توجد منشورات في هذه الفئة';
  static const String beFirstShare = 'كن أول من يشارك شيئاً مع المجتمع';
  static const String category = 'الفئة';

  // Community Categories
  static const String categoryAll = 'الكل';
  static const String categoryGeneral = 'عام';
  static const String categoryAnxiety = 'القلق';
  static const String categoryDepression = 'الاكتئاب';
  static const String categoryRelationships = 'العلاقات';
  static const String categorySelfCare = 'العناية بالنفس';
  static const String categoryMotivation = 'التحفيز';

  // Reactions
  static const String reactionLove = 'حب';
  static const String reactionSupport = 'دعم';
  static const String reactionHug = 'عناق';
  static const String reactionStrength = 'قوة';
  static const String reactionRelate = 'أتفهمك';

  // Therapists
  static const String findTherapist = 'البحث عن معالج';
  static const String myBookings = 'حجوزاتي';
  static const String searchTherapist = 'ابحث بالاسم أو التخصص...';
  static const String therapistsFound = 'معالج موجود';
  static const String noTherapistsFound = 'لم يتم العثور على معالجين';
  static const String adjustFilters = 'حاول تعديل البحث أو الفلاتر';
  static const String availableToday = 'متاح اليوم';
  static const String bookNow = 'احجز الآن';
  static const String perSession = 'للجلسة';
  static const String yearsExp = 'سنوات خبرة';
  static const String reviews = 'تقييمات';
  static const String patients = 'مرضى';

  // Therapist Specialties
  static const String specialtyAnxiety = 'القلق';
  static const String specialtyDepression = 'الاكتئاب';
  static const String specialtyTrauma = 'الصدمات';
  static const String specialtyRelationships = 'العلاقات';
  static const String specialtyStress = 'إدارة التوتر';
  static const String specialtySelfEsteem = 'تقدير الذات';
  static const String specialtyGrief = 'الحزن والفقدان';
  static const String specialtyAddiction = 'الإدمان';

  // Session Types
  static const String sessionVideo = 'مكالمة فيديو';
  static const String sessionAudio = 'مكالمة صوتية';
  static const String sessionChat = 'محادثة نصية';

  // Therapist Profile
  static const String about = 'نبذة';
  static const String specialties = 'التخصصات';
  static const String sessionTypes = 'أنواع الجلسات';
  static const String languages = 'اللغات';
  static const String qualifications = 'المؤهلات';

  static const String therapistNotFound = 'المعالج غير موجود';
  static const String seeAllReviews = 'عرض الكل';
  static const String years = 'سنوات';

  // Booking
  static const String bookASession = 'احجز جلسة';
  static const String withTherapist = 'مع';
  static const String selectDate = 'اختر التاريخ';
  static const String selectTime = 'اختر الوقت';
  static const String pleaseSelectTimeSlot = 'يرجى اختيار وقت الجلسة أولاً';
  static const String sudanTimeNotice = 'جميع المواعيد بتوقيت السودان';
  static const String sudanTimeLabel = 'بتوقيت السودان';
  static const String slotJustBooked = 'تم حجز هذا الموعد للتو، يرجى اختيار موعد آخر';
  static const String selectSessionType = 'نوع الجلسة';
  static const String howToConnect = 'كيف تريد التواصل؟';
  static const String confirmBooking = 'تأكيد الحجز';
  static const String reviewBooking = 'راجع تفاصيل الحجز';
  static const String bookingSummary = 'ملخص الحجز';
  static const String therapist = 'المعالج';
  static const String date = 'التاريخ';
  static const String time = 'الوقت';
  static const String type = 'النوع';
  static const String total = 'الإجمالي';
  static const String price = 'السعر';
  static const String paymentNote = 'سيتم معالجة الدفع بعد تأكيد الحجز';
  static const String confirmAndPay = 'تأكيد والدفع';
  static const String bookingConfirmed = 'تم تأكيد الحجز!';

  static const String sessionVoice = 'مكالمة صوتية';
  static const String sessionBooked = 'تم حجز جلستك مع';
  static const String sessionScheduled = 'تم جدولة جلستك';
  static const String confirmationEmail =
      'ستتلقى بريداً إلكترونياً للتأكيد قريباً';
  static const String selected = 'محدد';
  static const String unavailable = 'غير متاح';

  // Profile
  static const String profile = 'الملف الشخصي';
  static const String editProfile = 'تعديل الملف';
  static const String saveChanges = 'حفظ التغييرات';
  static const String quickActions = 'الإجراءات السريعة';
  static const String customizePlusButton = 'تخصيص زر +';

  // Profile Stats
  static const String sessions = 'جلسات';
  static const String moods = 'المزاج';
  static const String dayStreak = 'أيام متتالية';
  static const String posts = 'منشورات';

  // Settings
  static const String notifications = 'الإشعارات';
  static const String pushNotifications = 'الإشعارات الفورية';
  static const String receiveAlerts = 'استلام التنبيهات والتحديثات';
  static const String dailyReminders = 'التذكيرات اليومية';
  static const String morningCheckins = 'تسجيل الصباح للعافية';
  static const String moodReminders = 'تذكيرات تتبع المزاج';
  static const String dailyMoodPrompts = 'تذكيرات يومية لتسجيل المزاج';
  static const String preferences = 'التفضيلات';
  static const String darkMode = 'الوضع الداكن';
  static const String switchDarkTheme = 'التبديل للوضع الداكن';
  static const String language = 'اللغة';
  static const String selectLanguage = 'اختر اللغة';
  static const String anonymousInCommunity = 'مجهول في المجتمع';
  static const String anonymous = 'مجهول';
  static const String hideNameInPosts = 'إخفاء اسمك في المنشورات';

  // Languages
  static const String english = 'English';
  static const String arabic = 'العربية';
  static const String french = 'Français';

  // Support
  static const String support = 'الدعم';
  static const String helpCenter = 'مركز المساعدة';
  static const String faqsAndArticles = 'الأسئلة الشائعة والمقالات';

  // Help Center FAQ
  static const String faqBookSessionQ = 'كيف أحجز جلسة مع مدرب / مستشار؟';
  static const String faqBookSessionA =
      'انتقل إلى تبويب "المعالجون"، تصفح المعالجين المتاحين، اختر المعالج المناسب لك، ثم اضغط على "حجز جلسة" لتحديد موعد.';
  static const String faqPrivacyQ = 'هل معلوماتي خاصة وآمنة؟';
  static const String faqPrivacyA =
      'نعم! جميع محادثاتك ومعلوماتك الشخصية مشفّرة ومحمية. نلتزم بأعلى معايير الخصوصية لضمان أمان بياناتك.';
  static const String faqAiChatQ = 'كيف يعمل المساعد الذكي للمحادثة؟';
  static const String faqAiChatA =
      'المساعد الذكي مصمم لتوفير محادثات داعمة وموارد للصحة النفسية على مدار الساعة. يساعدك على تتبّع المزاج، اقتراح استراتيجيات للتعامل، وتحويلك إلى دعم بشري عند الحاجة.';
  static const String faqSubscriptionPlansQ = 'ما هي باقات الاشتراك؟';
  static const String faqSubscriptionPlansA =
      'نقدم باقات مرنة شهرية وسنوية. اشتراك بريميوم يفتح لك جلسات علاجية غير محدودة، ميزات ذكاء اصطناعي متقدمة، وأولوية في الدعم.';
  static const String faqCancelSubscriptionQ = 'كيف ألغي اشتراكي؟';
  static const String faqCancelSubscriptionA =
      'يمكنك إدارة اشتراكك من "الملف الشخصي" > "إعدادات الاشتراك". يصبح الإلغاء ساري المفعول في نهاية فترة الفوترة الحالية.';
  static const String faqBecomeTherapistQ = 'كيف أصبح معالجاً في سند؟';
  static const String faqBecomeTherapistA =
      'انتقل إلى "الملف الشخصي" > "كن معالجاً" لبدء عملية التسجيل. ستحتاج لتقديم مؤهلاتك للتحقق منها.';
  static const String faqCrisisQ = 'ماذا أفعل في حالة طوارئ؟';
  static const String faqCrisisA =
      'إذا كنت في خطر مباشر، يرجى الاتصال بخدمات الطوارئ. يمكنك أيضاً استخدام ميزة "التحدث للدعم" للمساعدة العاجلة، أو التواصل مع خطوط مساعدة الأزمات في منطقتك.';
  static const String faqs = 'الأسئلة الشائعة';
  static const String noFaqsYet = 'لا توجد أسئلة شائعة بعد';
  static const String errorLoading = 'حدث خطأ أثناء التحميل';
  static const String myInsights = 'رؤاي';
  static const String generateReport = 'إنشاء تقرير';
  static const String viewReport = 'عرض التقرير';
  static const String reportGenerating = 'جاري إنشاء التقرير...';
  static const String reportBasicNoConsentNote = "تقرير أساسي بدون تحليل الذكاء الاصطناعي، لأن المستخدم لم يوافق بعد على مشاركة بياناته مع الذكاء الاصطناعي.";
  static const String reportPickPeriod = 'فترة التقرير';
  static const String reportDownloadPdf = 'تحميل PDF';
  static const String reportPdfFailed = 'تعذّر إنشاء ملف PDF';
  static const String reportPatientName = 'الاسم';
  static const String noticedPattern = 'نمط ملاحظ';
  static const String trendImproving = 'تحسن ملحوظ';
  static const String trendDeclining = 'تراجع ملحوظ';
  static const String trendStable = 'مستقر';
  static const String weekendDip = 'انخفاض في عطلة الأسبوع';
  static const String lowStreakDays = 'أيام منخفضة متتالية';
  static const String noPatternsYet =
      'لا توجد أنماط كافية بعد — سجّل مزاجك يومياً';
  static const String viewReportHistory = 'سجل التقارير';
  static const String reportSavedAt = 'تم الحفظ في';
  static const String basedOnYourData = 'استناداً إلى بياناتك';
  static const String sources = 'المصادر';
  static const String contactSupport = 'تواصل مع الدعم';
  static const String contactSanadTherapySupport = 'تواصل مع دعم سند ثيرابي';
  static const String similarArticles = 'مقالات مشابهة';
  static const String noSimilarArticlesFound = 'لا توجد مقالات مشابهة';
  static const String similarArticlesTitle = 'مقالات مشابهة';

  // Support CTA card
  static const String supportCtaHeadline = 'تحتاج للحديث مع شخص؟';
  static const String supportCtaSubtitle = 'معالجونا متاحون لك في أي وقت.';
  static const String supportCtaButton = 'تواصل الآن';
  static const String supportCtaAvailable247 = 'متاح 24/7';
  static const String supportCtaConfidential = 'سري بالكامل';
  static const String supportCtaTrustLine = 'دعم سري ومتاح على مدار الساعة';
  static const String supportCallFailed = 'تعذر فتح وسيلة التواصل';
  static const String supportPhoneCopied = 'تم نسخ الرقم';
  static const String supportPhoneCopyAction = 'نسخ الرقم';

  static const String getHelpFromTeam = 'احصل على مساعدة من فريقنا';
  static const String complaintsAndSuggestions = 'الشكاوى والاقتراحات';
  static const String shareYourFeedbackOnWhatsApp =
      'شاركنا ملاحظاتك عبر واتساب';
  static const String privacyPolicy = 'سياسة الخصوصية';
  static const String termsOfService = 'شروط الخدمة';
  static const String knowYourRights = 'اعرف حقوقك';

  static const String aboutSanad = 'عن سند';
  static const String becomeTherapist = 'انضم كمعالج';
  static const String becomeTherapistDesc = 'سجّل كمعالج نفسي في سند';

  // Account
  static const String account = 'الحساب';
  static const String logOut = 'تسجيل الخروج';
  static const String logOutConfirm = 'هل أنت متأكد من تسجيل الخروج؟';
  static const String loggingOut = 'جارٍ تسجيل الخروج...';
  static const String deleteAccount = 'حذف الحساب';
  static const String deleteAccountSubtitle =
      'حذف حسابك ومسح جميع بياناتك نهائياً';
  static const String deleteAccountConfirmTitle = 'حذف الحساب نهائياً؟';
  static const String deleteAccountConfirmBody =
      'سيتم حذف حسابك وجميع بياناتك (المحادثات، الحجوزات، المدفوعات، سجل المزاج) نهائياً ولا يمكن التراجع عن هذا الإجراء.';
  static const String deleteAccountCheckbox =
      'أفهم أن هذا الإجراء نهائي ولا يمكن التراجع عنه';
  static const String deleteAccountButton = 'حذف نهائي';
  static const String deletingAccount = 'جارٍ حذف الحساب...';
  static const String deleteAccountSuccess = 'تم حذف حسابك وجميع بياناتك';

  // Time
  static const String justNow = 'الآن';
  static const String minutesAgo = 'د';
  static const String hoursAgo = 'س';
  static const String daysAgo = 'ي';
  static const String hourAbbr = 'س';
  static const String minuteAbbr = 'د';
  static const String yearAbbr = 'سنة';
  static const String today = 'اليوم';
  static const String tomorrow = 'غداً';
  static const String yesterday = 'أمس';

  // Days of week
  static const String monday = 'الإثنين';
  static const String tuesday = 'الثلاثاء';
  static const String wednesday = 'الأربعاء';
  static const String thursday = 'الخميس';
  static const String friday = 'الجمعة';
  static const String saturday = 'السبت';
  static const String sunday = 'الأحد';

  // Short days
  static const String mon = 'إث';
  static const String tue = 'ث';
  static const String wed = 'أر';
  static const String thu = 'خ';
  static const String fri = 'ج';
  static const String sat = 'س';
  static const String sun = 'أح';

  // Months
  static const String january = 'يناير';
  static const String february = 'فبراير';
  static const String march = 'مارس';
  static const String april = 'أبريل';
  static const String may = 'مايو';
  static const String june = 'يونيو';
  static const String july = 'يوليو';
  static const String august = 'أغسطس';
  static const String september = 'سبتمبر';
  static const String october = 'أكتوبر';
  static const String november = 'نوفمبر';
  static const String december = 'ديسمبر';

  // Short Months
  static const String jan = 'ينا';
  static const String feb = 'فبر';
  static const String mar = 'مار';
  static const String apr = 'أبر';
  static const String mayShort = 'ماي';
  static const String jun = 'يون';
  static const String jul = 'يول';
  static const String aug = 'أغس';
  static const String sep = 'سبت';
  static const String oct = 'أكت';
  static const String nov = 'نوف';
  static const String dec = 'ديس';

  // Charts & Analytics
  static const String sessionVolume = 'حجم الجلسات';
  static const String earnings = 'الأرباح';
  static const String patientDistribution = 'توزيع المرضى';
  static const String noSessionData = 'لا توجد بيانات جلسات متاحة';
  static const String noEarningsData = 'لا توجد بيانات أرباح متاحة';
  static const String noDistributionData = 'لا توجد بيانات توزيع متاحة';
  static const String noClinicianData = 'لا توجد بيانات أطباء متاحة';
  static const String current = 'الحالي';
  static const String previousPeriod = 'السابق';
  static const String quarter = 'ربع سنة';
  static const String yearPeriod = 'سنة كاملة';
  static const String custom = 'مخصص';
  static const String sessionTypeDistribution = 'نوع الجلسة';
  static const String ageGroup = 'الفئة العمرية';
  static const String presentingIssue = 'المشكلة الحالية';
  static const String session = 'جلسة';
  static const String sessionsCountLabel = 'جلسات';
  static const String individual = 'فردي';
  static const String couples = 'أزواج';
  static const String family = 'عائلة';
  static const String group = 'مجموعة';

  // Meditation
  static const String meditation = 'تأمل';
  static const String breatheDeeply = 'تنفس بعمق واسترخِ';
  static const String shortSession = 'جلسة قصيرة 5 دقائق لتصفية ذهنك';

  // Psychological Tests
  static const String psychologicalTests = 'الاختبارات النفسية';
  static const String depressionTest = 'اختبار الاكتئاب (PHQ-9)';
  static const String depressionTestDesc = 'تقييم شدة أعراض الاكتئاب.';
  static const String anxietyTest = 'اختبار القلق (GAD-7)';
  static const String anxietyTestDesc = 'قياس شدة القلق العام.';
  static const String stressTest = 'مقياس التوتر';
  static const String stressTestDesc = 'تقييم مستويات التوتر الحالية.';
  static const String minutes5 = '5 دقائق';
  static const String minutes3 = '3 دقائق';
  static const String questions9 = '9 أسئلة';
  static const String questions7 = '7 أسئلة';
  static const String questions10 = '10 أسئلة';
  static const String startTest = 'ابدأ الاختبار';

  // Errors
  static const String somethingWentWrong = 'حدث خطأ ما';
  static const String tryAgain = 'حاول مرة أخرى';
  static const String noInternet = 'لا يوجد اتصال بالإنترنت';
  static const String sessionExpired = 'انتهت صلاحية الجلسة';
  static const String errorOccurred = 'حدث خطأ ما';
  static const String errorLoadingData = 'خطأ في تحميل البيانات';

  // Crisis Support
  static const String crisisSupport = 'دعم الأزمات';
  static const String crisisMessage =
      'إذا كنت في خطر فوري أو لديك أفكار لإيذاء نفسك، يرجى التواصل:\n\n'
      '• الطوارئ: 911\n'
      '• خط الأزمات: 988\n'
      '• رسالة الأزمات: أرسل HOME إلى 741741';
  static const String talkToSomeone = 'تحدث مع شخص';

  // Welcome & Onboarding
  static const String welcomeToSanad = 'مرحباً بك في سند';
  static const String welcomeSubtitle = 'رفيقك في رحلة الصحة النفسية';
  static const String getStarted = 'ابدأ الآن';
  static const String onboardingTitle1 = 'التوفر';
  static const String onboardingDesc1 =
      'متخصصونا متاحون على مدار الساعة للاستماع إليك ودعمك في أي وقت.';
  static const String onboardingTitle2 = 'الخصوصية';
  static const String onboardingDesc2 =
      'محادثاتك آمنة ومشفرة. خصوصيتك هي أولويتنا القصوى.';
  static const String onboardingTitle3 = 'الحجز';
  static const String onboardingDesc3 =
      'احجز جلساتك بسهولة مع متخصصينا في أي وقت.';
  static const String onboardingTitle4 = 'المجتمع';
  static const String onboardingDesc4 = 'تواصل مع مجتمع داعم يفهمك.';
  static const String skip = 'تخطي';

  // Success Messages
  static const String profileUpdated = 'تم تحديث الملف الشخصي بنجاح';
  static const String settingsSaved = 'تم حفظ الإعدادات';
  static const String messageSent = 'تم إرسال الرسالة';
  static const String commentAdded = 'تم إضافة التعليق';
  static const String reactionAdded = 'تم إضافة التفاعل';
  static const String bookmarkAdded = 'تمت الإضافة إلى المحفوظات';
  static const String bookmarkRemoved = 'تمت الإزالة من المحفوظات';

  // Inspirational Quotes (Arabic specific)
  static const String quote1 = 'صحتك النفسية ليست ترفاً، بل هي ضرورة';
  static const String quote2 = 'كل يوم جديد هو فرصة جديدة للبداية';
  static const String quote3 = 'قوتك تكمن في قدرتك على طلب المساعدة';
  static const String quote4 = 'أنت أقوى مما تظن، وأشجع مما تعتقد';
  static const String quote5 = 'السعادة تبدأ من الداخل';
  static const String quote6 = 'لا عيب في أن تطلب المساعدة';
  static const String quote7 = 'كن لطيفاً مع نفسك، فأنت تبذل قصارى جهدك';
  static const String quote8 = 'التعافي رحلة وليس وجهة';
  static const String quote9 = 'مشاعرك صالحة ومهمة';
  static const String quote10 = 'خذ الأمور خطوة بخطوة';

  // Mental Health Tips
  static const String tipOfTheDay = 'نصيحة اليوم';
  static const String tip1 = 'خذ 5 دقائق للتنفس العميق';
  static const String tip2 = 'اشرب كمية كافية من الماء';
  static const String tip3 = 'تحدث مع شخص تثق به اليوم';
  static const String tip4 = 'مارس بعض الحركة أو الرياضة';
  static const String tip5 = 'اكتب 3 أشياء ممتنة لها';
  static const String tip6 = 'خذ قسطاً كافياً من النوم';
  static const String tip7 = 'قلل من وقت الشاشة قبل النوم';
  static const String tip8 = 'تواصل مع الطبيعة';

  // Encouragement Messages
  static const String youAreDoingGreat = 'أنت تبلي حسناً!';
  static const String keepGoing = 'استمر!';
  static const String proudOfYou = 'نحن فخورون بك';
  static const String oneStepAtATime = 'خطوة بخطوة';
  static const String youAreNotAlone = 'أنت لست وحدك';
  static const String itsOkayToNotBeOkay = 'لا بأس أن لا تكون بخير';
  static const String everyDayIsNewStart = 'كل يوم هو بداية جديدة';
  static const String believeInYourself = 'آمن بنفسك';
  static const String youMatter = 'أنت مهم';
  static const String takeItEasy = 'خذها ببساطة';

  // Empty States
  static const String noNotifications = 'لا توجد إشعارات';
  static const String noNotificationsDesc = 'ستظهر إشعاراتك هنا';
  static const String markAllAsRead = 'تحديد الكل كمقروء';
  static const String clearAll = 'مسح الكل';
  static const String noSessions = 'لا توجد جلسات';
  static const String noSessionsDesc = 'لم تحجز أي جلسات بعد';
  static const String noBookmarks = 'لا توجد محفوظات';
  static const String noBookmarksDesc = 'احفظ المنشورات لقراءتها لاحقاً';
  static const String noResults = 'لا توجد نتائج';
  static const String tryDifferentSearch = 'جرب بحثاً مختلفاً';

  // Confirmation Dialogs
  static const String areYouSure = 'هل أنت متأكد؟';
  static const String deletePost = 'حذف المنشور';
  static const String deletePostConfirm = 'هل تريد حذف هذا المنشور؟';
  static const String deleteComment = 'حذف التعليق';
  static const String deleteCommentConfirm = 'هل تريد حذف هذا التعليق؟';
  static const String cancelBooking = 'إلغاء الحجز';
  static const String cancelBookingConfirm = 'هل تريد إلغاء هذا الحجز؟';
  static const String yes = 'نعم';
  static const String no = 'لا';
  static const String delete = 'حذف';
  static const String confirm = 'تأكيد';

  // Session Status
  static const String upcoming = 'قادمة';
  static const String completed = 'مكتملة';
  static const String cancelled = 'ملغاة';
  static const String inProgress = 'جارية';
  static const String rescheduled = 'معاد جدولتها';

  // Ratings & Reviews
  static const String rateYourExperience = 'قيم تجربتك';
  static const String howWasYourSession = 'كيف كانت جلستك؟';
  static const String writeReview = 'اكتب تقييماً';
  static const String submitReview = 'إرسال التقييم';
  static const String thankYouForReview = 'شكراً لتقييمك!';
  static const String yourFeedbackMatters = 'ملاحظاتك تساعدنا على التحسين';
  static const String leaveReview = 'اترك تقييماً';
  static const String tapToRate = 'اضغط للتقييم';
  static const String additionalComments = 'تعليقات إضافية (اختياري)';
  static const String shareYourExperience = 'شارك تجربتك...';
  static const String updateReview = 'تحديث التقييم';
  static const String ratingPoor = 'سيء';
  static const String ratingFair = 'مقبول';
  static const String ratingGood = 'جيد';
  static const String ratingVeryGood = 'جيد جداً';
  static const String ratingExcellent = 'ممتاز';

  // Subscription & Premium
  static const String premium = 'بريميوم';
  static const String upgradeToPremium = 'الترقية للبريميوم';
  static const String signUpToContinue = 'سجّل حسابك لبدء المحادثة';
  static const String upgradeToContinue = 'قم بالترقية لمتابعة المحادثة';
  static const String guestLimitMessage =
      'أنشئ حساباً لبدء المحادثة مع المساعد الذكي.';
  static const String freeLimitMessage =
      'لقد استخدمت رسائلك المجانية الـ 5 لهذا اليوم. قم بالترقية للحصول على رسائل أكثر.';
  static const String exclusiveContent = 'محتوى حصري';
  static const String freeTrialDays = 'تجربة مجانية 7 أيام';
  static const String subscribe = 'اشترك الآن';
  static const String restorePurchase = 'استعادة الشراء';

  // Accessibility
  static const String accessibility = 'إمكانية الوصول';
  static const String textSize = 'حجم الخط';
  static const String increasedContrast = 'تباين عالي';
  static const String reduceMotion = 'تقليل الحركة';
  static const String screenReader = 'قارئ الشاشة';

  // Arabic-specific greetings by time
  static const String goodMorning = 'صباح الخير';
  static const String goodAfternoon = 'مساء الخير';
  static const String goodEvening = 'مساء الخير';
  static const String goodNight = 'تصبح على خير';

  // Islamic/Cultural (optional for Arabic users)
  static const String bismillah = 'بسم الله';
  static const String alhamdulillah = 'الحمد لله';
  static const String inshallah = 'إن شاء الله';
  static const String jazakAllah = 'جزاك الله خيراً';
  static const String barakAllah = 'بارك الله فيك';

  // Subscription & Payments
  static const String subscription = 'الاشتراك';
  static const String subscriptions = 'الاشتراكات';
  static const String monthlySubscription = 'اشتراك شهري';
  static const String premiumAccess = 'الوصول الممتاز';
  static const String unlimitedChat = 'الرسائل غير المحدودة';
  static const String chatWithTherapist = 'الدردشة مع المعالج';
  static const String therapySessions = 'جلسات العلاج';
  static const String scheduleCall = 'جدولة مكالمة';
  static const String pricePerHour = 'السعر في الساعة';
  static const String fivePerMonth = '\$5 في الشهر';
  static const String fivePerHour = '\$5 في الساعة';
  static const String startFree = 'ابدأ مجاناً';
  static const String freeTrial = 'النسخة المجانية';
  static const String freeForever = 'مجاني للأبد';
  static const String limitedAccess = 'وصول محدود';
  static const String viewMood = 'عرض تتبع المزاج';
  static const String browseCounsellors = 'تصفح المعالجين';
  static const String viewContent = 'عرض المحتوى التعليمي';

  // Payment Methods
  static const String paymentMethod = 'طريقة الدفع';
  static const String creditCard = 'بطاقة ائتمان';
  static const String debitCard = 'بطاقة خصم';
  static const String bankTransfer = 'تحويل بنكي';
  static const String bankTransferWhatsApp = 'تحويل مصرفي (بنكك، فوري، اوكاش)';
  static const String bankTransferRequestSentTitle = 'تم إرسال طلب التحويل';
  static const String bankTransferRequestSentBody =
      'تم حفظ حجزك. أكمل التحويل عبر واتساب — سيتم تأكيد الحجز بعد استلام المبلغ.';
  static const String awaitingPaymentConfirmation = 'بانتظار تأكيد الدفع';
  static const String payHere = 'ادفع هنا';
  static const String cashPayment = 'الدفع نقداً';
  static const String cashPaymentDesc = 'ادفع نقداً عند زيارتك';
  static const String applePayment = 'Apple Pay';
  static const String googlePayment = 'Google Pay';
  static const String securePayment = 'دفع آمن وسريع';
  static const String pay = 'دفع';

  // Subscription Plans & Features
  static const String planWeeklyTitle = 'الأسبوعية';
  static const String planWeeklyDesc = 'محادثات نصية وكتابية طوال الأسبوع';
  static const String planBasicTitle = 'الأساسية';
  static const String planBasicDesc = 'تواصل مستمر مع فريق الدعم النفسي';
  static const String planPremiumTitle = 'بريميوم';
  static const String planPremiumDesc = 'معالجك الخاص طوال الشهر';
  static const String planVipTitle = 'بريميوم VIP';
  static const String planVipDesc = 'تجربة كاملة مع جلسات حصرية';

  static const String featureTextChat = 'محادثات نصية وكتابية طوال الأسبوع';
  static const String feature247Support = 'تواجد على مدار الساعة 24/7';
  static const String featureDailyReminders = 'تذكيرات وتنبيهات يومية';
  static const String featureAiAssistant = 'مساعد ذكي مدعوم بالذكاء الاصطناعي';

  static const String featureAllWeekly = 'كل مميزات الباقة الأسبوعية';
  static const String featurePeriodicTests = 'اختبارات ومقاييس نفسية دورية';
  static const String featureWeeklyReports = 'تقارير حالة شهرية';
  static const String featureFastResponse = 'سرعة استجابة عالية';

  static const String featureAllBasic = 'كل مميزات الباقة الأساسية';
  static const String featureDirectTherapist =
      'معالجك الخاص: تخصيص معالج خاص لحسابك';
  static const String featureFreeSession = 'جلسة صوتية مجانية شهرياً';
  static const String featureWhatsappSupport = 'دعم عبر واتساب على مدار الساعة';
  static const String featureExclusiveContent = 'محتوى حصري وتمارين متقدمة';

  static const String featureAllPremium = 'كل مميزات الباقة البريميوم';
  static const String featureThreeSessions = '3 جلسات صوتية شهرياً';
  static const String featurePriorityEmergency =
      'أولوية قصوى للطوارئ (استجابة فورية)';
  static const String featureCustomPlan = 'خطة علاج مخصصة ومتابعة مكثفة';
  static const String featureAllWorkshops = 'وصول كامل لجميع الموارد والورش';
  static const String choosePaymentMethod = 'اختر طريقة الدفع';
  static const String enterCardDetails = 'أدخل بيانات البطاقة';
  static const String cardNumber = 'رقم البطاقة';
  static const String expiryDate = 'تاريخ الانتهاء';
  static const String cvv = 'رمز الأمان (CVV)';
  static const String cardholderName = 'اسم حامل البطاقة';
  static const String bankDetails = 'بيانات البنك';
  static const String bankName = 'اسم البنك';
  static const String accountNumber = 'رقم الحساب';
  static const String iban = 'الآيبان';
  static const String swiftCode = 'رمز SWIFT';

  // Subscription Status
  static const String subscriptionActive = 'الاشتراك نشط';
  static const String subscriptionExpired = 'انتهى الاشتراك';
  static const String subscriptionCancelled = 'تم إلغاء الاشتراك';
  static const String subscriptionPending = 'الاشتراك قيد الانتظار';
  static const String subscriptionFree = 'مجاني';
  static const String subscriptionHistory = 'سجل الاشتراكات';
  static const String premiumPlan = 'باقة سند بريميوم';
  static const String renewalDate = 'تاريخ التجديد';
  static const String daysRemaining = 'الأيام المتبقية';
  static const String expiresOn = 'ينتهي في';
  static const String validUntil = 'صالح حتى';
  static const String autoRenewOff = 'التجديد التلقائي متوقف';
  static const String cancelSubscription = 'إلغاء الاشتراك';
  static const String cancelKeepsAccessUntil =
      'ستظل تستمتع بمزايا بريميوم حتى {date}، ولن يتم تجديد اشتراكك تلقائياً بعدها.';
  static const String cancelNoExpiryNotice =
      'لن يتم تجديد اشتراكك تلقائياً. يمكنك إعادة الاشتراك في أي وقت.';
  static const String subscriptionCancelledUntil =
      'تم إلغاء الاشتراك — لن يتم خصم أي رسوم. تبقى مزاياك المميزة فعّالة حتى {date}.';
  static const String subscriptionCancelError =
      'حدث خطأ أثناء إلغاء الاشتراك. يرجى المحاولة مجدداً.';
  static const String renewSubscription = 'تجديد الاشتراك';
  static const String autoRenewal = 'التجديد التلقائي';
  static const String autoRenewEnabled = 'التجديد التلقائي مفعل';
  static const String autoRenewDisabled = 'التجديد التلقائي معطل';

  // Payment Status
  static const String viewPastPayments = 'عرض المدفوعات السابقة';
  static const String paymentSuccessful = 'تمت عملية الدفع بنجاح';
  static const String paymentFailed = 'فشلت عملية الدفع';
  static const String paymentPending = 'عملية الدفع قيد الانتظار';
  static const String paymentDeclined = 'تم رفض عملية الدفع';
  static const String processingPayment = 'جاري معالجة الدفع...';
  static const String transactionId = 'معرّف المعاملة';
  static const String receiptNumber = 'رقم الإيصال';
  static const String uploadReceipt = 'رفع الإيصال';
  static const String transferReceipt = 'إيصال التحويل';
  static const String verificationPending = 'التحقق قيد الانتظار';
  static const String verificationApproved = 'تم التحقق';
  static const String verificationRejected = 'تم رفض التحقق';

  // Legal & Warnings
  static const String billingStatement =
      'سيتم فرض رسوم الاشتراك على طريقة الدفع المسجلة';
  static const String autoRenewalStatement =
      'سيتم تجديد الاشتراك تلقائياً في نهاية كل فترة';
  static const String cancellationStatement =
      'يمكنك إلغاء الاشتراك في أي وقت من إعدادات الحساب';
  static const String refundPolicy =
      'لا توجد استرجاعات للفترات المدفوعة جزئياً';
  static const String therapistDisclaimer =
      'سند ليس بديلاً عن الرعاية الطبية الطارئة';
  static const String mentalHealthWarning =
      'في حالة الطوارئ النفسية، يرجى الاتصال برقم الطوارئ';

  // Messages
  static const String subscriptionRequired = 'يتطلب اشتراكاً نشطاً';
  static const String subscribeToBook = 'اشترك للحجز مع المعالجين';

  static const String maybeLater = 'ربما لاحقاً';
  static const String upgradeNow = 'قم بالترقية الآن';
  static const String unlockFeature = 'افتح هذه الميزة بالاشتراك';
  static const String premiumOnly = 'متاح فقط للمشتركين الممتازين';
  static const String needHelp = 'هل تحتاج إلى مساعدة؟';
  static const String paymentHelp = 'مساعدة بشأن الدفع';
  static const String subscriptionHelp = 'مساعدة بشأن الاشتراك';

  // Payment Flow Screens
  static const String manualVerification = 'تحقق يدوي';
  static const String accountHolder = 'صاحب الحساب';
  static const String enterCardNumber = 'أدخل رقم البطاقة';
  static const String invalidCardNumber = 'رقم بطاقة غير صحيح';

  // Bank Transfer Specific – admin unlock
  static const String unlockBankTransfer = 'فتح خيار التحويل البنكي';
  static const String bankTransferAlreadyUnlocked = 'التحويل البنكي مُفعّل';
  static const String unlockBankTransferConfirm =
      'فتح خيار التحويل البنكي لهذا الحجز؟ سيتمكن العميل من إتمام الدفع عبر التحويل البنكي.';
  static const String bankTransferLockedCaption =
      'متاح بعد تأكيد الإدارة لتخصيص المعالج';
  static const String bankTransferInstructions = 'تعليمات التحويل البنكي';
  static const String bankTransferInfo =
      'اضغط زر "طلب بيانات الحساب عبر واتساب" بالأسفل. سيرد فريقنا برقم الحساب البنكي للتحويل إليه. احتفظ برمز المرجع.';
  static const String referenceCode = 'رمز المرجع';
  static const String bankTransferWarning =
      'قد يستغرق التحقق من التحويل البنكي 1-3 أيام عمل. يرجى عدم إلغاء الطلب قبل التحقق منه.';
  static const String paymentSent = 'لقد أرسلت الدفعة';
  static const String copiedToClipboard = 'تم النسخ إلى الحافظة';
  static const String supportWhatsAppNumber = '971554503909';
  // TEMPORARY bank details for sandbox testing. Replace with real values
  // from finance team before production launch. See
  // docs/PAYMENT-LAUNCH-CHECKLIST.md Step 4.
  static const String bankAccountName = 'بنك سند (اختبار)';
  static const String bankAccountNumber = '0000-0000-0000-0000';
  static const String bankAccountHolder = 'Sanad Therapy';
  static const String bankSwiftCode = 'SANDTEST';
  static const String bankIban = 'AE00 0000 0000 0000 0000 000';
  static const String bankTransferMessage =
      'السلام عليكم، أريد الاشتراك في باقة «\$productName» والدفع عبر التحويل البنكي. يرجى إرسال بيانات الحساب البنكي لي.\n\nالباقة: \$productName\nالمبلغ: \$amount\nرقم المرجع: \$refCode';
  static const String bankTransferBookingMessage =
      'السلام عليكم، أريد حجز جلسة مع الأخصائي \$therapistName والدفع عبر التحويل البنكي. يرجى إرسال بيانات الحساب البنكي لي.\n\nالأخصائي: \$therapistName\nالتاريخ: \$date\nالوقت: \$time بتوقيت السودان\nالمبلغ: \$amount\nرقم المرجع: \$refCode';
  static const String planFree = 'الباقة المجانية';
  static const String planWeeklyTier = 'الباقة الأسبوعية';
  static const String planBasicTier = 'الباقة الأساسية';
  static const String planPremiumTier = 'الباقة المميزة';
  static const String planPremiumVip = 'باقة VIP المميزة';
  static const String bookSpecialistTitle = 'احجز جلسة مع أخصائي';
  static const String bookSpecialistSubtitle = '7، 8، 9 مساءً بتوقيت السودان';
  static const String requestBankDataWhatsApp = 'طلب بيانات الحساب عبر واتساب';

  // Receipt Upload
  static const String receiptUpload = 'تحميل الإيصال';
  static const String uploadReceiptInfo =
      'يرجى تحميل صورة واضحة للإيصال أو دليل التحويل';
  static const String dragDropReceipt = 'اسحب وأفلت الإيصال هنا';
  static const String orClickBrowse = 'أو انقر للاستعراض';
  static const String maxUploadSize = 'الحد الأقصى لحجم الملف: 5 ميجابايت';
  static const String receiptSelected = 'تم اختيار الإيصال';
  static const String changeReceipt = 'تغيير الإيصال';
  static const String acceptedFormats = 'الصيغ المقبولة';
  static const String acceptedFormatsList =
      'JPG و PNG و PDF (الحد الأقصى 5 ميجابايت)';
  static const String receiptInfo =
      'تأكد من أن الإيصال يظهر واضحاً جميع التفاصيل المهمة: رقم التحويل والمبلغ والتاريخ والحساب المُرسل إليه.';
  static const String receiptVerificationTerms =
      'أقرر أن الصورة المرفوعة توضح دليلاً حقيقياً للدفع وأوافق على معالجة البيانات';
  static const String submitVerification = 'إرسال التحقق';

  // Payment Success
  static const String paymentSuccessMessage =
      'شكراً لك على اشتراكك. يمكنك الآن الوصول إلى جميع الميزات المميزة.';
  static const String nextSteps = 'الخطوات التالية';
  static const String startChatting = 'ابدأ الدردشة مع المتخصصين';
  static const String bookTherapyCall = 'احجز جلسة استشارة';
  static const String accessMoodTracking = 'تابع حالتك المزاجية يومياً';
  static const String payNow = 'ادفع الآن';
  static const String completePayment = 'إتمام الدفع';
  static const String paymentDeadline = 'الوقت المتبقي للدفع';
  static const String bookingExpired =
      'انتهت مهلة الدفع وتم إلغاء الحجز تلقائياً';
  static const String selectPaymentMethod = 'اختر طريقة الدفع';
  static const String googlePay = 'Google Pay';
  static const String paymentSecure =
      'نحن نستخدم التشفير الآمن لحماية بيانات بطاقتك';
  static const String enabled = 'مفعل';
  static const String disabled = 'معطل';

  // Google Pay Payment
  static const String googlePaySecure = 'ادفع بأمان عبر Google Pay';
  static const String googlePayRedirect =
      'سيتم تحويلك إلى Google Pay لإتمام عملية الدفع';
  static const String continueToGooglePay = 'المتابعة إلى Google Pay';

  // PayPal Payment
  static const String paypalPayment = 'PayPal';
  static const String paypalSecure = 'ادفع بأمان عبر PayPal';
  static const String paypalRedirect =
      'جاري تحويلك إلى PayPal لإتمام عملية الدفع...';

  // Cash Payment
  static const String cashPaymentInfo =
      'اختر الدفع نقداً وسيتم إنشاء طلب بانتظار تأكيد الدفع من المسؤول.';
  static const String confirmCashPayment = 'تأكيد الدفع النقدي';
  static const String paymentCancelled = 'تم إلغاء عملية الدفع';
  static const String cancelPayment = 'إلغاء الدفع';
  static const String cancelPaymentConfirm =
      'هل أنت متأكد أنك تريد إلغاء عملية الدفع؟';

  // Admin Dashboard
  static const String accessDenied = 'تم رفض الوصول';
  static const String adminOnlyAccess = 'هذه الصفحة متاحة للمسؤولين فقط';
  static const String paymentVerifications = 'التحققات من الدفع';
  static const String pending = 'قيد الانتظار';
  static const String approved = 'مقبول';
  static const String rejected = 'مرفوض';
  static const String all = 'الكل';
  static const String noVerifications = 'لا توجد تحققات';
  static const String noPendingVerifications = 'لا توجد تحققات قيد الانتظار';
  static const String noApprovedVerifications = 'لا توجد تحققات مقبولة';
  static const String noRejectedVerifications = 'لا توجد تحققات مرفوضة';
  static const String noVerificationsYet = 'لم يتم استلام أي تحققات بعد';
  static const String userInformation = 'معلومات المستخدم';
  static const String paymentDetails = 'تفاصيل الدفع';
  static const String product = 'المنتج';
  static const String amount = 'المبلغ';
  static const String submittedAt = 'تاريخ الإرسال';
  static const String reviewReceipt = 'مراجعة الإيصال';
  static const String receiptImage = 'صورة الإيصال';
  static const String tapToZoom = 'اضغط للتكبير';
  static const String failedToLoadImage = 'فشل تحميل الصورة';
  static const String noReceiptUploaded = 'لم يتم تحميل إيصال';
  static const String approvePayment = 'قبول الدفع';
  static const String rejectPayment = 'رفض الدفع';
  static const String reviewDetails = 'تفاصيل المراجعة';
  static const String reviewedAt = 'تاريخ المراجعة';
  static const String reviewedBy = 'تمت المراجعة بواسطة';
  static const String confirmApproval = 'تأكيد القبول';
  static const String approvalConfirmationMessage =
      'هل أنت متأكد من قبول هذا الدفع؟ سيتم تفعيل اشتراك المستخدم فوراً.';
  static const String approve = 'قبول';
  static const String reject = 'رفض';
  static const String paymentApproved = 'تم قبول الدفع';
  static const String paymentRejected = 'تم رفض الدفع';
  static const String reason = 'السبب';
  static const String rejectionReasonPrompt = 'يرجى إدخال سبب الرفض';
  static const String enterRejectionReason = 'أدخل سبب الرفض...';
  static const String userId = 'معرف المستخدم';
  static const String name = 'الاسم';
  static const String whatsAppSupport = 'الدعم عبر واتساب';
  static const String paymentIssue =
      'هل تواجه مشكلة في الدفع؟ تواصل معنا عبر واتساب';

  // Admin Analytics
  static const String analytics = 'التحليلات';
  static const String analyticsSubtitle = 'تتبع الأداء والتوجهات';
  static const String adminSessionVolume = 'حجم الجلسات';
  static const String weeklySessions = 'جلسات أسبوعية';
  static const String monthlyRevenue = 'الإيرادات الشهرية (ر.س)';
  static const String adminNoShowRate = 'معدل عدم الحضور';
  static const String missedSessionsPercentage = 'نسبة الجلسات الفائتة';
  static const String adminSessionTypes = 'أنواع الجلسات';
  static const String typeDistribution = 'التوزيع حسب النوع';
  static const String adminClinicianPerformance = 'أداء المعالجين';
  static const String completedSessionsMonth = 'الجلسات المكتملة هذا الشهر';
  static const String last30Days = 'آخر 30 يوم';
  static const String export = 'تصدير';
  static const String exportAsPDF = 'تصدير كـ PDF';
  static const String exportAsCSV = 'تصدير كـ CSV';
  static const String adminAverageResponseSpeed = 'متوسط سرعة الاستجابة';
  static const String timeToFirstReply = 'الوقت لأول رد';
  static const String adminPatientSatisfaction = 'رضا المرضى';
  static const String averageStarRatings = 'متوسط تقييمات النجوم';
  static const String basedOnReviewsLabel = 'بناءً على تقييم';

  // Admin Dashboard
  static const String clinicOverview = 'نظرة عامة على العيادة';
  static const String clinicOverviewSubtitle =
      'نظرة عامة على ما يحدث في عيادتك اليوم';
  static const String recentActivity = 'النشاط الأخير';
  static const String errorLoadingStats = 'تعذر تحميل الإحصاءات';
  static const String activeUsers = 'المستخدمون النشطون';
  static const String criticalFlags = 'تنبيهات حرجة';
  static const String needsAttention = 'يحتاج إلى متابعة';
  static const String allClear = 'لا توجد تنبيهات';
  static const String failedToLoadActivity = 'تعذر تحميل النشاط';
  static const String noRecentActivity = 'لا يوجد نشاط حديث';
  static const String riskAlerts = 'تنبيهات المخاطر';
  static const String failedToLoadAlerts = 'تعذر تحميل التنبيهات';
  static const String noHighRiskAlerts = 'لا توجد تنبيهات عالية الخطورة';
  static const String riskLow = 'منخفض';
  static const String riskModerate = 'متوسط';
  static const String riskHigh = 'مرتفع';
  static const String riskCritical = 'حرج';
  static const String moodDecliningFor = 'تدهور المزاج لمدة';
  static const String weeklyAgenda = 'الجدول الأسبوعي';
  static const String noAppointmentsThisWeek = 'لا توجد مواعيد هذا الأسبوع';
  static const String newPatient = 'مريض جديد';
  static const String scheduleSession = 'جدولة جلسة';
  static const String addClinician = 'إضافة معالج';
  static const String createInvoice = 'إنشاء فاتورة';
  static const String markAllRead = 'تحديد الكل كمقروء';
  static const String viewAllNotifications = 'عرض كل الإشعارات';
  static const String aiAssistant = 'المساعد الذكي';
  static const String aiAssistantSubtitle = 'احصل على ملخصات وتوصيات';
  static const String analyzingData = 'جارٍ تحليل البيانات...';
  static const String getAiInsights = 'احصل على رؤى ذكية';
  static const String summarizeOperations = 'تلخيص العمليات والتوصيات';
  static const String generateSummary = 'إنشاء ملخص';
  static const String askFollowUpQuestion = 'اسأل سؤالاً للمتابعة...';
  static const String aiInsights = 'رؤى ذكية';
  static const String aiNotConfigured = 'المساعد الذكي غير مهيأ';
  static const String aiConfigureHint =
      'قم بإضافة مفتاح GEMINI_API_KEY لتفعيل المساعد';
  static const String newChat = 'محادثة جديدة';
  static const String sar = 'ر.س';

  // Subscription Plan Strings
  static const String choosePlan = 'اختر خطتك';
  static const String month = 'شهر';
  static const String hour = 'ساعة';
  static const String cancelAnytime = 'إلغاء في أي وقت';
  static const String popular = 'الأكثر شيوعاً';
  static const String bestValue = 'الأكثر قيمة';
  static const String premiumFeatures = 'ميزات البريميوم';
  static const String unlimitedSessions = 'جلسات غير محدودة';
  static const String prioritySupport = 'دعم ذو أولوية';
  static const String chatSubscription = 'اشتراك الدردشة';
  static const String chatSubscriptionDesc =
      'رسائل غير محدودة مع المساعد والمعالج';
  static const String therapyCall = 'مكالمة علاجية';
  static const String therapyCallDesc = 'مكالمة صوتية أو فيديو مع المعالج';
  static const String unlimitedChatAI = 'دردشة غير محدودة مع المساعد الذكي';
  static const String moodTrackingTools = 'أدوات تتبع المزاج';
  static const String therapyLibrary = 'مكتبة موارد العلاج';
  static const String videoAudioCalls = 'مكالمات فيديو وصوتية مباشرة';
  static const String flexibleBooking = 'حجز مرن للمواعيد';
  static const String payOnlyForUsed = 'ادفع فقط مقابل ما تستخدمه';
  static const String planWeekly = 'سند الأسبوعي';
  static const String planBasic = 'سند الأساسي';
  static const String planPremium = 'سند بريميوم';
  static const String planElite = 'سند إليت';
  static const String moreFeatures = 'المزيد من المميزات...';

  // Quick Actions
  static const String qaLogMood = 'تسجيل المزاج';
  static const String qaStartChat = 'بدء الدردشة';
  static const String qaNewPost = 'منشور جديد';
  static const String qaBookSession = 'حجز جلسة';

  // Feature Gaps & New Screens
  static const String mySessions = 'جلساتي';
  static const String tabUpcoming =
      'قادمة'; // Reuse existing 'upcoming' if identical, but explicit tab key is safer
  static const String tabHistory = 'السجل';
  static const String noSessionHistory = 'لا يوجد سجل للجلسات';
  static const String joinSession = 'اتصل';
  static const String therapistWillCallYou =
      'سيتصل بك المعالج في الوقت المحدد للجلسة';
  static const String callAvailableInMin = 'الاتصال متاح بعد';
  static const String sessionWindowEnded = 'انتهت نافذة الجلسة';
  static const String callClient = 'اتصل بالمستخدم';
  static const String chatLockedUntilAccept =
      'سيتم تفعيل المحادثة بعد قبول المعالج للحجز';
  static const String chatLockedPayPrompt = 'ادفع أو اشترك للوصول إلى المعالج';
  static const String chatReadOnlyBanner =
      'انتهت صلاحية الوصول — اشترك للمتابعة';
  static const String services = 'الخدمات';
  static const String psychTests = 'الاختبارات النفسية';
  static const String psychTestsRequireSubscription =
      'الاختبارات النفسية متاحة للمشتركين في الباقة الأساسية وما فوق';
  static const String selfTests = 'اختبارات ذاتية';
  static const String content = 'المحتوى';
  static const String blog = 'المدونة';
  static const String podcast = 'سند بودكاست';
  static const String exercises = 'التمارين';
  static const String noContentYet = 'لا يوجد محتوى بعد';
  static const String contentComingSoon = 'سيتم إضافة محتوى جديد قريباً';
  static const String listenNow = 'استمع الآن';
  static const String watchNow = 'شاهد الآن';
  static const String startExercise = 'ابدأ التمرين';
  static const String readMore = 'اقرأ المزيد';
  static const String questionN = 'السؤال';
  static const String finishTest = 'إنهاء الاختبار';
  static const String testResult = 'نتيجة الاختبار';
  static const String yourScore = 'النتيجة';
  static const String interpretationLabel = 'التفسير';
  static const String testDisclaimer =
      'هذا الاختبار للأغراض التعليمية فقط وليس بديلاً عن التشخيص المهني. استشر معالجاً نفسياً للحصول على تقييم دقيق.';
  static const String subscriptionPackages = 'باقات الاشتراك';
  static const String appSettings = 'إعدادات التطبيق';
  static const String qaMoodHistory = 'سجل المزاج';
  static const String qaFindTherapist = 'بحث عن معالج';
  static const String qaCrisisSupport = 'دعم الأزمات';
  static const String qaLogMoodDesc = 'سجل كيف تشعر الآن';
  static const String qaStartChatDesc = 'تحدث مع المساعد الذكي';
  static const String qaNewPostDesc = 'شارك مع المجتمع';
  static const String qaBookSessionDesc = 'جدول جلسة علاجية';
  static const String qaMoodHistoryDesc = 'شاهد أنماط مزاجك';
  static const String qaFindTherapistDesc = 'تصفح المعالجين المتاحين';
  static const String qaCrisisSupportDesc = 'احصل على مساعدة فورية';

  // Quick Actions Settings
  static const String reset = 'إعادة ضبط';
  static const String preview = 'معاينة';
  static const String noActionsEnabled = 'لم يتم تفعيل أي إجراءات';
  static const String availableActions = 'الإجراءات المتاحة';
  static const String toggleActionsDesc =
      'قم بتبديل الإجراءات. اسحب لإعادة الترتيب.';
  static const String maxVisibleActionsLabel = 'أقصى عدد من الإجراءات الظاهرة';
  static const String primaryActionLabel = 'الإجراء الأساسي (نقر)';
  static const String longPressDesc = 'اضغط مطولاً للمزيد من الخيارات';

  // Therapist Portal - Registration
  static const String registerAsTherapist = 'التسجيل كمعالج';
  static const String therapistRegistration = 'تسجيل المعالج';
  static const String basicInformation = 'المعلومات الأساسية';
  static const String professionalDetails = 'التفاصيل المهنية';
  static const String sessionInfo = 'معلومات الجلسة';
  static const String professionalTitle = 'اللقب المهني';
  static const String professionalTitleHint = 'مثال: معالج نفسي مرخص';
  static const String yourBio = 'نبذة عنك';
  static const String bioHint = 'اكتب نبذة مختصرة عن خبرتك وأسلوبك العلاجي...';
  static const String bioMinLength = 'يجب أن تكون النبذة 50 حرفاً على الأقل';
  static const String yearsOfExperience = 'سنوات الخبرة';
  static const String selectSpecialties = 'اختر التخصصات';
  static const String selectLanguages = 'اختر اللغات';
  static const String addQualification = 'إضافة مؤهل';
  // Note: qualifications already defined above
  static const String selectSessionTypes = 'اختر أنواع الجلسات';
  static const String sessionPricing = 'تسعير الجلسة';
  static const String pricePerSession = 'السعر لكل جلسة';
  static const String currency = 'العملة';
  static const String uploadLicense = 'رفع الترخيص';
  static const String licenseOptional = 'رخصة المزاولة (اختياري)';
  static const String submitRegistration = 'إرسال التسجيل';
  static const String registrationSubmitted = 'تم إرسال التسجيل';

  // Therapist Portal - Approval Status
  static const String awaitingApproval = 'في انتظار الموافقة';
  static const String pendingApprovalDesc =
      'طلب التسجيل الخاص بك قيد المراجعة. سنخطرك عند الموافقة عليه.';
  static const String estimatedReviewTime = 'وقت المراجعة المقدر: 24-48 ساعة';
  static const String notifyWhenReviewed = 'سنخطرك عند مراجعة طلبك';
  static const String checkStatus = 'التحقق من الحالة';
  static const String returnToApp = 'العودة للتطبيق';
  static const String registrationRejected = 'تم رفض التسجيل';
  static const String rejectionDesc =
      'للأسف، تم رفض طلب التسجيل الخاص بك. يرجى التواصل مع الدعم للمزيد من المعلومات.';
  static const String contactSupportForDetails =
      'تواصل مع الدعم لمعرفة السبب والخطوات التالية';

  // Therapist Portal - Dashboard
  static const String therapistDashboard = 'لوحة تحكم المعالج';
  static const String activeNow = 'نشط الآن';
  static const String away = 'غير متوفر';
  static const String tapToChangeStatus = 'اضغط لتغيير الحالة';
  static const String offline = 'غير متصل';
  static const String todaysSessions = 'جلسات اليوم';
  static const String pendingRequests = 'طلبات معلقة';
  static const String todaysSchedule = 'جدول اليوم';
  static const String removeChatFromList = 'إزالة المحادثة من قائمتك؟';
  static const String mySessionsTitle = 'جلساتي';
  static const String sessionsUpcoming = 'القادمة';
  static const String sessionsPast = 'السابقة';
  static const String noPastSessions = 'لا توجد جلسات سابقة';
  static const String paidStatus = 'مدفوع';
  static const String upcomingSessionsTitle = 'جلساتك القادمة';
  static const String sessionTodayAt = 'لديك جلسة اليوم الساعة {time} بتوقيت السودان مع';
  static const String sessionOnDateAt = 'لديك جلسة بتاريخ {date} الساعة {time} بتوقيت السودان مع';
  static const String sessionClientFallback = 'المريض';
  static const String noSessionsToday = 'لا توجد جلسات لهذا اليوم';
  static const String urgentAlerts = 'تنبيهات عاجلة';
  static const String waitingQueue = 'قائمة الانتظار';
  static const String reply = 'رد';
  static const String replyingTo = 'رد على';
  static const String youLabel = 'أنت';
  static const String start = 'بدء';
  static const String availability = 'التوفر';
  static const String allBookings = 'جميع الحجوزات';
  static const String manageAvailability = 'إدارة التوفر';
  static const String viewAll = 'عرض الكل';
  static const String autoGenerate = 'إنشاء تلقائي';
  static const String autoGenerateDesc =
      'سيتم إنشاء فترات زمنية بناءً على ساعات العمل الأسبوعية';
  static const String numberOfWeeks = 'عدد الأسابيع';
  static const String weeks = 'أسابيع';
  static const String generate = 'إنشاء';
  static const String generated = 'تم إنشاء';
  static const String slots = 'فترات';
  static const String workingHours = 'ساعات العمل';
  static const String timeSlots = 'الفترات الزمنية';
  static const String noSlotsForDay = 'لا توجد فترات لهذا اليوم';
  static const String setWorkingHours = 'تحديد ساعات العمل';
  static const String setWorkingHoursDesc = 'حدد ساعات عملك لهذا اليوم';
  static const String setWorkingHoursFirst = 'يرجى تحديد ساعات العمل أولاً';
  static const String addTimeSlot = 'إضافة فترة';
  static const String startTime = 'وقت البدء';
  static const String endTime = 'وقت الانتهاء';
  static const String add = 'إضافة';
  static const String invalidTimeRange = 'نطاق زمني غير صالح';
  static const String slotAdded = 'تمت إضافة الفترة';
  static const String deleteSlot = 'حذف الفترة';
  static const String deleteSlotConfirm = 'هل أنت متأكد من حذف هذه الفترة؟';
  static const String slotDeleted = 'تم حذف الفترة';
  static const String available = 'متاح';
  static const String past = 'منتهي';
  static const String workingHoursSaved = 'تم حفظ ساعات العمل';
  static const String clearDay = 'مسح اليوم';
  static const String dayClear = 'تم مسح ساعات اليوم';

  // Therapist Portal - Analytics
  static const String revenue = 'الإيرادات';
  static const String sessionsThisMonth = 'جلسات هذا الشهر';
  static const String activeClients = 'العملاء النشطون';
  static const String rating = 'التقييم';
  static const String avgRating = 'متوسط التقييم';
  static const String responseTime = 'وقت الاستجابة';
  static const String completion = 'الإكمال';
  static const String rebooking = 'إعادة الحجز';
  static const String experienceHint = 'مثال: 5';

  // Therapist Portal - Bookings
  static const String bookings = 'الحجوزات';
  static const String dashboard = 'لوحة التحكم';
  static const String acceptBooking = 'قبول الحجز';
  static const String rejectBooking = 'رفض الحجز';
  static const String rejectBookingConfirm = 'هل أنت متأكد من رفض هذا الحجز؟';
  static const String optionalReason = 'السبب (اختياري)';
  static const String completeSession = 'إكمال الجلسة';
  static const String markNoShow = 'تسجيل عدم حضور';
  static const String sessionNotes = 'ملاحظات الجلسة';
  static const String clientInfo = 'معلومات العميل';
  static const String bookingDetails = 'تفاصيل الحجز';
  static const String bookingNotFound = 'لم يتم العثور على الحجز';
  static const String bookingAccepted = 'تم قبول الحجز';
  static const String bookingRejected = 'تم رفض الحجز';
  static const String sessionCompleted = 'تم إكمال الجلسة';
  static const String noPendingBookings = 'لا توجد حجوزات معلقة';
  static const String noConfirmedBookings = 'لا توجد حجوزات مؤكدة';
  static const String noCompletedBookings = 'لا توجد جلسات مكتملة';
  static const String noCancelledBookings = 'لا توجد حجوزات ملغية';
  static const String noBookingsYet = 'لا توجد حجوزات بعد';
  static const String enterCancellationReason = 'أدخل سبب الإلغاء';
  static const String pleaseEnterReason = 'يرجى إدخال السبب';
  static const String bookingCancelled = 'تم إلغاء الحجز';
  static const String completeSessionConfirm =
      'هل أنت متأكد من إكمال هذه الجلسة؟';
  static const String markNoShowConfirm = 'هل أنت متأكد من تسجيل عدم الحضور؟';
  static const String markedAsNoShow = 'تم تسجيل عدم الحضور';
  static const String notesSaved = 'تم حفظ الملاحظات';
  static const String saveNotes = 'حفظ الملاحظات';
  static const String addSessionNotes = 'أضف ملاحظات الجلسة...';
  static const String videoSession = 'جلسة فيديو';
  static const String audioSession = 'جلسة صوتية';
  static const String chatSession = 'جلسة نصية';
  static const String inPersonSession = 'جلسة حضورية';
  static const String duration = 'المدة';
  static const String minutes = 'دقيقة';
  static const String goBack = 'العودة';
  static const String cancellationReason = 'سبب الإلغاء';
  static const String rejectionReason = 'سبب الرفض';
  static const String confirmed = 'مؤكد';
  static const String noShow = 'لم يحضر';
  static const String awaitingPayment = 'في انتظار الدفع';
  static const String booked = 'تم الحجز';
  static const String accept = 'قبول';
  static const String decline = 'رفض';
  static const String callLabel = 'اتصال';
  static const String complete = 'إكمال';
  static const String audio = 'صوتي';
  static const String inPerson = 'حضوري';
  static const String last4WeeksTrend = 'اتجاه آخر 4 أسابيع';
  static const String sessionDetails = 'تفاصيل الجلسة';

  // Therapist Portal - Additional Strings
  static const String tellUsAboutYourself = 'أخبرنا عن نفسك';
  static const String pleaseEnterName = 'يرجى إدخال الاسم الكامل';
  static const String egClinicalPsychologist = 'مثال: أخصائي نفسي إكلينيكي';
  static const String pleaseEnterTitle = 'يرجى إدخال اللقب المهني';
  static const String bio = 'النبذة المهنية';
  static const String describeProfessionalBackground =
      'صف خلفيتك المهنية وخبراتك';
  static const String shareExpertise = 'شارك خبراتك ومهاراتك المهنية';
  static const String sessionInformation = 'معلومات الجلسة';
  static const String defineSessionDetails =
      'حدد تفاصيل ونوع الجلسات التي تقدمها';
  static const String sessionPrice = 'سعر الجلسة';
  static const String pleaseEnterPrice = 'يرجى إدخال السعر';
  static const String invalidPrice = 'السعر غير صحيح';
  static const String registrationReviewNotice =
      'ستتم مراجعة طلبك من قبل فريقنا. سنخطرك بقرارنا خلال يومي عمل.';
  static const String registrationStatus = 'حالة التسجيل';
  static const String registrationPending = 'التسجيل قيد الانتظار';
  static const String registrationApproved = 'تمت الموافقة على التسجيل';
  static const String registrationPendingDesc =
      'طلبك قيد المراجعة حالياً. سنقوم بتحديثك قريباً.';
  static const String registrationApprovedDesc =
      'تهانينا! تمت الموافقة على طلبك. يمكنك الآن الدخول إلى لوحة التحكم.';
  static const String registrationRejectedDesc =
      'للأسف، لم يتم قبول طلبك في الوقت الحالي.';
  static const String goToDashboard = 'الذهاب إلى لوحة التحكم';
  static const String previous = 'السابق';
  static const String sessionInPerson = 'جلسة حضورية';

  // Profile Edit Screen
  static const String tapToChangePhoto = 'اضغط لتغيير الصورة';
  static const String qualificationHint = 'مثال: دكتوراه في علم النفس السريري';
  static const String priceRequired = 'يرجى إدخال سعر الجلسة';
  static const String experienceRequired = 'يرجى إدخال سنوات الخبرة';
  static const String invalidExperience = 'قيمة الخبرة غير صحيحة';
  static const String availableForBookings = 'متاح للحجوزات';
  static const String profileNotFound = 'الملف الشخصي غير موجود';
  static const String nameRequired = 'يرجى إدخال اسمك';
  static const String youAreOnline = 'أنت متصل';
  static const String youAreOffline = 'أنت غير متصل';
  static const String expertiseSelect = 'اختر مجالات خبرتك';
  static const String noQualifications = 'لم يتم إضافة مؤهلات بعد';
  static const String sessionType = 'نوع الجلسة';

  // Engagement & Insights
  static const String moodTrend = 'تتبع المزاج';
  static const String streak = 'التتابع';
  static const String day = 'يوم';
  static const String days = 'أيام';
  static const String challenges = 'التحديات';
  static const String dailyChallenge = 'تحدي اليوم';
  static const String startChallenge = 'ابدأ';
  static const String skipChallenge = 'تخطي';
  static const String challengeCompleted = 'تم إكمال التحدي!';

  // Therapy Types
  static const String selectTherapyType = 'اختر نوع الاستشارة';
  static const String selectTherapyTypeSubtitle =
      'اختر النوع المناسب لاحتياجاتك';
  static const String therapyIndividual = 'إرشاد فردي';
  static const String therapyIndividualDesc = 'جلسات خاصة مع معالج نفسي معتمد';
  static const String therapyCouples = 'إرشاد زواجي';
  static const String therapyCouplesDesc =
      'لتحسين العلاقة وحل المشكلات الزوجية';
  static const String therapyTeen = 'إرشاد مراهقين';
  static const String therapyTeenDesc = 'دعم نفسي متخصص للفئة العمرية 13-18';
  static const String select = 'اختيار';
  static const String startTherapyJourney = 'ابدأ رحلة العلاج';
  static const String chooseRightSupport = 'اختر الدعم المناسب لك';

  // Intake Sheet
  static const String intakeTitle = 'ما الذي يأتي بك إلى هنا؟';
  static const String intakeSubtitle =
      'اختر المواضيع ذات الصلة لمساعدتنا في مطابقتك مع المعالج المناسب.';
  static const String intakeNoteLabel = 'هل يوجد أي شيء آخر تود إضافته؟';
  static const String intakeNoteHint = 'صف باختصار ما تمر به...';
  static const String notifyWhatsApp = 'الإخطار عبر الواتساب';
  static const String whatsappLaunchError = 'تعذر فتح تطبيق واتساب';
  static const String switchProcessMessage =
      'سنقوم بمعالجة طلبك واقتراح معالجين بديلين بناءً على تفضيلاتك المحدثة.';

  static const String specialtyFamily = 'العائلة';
  static const String specialtyWork = 'العمل';
  static const String specialtySleep = 'النوم';

  // Admin Sidebar & Navigation
  static const String sidebarMain = 'الرئيسية';
  static const String sidebarCommunication = 'التواصل';
  static const String sidebarInsights = 'الرؤى';
  static const String sidebarSystem = 'النظام';
  static const String sidebarUsers = 'المستخدمون';
  static const String sidebarClinicians = 'المعالجون';
  static const String sidebarAppointments = 'المواعيد';
  static const String sidebarSupportChat = 'دردشة الدعم';
  static const String sidebarReports = 'التقارير';
  static const String sidebarBilling = 'الفوترة';
  static const String sidebarDataManagement = 'إدارة البيانات';

  // Admin Profile Menu
  static const String administrator = 'مدير';
  static const String myProfile = 'ملفي الشخصي';
  static const String helpAndSupport = 'المساعدة والدعم';
  static const String signOut = 'تسجيل الخروج';

  // Admin Search
  static const String searchUsersCliniciansDot =
      'البحث عن مستخدمين، معالجين...';
  static const String noResultsFound = 'لم يتم العثور على نتائج';
  static const String labelPatient = 'مريض';
  static const String labelClinician = 'معالج';
  static const String labelAppointment = 'موعد';

  // Admin Settings
  static const String systemSettings = 'إعدادات النظام';
  static const String manageGlobalConfig = 'إدارة إعدادات التطبيق العامة';
  static const String systemStatus = 'حالة النظام';
  static const String appConfiguration = 'إعدادات التطبيق';
  static const String maintenanceMode = 'وضع الصيانة';
  static const String maintenanceModeDesc =
      'منع المستخدمين العاديين من الوصول للتطبيق';
  static const String therapistApplications = 'طلبات المعالجين';
  static const String therapistApplicationsDesc =
      'السماح للمستخدمين بالتقدم كمعالجين';
  static const String minimumAppVersion = 'الحد الأدنى لإصدار التطبيق';
  static const String minimumAppVersionDesc =
      'إجبار التحديث للمستخدمين الأقدم من هذا الإصدار';
  static const String supportEmailSetting = 'بريد الدعم الإلكتروني';
  static const String supportEmailDesc = 'عنوان الاتصال الظاهر للمستخدمين';
  static const String editTitle = 'تعديل';
  static const String settingSavedSuccess = 'تم حفظ الإعداد بنجاح';
  static const String errorSavingSetting = 'خطأ في حفظ الإعداد';
  static const String dailyQuotes = 'الاقتباسات اليومية';

  // User Bookings
  static const String scheduledSessionsAppearHere = 'ستظهر جلساتك المجدولة هنا';
  static const String pastSessionsArchivedHere =
      'سيتم أرشفة الجلسات السابقة هنا';

  // More Screen
  static const String themeLabel = 'المظهر';

  // ─── M5: Admin UX Strings ───────────────────────────────────────────

  // Admin Screen Titles
  static const String adminUsers = 'المستخدمون';
  static const String adminUsersOf = 'من';
  static const String adminUsersCount = 'مستخدم';
  static const String adminClinicians = 'المعالجون';
  static const String adminAppointments = 'المواعيد';
  static const String adminReports = 'التقارير';
  static const String adminReportsSubtitle = 'إنشاء وتصدير التقارير';
  static const String adminReportTemplates = 'قوالب التقارير';
  static const String adminCommunityModeration = 'إدارة المجتمع';
  static const String adminReviewModerate = 'مراجعة وإدارة منشورات المجتمع';
  static const String adminDataManagement = 'إدارة البيانات';
  static const String adminManageAppData = 'إدارة بيانات ومحتوى التطبيق';
  static const String adminFirestoreData = 'بيانات Firestore';
  static const String adminManageViaCMS = 'إدارة المحتوى عبر شاشات CMS';
  static const String adminUseCMSScreens = 'استخدم شاشات CMS المخصصة لإدارة:';
  static const String adminQuotesViaCMS = 'الاقتباسات - عبر CMS الاقتباسات';
  static const String adminContentViaCMS = 'المحتوى - عبر CMS المحتوى';
  static const String adminChallengesViaCMS = 'التحديات - عبر CMS التحديات';
  static const String adminUsersViaManagement =
      'المستخدمون - عبر إدارة المستخدمين';
  static const String adminTherapistsViaManagement =
      'المعالجون - عبر إدارة المعالجين';

  // Admin Actions
  static const String adminExport = 'تصدير';
  static const String adminRefresh = 'تحديث';
  static const String adminNewBooking = 'حجز جديد';
  static const String adminApprove = 'موافقة';
  static const String adminReject = 'رفض';
  static const String adminRefund = 'استرداد';
  static const String adminFlag = 'تعليم';
  static const String adminDelete = 'حذف';

  // Admin Placeholder Messages
  static const String adminFeatureComingSoon = 'هذه الميزة قيد التطوير';
  static const String adminExportComingSoon = 'ميزة التصدير قيد التطوير';
  static const String adminExportCsv = 'تصدير CSV';
  static const String adminNewBookingComingSoon =
      'ميزة الحجز الجديد قيد التطوير';

  // Admin Payment Actions
  static const String adminPaymentsOverview = 'نظرة عامة على المدفوعات';
  static const String adminPaymentApproved = 'تمت الموافقة على الدفعة';
  static const String adminPaymentRejected = 'تم رفض الدفعة';
  static const String adminRefundProcessed = 'تمت معالجة الاسترداد';
  static const String adminConfirmApprove = 'هل تريد الموافقة على هذه الدفعة؟';
  static const String adminConfirmReject = 'هل تريد رفض هذه الدفعة؟';
  static const String adminConfirmRefund = 'هل تريد استرداد هذه الدفعة؟';

  // Admin Billing & Therapist Payouts
  static const String adminSubscriptions = 'الاشتراكات';
  static const String adminTherapistInvoices = 'فواتير ومستحقات المعالجين';
  static const String adminThisWeek = 'هذا الأسبوع';
  static const String adminThisMonth = 'هذا الشهر';
  static const String adminDateRange = 'نطاق التاريخ';
  static const String adminPickDateRange = 'اختر نطاق التاريخ';
  static const String adminTotalRevenue = 'إجمالي الإيراد';
  static const String adminTherapistDues = 'مستحقات المعالجين';
  static const String adminAppCut = 'حصة التطبيق';
  static const String adminMaintenanceShare = 'الصيانة';
  static const String adminSessionsCount = 'الجلسات';
  static const String adminGross = 'الإجمالي';
  static const String adminTherapistShare = 'حصة المعالج';
  static const String adminClientLabel = 'العميل';
  static const String adminTherapistLabel = 'المعالج';
  static const String adminNoInvoicesFound = 'لا توجد فواتير في هذه الفترة';
  static const String adminPayoutSummary = 'ملخص مستحقات المعالجين';
  static const String adminRevenueSplit = 'تقسيم الإيرادات';
  static const String adminRevenueSplitDesc =
      'حدد نسبة المعالج والتطبيق والصيانة (يجب أن يكون المجموع 100%)';
  static const String adminTherapistPct = 'نسبة المعالج %';
  static const String adminAppPct = 'نسبة التطبيق %';
  static const String adminMaintenancePct = 'نسبة الصيانة %';
  static const String adminPercentMustTotal100 = 'يجب أن يكون مجموع النسب 100%';

  // Admin Payment Card (richer detail + Arabic status)
  static const String adminPaymentUserLabel = 'العميل';
  static const String adminPaymentMethodLabel = 'طريقة الدفع';
  static const String adminPaymentDateLabel = 'التاريخ';
  static const String adminPaymentReferenceLabel = 'رقم المرجع';
  static const String adminPaymentTxnLabel = 'رقم العملية';
  static const String adminPaymentUserIdLabel = 'معرّف المستخدم';
  static const String adminStatusCompleted = 'مكتمل';
  static const String adminStatusPending = 'قيد الانتظار';
  static const String adminStatusFailed = 'فاشل';
  static const String adminStatusRefunded = 'مسترد';
  static const String adminTabAll = 'الكل';
  static const String adminTabCompleted = 'مكتملة';
  static const String adminTabPending = 'قيد الانتظار';
  static const String adminTabFailed = 'فاشلة';

  // Admin Invoice Table (client-requested columns + search)
  static const String adminSearchByTherapistName = 'البحث باسم المعالج...';
  static const String adminColSubscriptionDate = 'تاريخ الاشتراك';
  static const String adminColAssignedTherapist = 'المعالج المخصص';
  static const String adminColTotalValue = 'قيمة الاشتراك الإجمالية';
  static const String adminNoMatchingInvoices = 'لا توجد فواتير مطابقة للبحث';

  // Admin Subscriptions DataTable columns (new — subscriptions view)
  static const String adminColUser = 'العميل';
  static const String adminColAmount = 'المبلغ';
  static const String adminColMethod = 'طريقة الدفع';
  static const String adminColStatus = 'الحالة';
  static const String adminColDate = 'التاريخ';
  static const String adminNoMatchingPayments = 'لا توجد مدفوعات مطابقة للبحث';
  static const String adminSearchSubscriptions = 'البحث بالاسم أو البريد...';

  // Admin Therapist-dues DataTable columns (new — payout summary table)
  static const String adminColTherapistName = 'المعالج';
  static const String adminColSessions = 'الجلسات';
  static const String adminColGross = 'الإجمالي';
  static const String adminColTherapistDue = 'حصة المعالج';
  static const String adminColAppShare = 'حصة التطبيق';
  static const String adminColMaintenance = 'الصيانة';

  // Admin Table Headers
  static const String adminTotal = 'الإجمالي';
  static const String adminToday = 'اليوم';
  static const String adminUpcoming = 'القادمة';
  static const String adminActive = 'نشط';
  static const String adminPending = 'معلق';

  // Admin Filter Labels
  static const String adminAll = 'الكل';
  static const String adminCompleted = 'مكتمل';
  static const String adminCancelled = 'ملغي';
  static const String adminSearchByClientName = 'البحث باسم العميل...';
  static const String adminSearchByNameOrEmail =
      'البحث بالاسم أو البريد الإلكتروني...';
  static const String adminAllRoles = 'جميع الأدوار';
  static const String adminAllStatus = 'جميع الحالات';
  static const String adminAllTypes = 'جميع الأنواع';

  // Admin Empty States
  static const String adminNoPaymentsFound = 'لم يتم العثور على مدفوعات';
  static const String adminNoUsersFound = 'لم يتم العثور على مستخدمين';
  static const String adminNoAppointmentsFound = 'لم يتم العثور على مواعيد';
  static const String adminAdjustFilters = 'حاول تعديل البحث أو الفلاتر';

  // Verification Screen
  static const String adminVerificationPending = 'معلق';
  static const String adminVerificationApproved = 'موافق عليه';
  static const String adminVerificationRejected = 'مرفوض';
  static const String adminVerificationAll = 'الكل';
  // Reports Screen
  static const String adminMonthlySummary = 'الملخص الشهري';
  static const String adminMonthlySummaryDesc =
      'نظرة عامة على الجلسات والإيرادات والمقاييس الرئيسية';
  static const String adminPatientActivity = 'نشاط المرضى';
  static const String adminPatientActivityDesc = 'تفاعل المرضى وسجل الجلسات';
  static const String adminClinicianReport = 'تقرير المعالجين';
  static const String adminClinicianReportDesc =
      'أداء المعالجين وتحليل حالات العمل';
  static const String adminFinancialReport = 'التقرير المالي';
  static const String adminFinancialReportDesc =
      'الإيرادات والمدفوعات وملخص الفواتير';
  static const String adminRiskAssessment = 'تقييم المخاطر';
  static const String adminRiskAssessmentDesc =
      'مستويات مخاطر المرضى وتحليل الاتجاهات';
  static const String adminCustomReport = 'تقرير مخصص';
  static const String adminCustomReportDesc = 'إنشاء تقرير مخصص بمقاييس محددة';
  static const String adminRecentReports = 'التقارير الأخيرة';
  static const String adminGenerating = 'جاري إنشاء';
  static const String adminCustomReportComingSoon =
      'أداة إنشاء التقارير المخصصة ستكون متاحة قريباً.';
  static const String adminGenerate = 'إنشاء';
  static const String adminDownload = 'تحميل';
  static const String adminView = 'عرض';
  static const String adminDaysAgo = 'أيام مضت';
  static const String adminYesterday = 'أمس';

  // ─── API Keys Settings ────────────────────────────────────────────────
  static const String apiKeysTitle = 'مفاتيح API';
  static const String apiKeysSubtitle = 'إدارة مفاتيح الخدمات الخارجية';
  static const String openaiApiKey = 'مفتاح OpenAI';
  static const String openaiApiKeyDesc =
      'يُستخدم لخدمة الدردشة الذكية (GPT-4o)';
  static const String geminiApiKey = 'مفتاح Gemini';
  static const String geminiApiKeyDesc =
      'يُستخدم لمساعد الذكاء الاصطناعي في لوحة الإدارة';
  static const String zegoAppId = 'معرّف تطبيق ZegoCloud';
  static const String zegoAppIdDesc = 'معرّف التطبيق لمكالمات الفيديو';
  static const String zegoAppSign = 'توقيع تطبيق ZegoCloud';
  static const String zegoAppSignDesc = 'توقيع التطبيق لمكالمات الفيديو';
  static const String zegoToken = 'رمز ZegoCloud';
  static const String zegoTokenDesc = 'رمز المصادقة لمكالمات الفيديو (اختياري)';
  static const String fcmVapidKey = 'مفتاح FCM VAPID';
  static const String fcmVapidKeyDesc = 'مفتاح الإشعارات الفورية للويب';
  static const String paypalClientId = 'معرّف عميل PayPal';
  static const String paypalClientIdDesc =
      'معرّف العميل لتطبيق PayPal REST — يجب أن يطابق بيئة PayPal المهيّأة على الخادم';
  static const String paypalSecret = 'مفتاح PayPal السري';
  static const String paypalSecretDesc =
      'المفتاح السري لتطبيق PayPal REST — للمشرفين فقط ولا يظهر للمستخدمين';
  static const String freemiusSecretKey = 'مفتاح Freemius السري';
  static const String freemiusSecretKeyDesc =
      'المفتاح السري للمنتج في Freemius (Settings → Keys) — يُستخدم للتحقق من توقيع الويبهوك. خطأ بحرف واحد يوقف تفعيل الاشتراكات';
  static const String freemiusBearerToken = 'رمز Freemius (Bearer)';
  static const String freemiusBearerTokenDesc =
      'رمز الوصول لواجهة Freemius API — يُستخدم لإنشاء روابط الدفع والتحقق منها';
  static const String freemiusProductId = 'معرّف منتج Freemius';
  static const String freemiusProductIdDesc =
      'رقم المنتج في Freemius (مثال: 29606)';
  static const String apiKeyConfigured = 'مُعدّ';
  static const String apiKeyNotConfigured = 'غير مُعدّ';
  static const String apiKeysSaved = 'تم حفظ مفاتيح API بنجاح';
  static const String apiKeysError = 'خطأ في حفظ مفاتيح API';
  static const String apiKeyReveal = 'إظهار';
  static const String apiKeyHide = 'إخفاء';
  static const String saveAllKeys = 'حفظ جميع المفاتيح';

  // Crisis Detection
  static const String crisisYouMatter = 'أنت مهم وحياتك ذات قيمة';
  static const String crisisNotAlone =
      'لست وحدك. هناك أشخاص يريدون مساعدتك ودعمك في هذا الوقت الصعب.';
  static const String crisisHelplines = 'خطوط المساعدة الطارئة';
  static const String crisisInAppHelp = 'المساعدة داخل التطبيق';
  static const String crisisInAppHelpDesc =
      'يمكنك التواصل مع معالج مرخص من خلال التطبيق في أي وقت.';
  static const String crisisAcknowledge = 'فهمت، شكراً';
  static const String crisisBannerMessage =
      'وضع الأزمة نشط. الدردشة معطلة مؤقتاً لسلامتك.';
  static const String crisisGetHelp = 'احصل على المساعدة';
  static const String crisisAlerts = 'تنبيهات الأزمات';
  static const String crisisAlertsTitle = 'إدارة تنبيهات الأزمات';
  static const String crisisActiveAlerts = 'التنبيهات النشطة';
  static const String crisisAllAlerts = 'جميع التنبيهات';
  static const String crisisNoActiveAlerts = 'لا توجد تنبيهات أزمات نشطة';
  static const String crisisNoAlerts = 'لا توجد تنبيهات';
  static const String crisisAlertActions = 'إجراءات التنبيه';
  static const String crisisSeverity = 'الشدة';
  static const String crisisStatus = 'الحالة';
  static const String crisisAcknowledgeAction = 'تأكيد الاستلام';
  static const String crisisAssignTherapist = 'تعيين معالج';
  static const String crisisResolve = 'حل المشكلة';
  static const String crisisFalsePositive = 'إنذار كاذب';
  static const String crisisResolutionNotes = 'ملاحظات الحل (اختياري)';
  static const String crisisMatchedKeywords = 'الكلمات المطابقة';
  static const String crisisSourceAiChat = 'دردشة الذكاء الاصطناعي';
  static const String crisisSourceCommunity = 'المجتمع';
  static const String crisisSourceMoodLog = 'سجل المزاج';

  // Call History
  static const String callHistory = 'سجل المكالمات';
  static const String missedCall = 'مكالمة فائتة';
  static const String incomingCall = 'مكالمة واردة';
  static const String outgoingCall = 'مكالمة صادرة';
  static const String callDuration = 'مدة المكالمة';
  static const String noCallHistory = 'لا يوجد سجل مكالمات';
  static const String noCallHistoryDesc = 'ستظهر مكالماتك هنا';
  static const String callDeclined = 'مكالمة مرفوضة';
  static const String callRinging = 'جاري الاتصال';
  static const String callingUser = 'جاري الاتصال بـ';
  static const String incomingCallFrom = 'مكالمة واردة من';

  // Chat & Messaging - Missing translations
  static const String supportTeam = 'فريق الدعم';
  static const String offlineStatus = 'غير متصل';
  static const String availableStatus = 'متصل';
  static const String onlineStatus = 'متصل';
  static const String humanEscalation = 'شخص حقيقي';
  static const String talkToHuman = 'تحدث مع شخص حقيقي';
  static const String chooseConnection = 'اختر من تريد التواصل معه';
  static const String generalInquiries = 'للاستفسارات العامة ودعم التطبيق';
  static const String yourTherapist = 'معالجك';
  static const String chooseAsMyTherapist = 'اختر كمعالجي';
  static const String switchToThisTherapist = 'غيّر إلى هذا المعالج';
  static const String confirmChooseTherapistTitle = 'تأكيد الاختيار';
  static const String confirmChooseTherapistBody =
      'هل تريد اختيار هذا المعالج؟ سيبدأ التواصل معه مباشرةً.';
  static const String confirmSwitchTherapistTitle = 'تغيير المعالج';
  static const String confirmSwitchTherapistBody =
      'هل تريد التبديل إلى هذا المعالج؟ سيتم أرشفة محادثتك السابقة.';
  static const String requiresActiveBooking = 'يتطلب حجزاً نشطاً';
  static const String shareConversationContext = 'مشاركة سياق المحادثة';
  static const String helpUnderstandSituation = 'ساعدهم على فهم وضعك';
  static const String bookTherapistSession = 'احجز جلسة مع معالج';
  static const String selectATherapist = 'اختر معالجاً';
  static const String bookingPending = 'الحجز قيد الانتظار';
  static const String sessionConfirmed = 'الجلسة مؤكدة';
  static const String previousSession = 'جلسة سابقة';
  static const String pleaseLoginToContactSupport =
      'يرجى تسجيل الدخول للتواصل مع الدعم';
  static const String usuallyRespondsInHours = 'يرد عادة خلال ساعات قليلة';
  static const String startConversation = 'ابدأ محادثة';
  static const String sendMessageSupportWillRespond =
      'أرسل رسالة وسيرد فريق الدعم في أقرب وقت ممكن.';
  static const String typeYourMessage = 'اكتب رسالتك...';
  static const String chatsWithTherapistsAppearHere =
      'محادثاتك مع المعالجين ستظهر هنا';
  static const String unableToLoadMessages = 'تعذر تحميل الرسائل';
  static const String connectWithCareTeam = 'تواصل مع فريق الرعاية';
  static const String searchConversations = 'البحث في المحادثات...';
  static const String startTheConversation = 'ابدأ المحادثة...';
  static const String connectingWithTherapist = 'جاري التوصيل بمعالج...';
  static const String pleaseWait = 'يرجى الانتظار';
  static const String benefitFromProfessional =
      'لاحظنا أنك قد تستفيد من التحدث مع متخصص';
  static const String requestingTherapist = 'جاري طلب معالج...';
  static const String sessionTransferredTo = 'تم تحويل الجلسة إلى';
  static const String connectedWithTherapist = 'تم توصيلك بمعالج';
  static const String inSessionWith = 'في جلسة مع';
  static const String therapistSessionInProgress = 'جلسة المعالج جارية';
  static const String therapistSessionEnded = 'انتهت جلسة المعالج';
  static const String therapistRequestExpired = 'انتهت مهلة طلب المعالج';
  static const String therapistRequestCancelled = 'تم إلغاء طلب المعالج';
  static const String couldNotStartChat =
      'تعذر بدء المحادثة الآن. يرجى المحاولة مرة أخرى.';
  static const String failedToClearChat =
      'فشل مسح المحادثة. يرجى المحاولة مرة أخرى.';
  static const String clearChat = 'مسح المحادثة';
  static const String clearChatConfirmMessage =
      'سيتم حذف جميع رسائل المحادثة نهائياً. هل تريد المتابعة؟';
  static const String failedToDeleteChat =
      'فشل حذف المحادثة. يرجى المحاولة مرة أخرى.';
  static const String failedToInitiateCall = 'فشل بدء المكالمة';
  static const String callNotifications = 'إشعارات المكالمات';
  static const String reportEmergency = 'الإبلاغ عن حالة طوارئ';
  static const String emergencyFlagConfirm =
      'هل أنت متأكد أنك تريد تسجيل هذه الجلسة كحالة طوارئ؟ سيتم تنبيه فريق الإدارة فوراً.';
  static const String emergencyAlertSent =
      'تم إرسال تنبيه الطوارئ إلى فريق الإدارة.';
  static const String typeAMessage = 'اكتب رسالة...';
  static const String therapistIsTyping = 'المعالج يكتب...';
  static const String refreshingSubscription = 'جاري تحديث حالة الاشتراك...';
  static const String upgradeToPremiumToReply =
      'قم بالترقية إلى بريميوم للرد على معالجك.';
  static const String unlockChatAccess = 'فتح الوصول للمحادثة';
  static const String pleaseLoginToViewMessages =
      'يرجى تسجيل الدخول لعرض الرسائل';
  static const String errorLoadingMessages = 'خطأ في تحميل الرسائل';
  static const String ensureFirestoreIndexes = 'تأكد من نشر فهارس Firestore';
  static const String manageOngoingSessions = 'إدارة الجلسات الجارية';
  static const String searchPatients = 'البحث عن مرضى...';
  static const String noMessagesYet = 'لا توجد رسائل بعد';
  static const String clientsWillAppearHere = 'عندما يراسلك العملاء، ستظهر هنا';
  static const String myPatients = 'مرضاي';
  static const String allChats = 'كل المحادثات';
  static const String unread = 'غير مقروءة';
  static const String urgent = 'عاجلة';
  static const String scheduled = 'مجدولة';
  static const String typing = 'يكتب...';
  static const String licensedTherapist = 'معالج مرخص';
  static const String viewProfile = 'عرض الملف الشخصي';
  static const String viewBookings = 'عرض الحجوزات';
  static const String archiveChat = 'أرشفة المحادثة';
  static const String failedToLoadAvailableTimes = 'فشل تحميل الأوقات المتاحة';
  static const String noAvailableSlots = 'لا توجد أوقات متاحة لهذا التاريخ';
  static const String primaryComplaint = 'الشكوى الأساسية';
  static const String lowDays = 'أيام منخفضة';
  static const String noMoodDataAvailable = 'لا توجد بيانات مزاج متاحة';
  static const String showLess = 'عرض أقل';
  static const String showMore = 'عرض المزيد';
  static const String startsIn = 'يبدأ في';
  static const String remaining = 'متبقي';
  static const String contextSharedWithSupport =
      'تمت مشاركة سياق محادثتك مع الذكاء الاصطناعي مع الدعم.';
  static const String general = 'عام';
  static const String supportWelcomeMessage =
      'نحن هنا لمساعدتك. أرسل رسالة للبدء مع فريق دعم سند.';
  static const String therapistWelcomeMessage =
      'معالجك هنا لدعمك. أرسل رسالة لبدء جلستك.';
  static const String yearsOld = 'سنة';
  static const String sessionCompletedSuccessfully = 'تم إكمال الجلسة بنجاح';
  static const String actualDuration = 'المدة الفعلية';
  static const String callEnded = 'انتهت المكالمة';

  // AI Personas
  static const String personaCompanion = 'الرفيق';
  static const String personaCompanionDesc = 'يستمع باهتمام ويتفهم مشاعرك';
  static const String personaCoach = 'المدرب';
  static const String personaCoachDesc = 'يحفّزك على خطوات صغيرة';
  static const String personaCbt = 'معالج CBT';
  static const String personaCbtDesc = 'يساعدك على إعادة صياغة الأفكار';
  static const String personaMindfulness = 'الإرشاد الذهني';
  static const String personaMindfulnessDesc = 'تأمل وتأريض وتنفّس';
  static const String personaCrisis = 'رفيق الأزمات';
  static const String personaCrisisDesc = 'حضور آمن مع موارد الطوارئ';
  static const String aiMode = 'وضع الذكاء الاصطناعي';

  // Extended pattern analyzer labels
  static const String timeOfDay = 'حسب وقت اليوم';
  static const String dayOfWeek = 'حسب يوم الأسبوع';
  static const String testTrajectory = 'اتجاه نتائج الاختبارات';
  static const String bookingImpact = 'أثر الجلسات على المزاج';
  static const String contentEngagement = 'أثر تفاعلك مع المحتوى';
  static const String loggingGap = 'أطول فترة بدون تسجيل';
  static const String noteSentiment = 'لهجة ملاحظاتك';
  static const String morning = 'صباح';
  static const String afternoon = 'بعد الظهر';
  static const String evening = 'مساء';
  static const String night = 'ليل';

  // AI Analytics screen
  static const String aiAnalytics = 'تحليلات الذكاء الاصطناعي';
  static const String analyzeAll = 'تحليل الجميع';
  static const String activeLoggers7d = 'نشط آخر 7 أيام';
  static const String highRiskCount = 'المخاطر العالية';
  static const String criticalRiskCount = 'المخاطر الحرجة';
  static const String lastMood = 'آخر مزاج';
  static const String totalEntries = 'مجموع الإدخالات';
  static const String loadMore = 'تحميل المزيد';

  // User block/delete actions
  static const String blockUser = 'حظر المستخدم';
  static const String unblockUser = 'إلغاء الحظر';
  static const String deleteUser = 'حذف المستخدم';
  static const String deleteUserConfirm =
      'هذا الإجراء سيحذف المستخدم وجميع بياناته نهائياً (المزاج، الاختبارات، التقارير). الجلسات ستلغى. لا يمكن التراجع.';
  static const String blockUserConfirm =
      'هل تريد حظر هذا المستخدم؟ لن يتمكن من تسجيل الدخول.';
  static const String unblockUserConfirm = 'هل تريد إلغاء حظر هذا المستخدم؟';
  static const String iUnderstand = 'أفهم';
  static const String userBlocked = 'تم حظر المستخدم';
  static const String userUnblocked = 'تم إلغاء الحظر';
  static const String userDeleted = 'تم حذف المستخدم';
  static const String deleting = 'جاري الحذف...';

  // Multi-language therapist field labels
  static const String nameInArabic = 'الاسم بالعربية';
  static const String nameInEnglish = 'الاسم بالإنجليزية';
  static const String nameInFrench = 'الاسم بالفرنسية';
  static const String bioInArabic = 'السيرة بالعربية';
  static const String bioInEnglish = 'السيرة بالإنجليزية';
  static const String bioInFrench = 'السيرة بالفرنسية';
  static const String titleInArabic = 'المسمى الوظيفي بالعربية';
  static const String titleInEnglish = 'المسمى الوظيفي بالإنجليزية';
  static const String titleInFrench = 'المسمى الوظيفي بالفرنسية';
  static const String atLeastOneLanguageRequired =
      'يجب إدخال الاسم بلغة واحدة على الأقل';

  // Therapist assignment (admin)
  static const String assignedTherapist = 'المعالج المخصص';
  static const String selectTherapist = 'اختر معالجاً...';
  static const String noApprovedTherapists = 'لا يوجد معالجين معتمدين';
  static const String failedLoadTherapists = 'فشل تحميل المعالجين';
  static const String assign = 'تعيين';
  static const String change = 'تغيير';
  static const String remove = 'إزالة';
  static const String assignedTherapistSuccess = 'تم تعيين المعالج';
  static const String removeTherapistSuccess = 'تم إلغاء تعيين المعالج';

  // Assigned patients (therapist view)
  static const String myAssignedPatients = 'المشتركين المخصصين';
  static const String noAssignedPatients = 'لا يوجد مشتركين مخصصين';
  static const String noAssignedPatientsHint =
      'عندما يخصصك الأدمن لمستخدم، سيظهر هنا';
  static const String chatNotCreated = 'لم يتم إنشاء المحادثة بعد';
  static const String joinedPrefix = 'انضم في';

  // Therapist patient detail screen
  static const String tabOverview = 'نظرة عامة';
  static const String tabMood = 'المزاج';
  static const String tabTests = 'الاختبارات';
  static const String tabSessions = 'الجلسات';
  static const String latestMood = 'آخر مزاج';
  static const String latestTest = 'آخر اختبار';
  static const String completedSessions = 'الجلسات المكتملة';
  static const String moodEntriesCount = 'تسجيلات المزاج';
  static const String testResultsCount = 'نتائج الاختبارات';
  static const String noMoodEntriesYet = 'لا توجد تسجيلات مزاج بعد';
  static const String noTestResultsYet = 'لا توجد نتائج اختبارات بعد';
  static const String noSessionsYet = 'لا توجد جلسات بعد';
  static const String noUpcomingSession = 'لا توجد جلسة قادمة';
  static const String patientNotFound = 'المريض غير موجود';
  static const String signInRequired = 'يجب تسجيل الدخول';
  static const String lastSeenJustNow = 'متصل قبل قليل';
  static const String lastSeenMinutesAgo = 'منذ {n} دقيقة';
  static const String lastSeenHoursAgo = 'منذ {n} ساعة';
  static const String lastSeenDaysAgo = 'منذ {n} يوم';
  static const String navPatients = 'المرضى';
  static const String noDataAvailable = 'لا توجد بيانات متاحة';
  static const String typingIndicator = 'يكتب...';
  static const String therapistAssignmentWelcomeTemplate =
      'مرحباً {userName}، أنا {therapistName}، معالجك. لا تتردد في التواصل معي في أي وقت — أنا هنا لدعمك.';
  static const String therapistAssignedNotifTitle = 'تم تعيين معالج لك';
  static const String therapistAssignedNotifBody =
      'تم تعيين {therapistName} كمعالج لك. يمكنك بدء المحادثة معه الآن.';
  static const String maintenanceTitle = 'التطبيق تحت الصيانة';
  static const String maintenanceBody =
      'نأسف على الإزعاج، نحن نجري حالياً بعض التحسينات الضرورية لضمان تقديم أفضل تجربة دعم ممكنة لك. فريقنا يعمل بكل طاقته لنعود إليك في أسرع وقت ممكن. إذا كان لديك أي استفسار، يمكنك التواصل معنا عبر البريد الالكتروني: ‎support@sanadtherapy.com‎. شكراً لثقتك و رحابة صدرك.';
  static const String maintenanceEndedTitle = 'تمت العودة';
  static const String maintenanceEndedBody =
      'انتهت أعمال الصيانة بنجاح. يمكنك الآن استخدام كافة مميزات التطبيق بشكل طبيعي. شكراً لكونك جزءاً من مجتمعنا..!';
  static const String notifyWhenBack = 'نبهني عند العودة';
  static const String notifySubscribed = 'تم التسجيل للإشعار';
  static const String notifyAllOnMaintenanceEnd = 'إرسال إشعار العودة للجميع';
  static const String maintenanceActive = 'وضع الصيانة نشط';
  static const String maintenanceWillBlockUsers =
      'سيمنع المستخدمين من الوصول للتطبيق';

  // Force update screen
  static const String forceUpdateTitle = 'تحديث مطلوب';
  static const String forceUpdateBody =
      'صدر تحديث جديد لتطبيق سند. اضغط على "تحديث الآن" لتثبيت أحدث إصدار من '
      'متجر Play أو App Store، ثم أغلق التطبيق وأعد فتحه للمتابعة.';
  static const String forceUpdateButton = 'تحديث الآن';

  // Soft (optional, dismissible) update prompt
  static const String updateAvailableTitle = 'يتوفر تحديث جديد';
  static const String updateAvailableBody =
      'نسخة أحدث من تطبيق سند متوفرة الآن. ننصح بالتحديث للحصول على آخر التحسينات والإصلاحات.';
  static const String updateNow = 'تحديث الآن';
  static const String updateLater = 'لاحقاً';
  static const String checkForUpdate = 'البحث عن تحديث';
  static const String checkForUpdateSubtitle = 'تأكد من أنك على آخر إصدار';
  static const String checkingForUpdate = 'جارٍ البحث عن تحديث...';
  static const String alreadyUpToDate = 'أنت على آخر إصدار';
  static const String updateCheckFailed =
      'تعذّر البحث عن تحديث. حاول لاحقاً أو افتح المتجر.';

  // App Gates section
  static const String appGatesSectionTitle = 'بوابات الوصول';
  static const String appGatesSectionWarning =
      'هذه الإعدادات تؤثر على جميع المستخدمين فوراً.';
  static const String maintenanceEnableConfirmTitle = 'تفعيل وضع الصيانة؟';
  static const String maintenanceEnableConfirmBody =
      'سيتم منع كافة المستخدمين من الوصول للتطبيق وإعادة توجيههم لشاشة الصيانة حتى تقوم بإيقاف الوضع.';
  static const String minVersionConfirmTitle = 'تطبيق الحد الأدنى الجديد؟';
  static const String minVersionConfirmBody =
      'كل مستخدم على نسخة أقدم سيرى شاشة تحديث إجباري حتى يحدّث التطبيق.';
  static const String paymentTestMode = 'وضع الدفع التجريبي';
  static const String paymentTestModeDesc =
      'تشغيل مدفوعات البطاقة في وضع الاختبار — لا يتم سحب أي مبلغ حقيقي. أوقفه للمدفوعات الحقيقية.';
  static const String paymentTestEnableConfirmTitle =
      'تفعيل وضع الدفع التجريبي؟';
  static const String paymentTestEnableConfirmBody =
      'أثناء تفعيل وضع الاختبار، لن يتم سحب أي مبلغ من العملاء الحقيقيين. استخدمه فقط للتحقق من عملية الدفع ثم أوقفه.';
  static const String paypalVisibility = 'إظهار PayPal';
  static const String paypalVisibilityDesc =
      'إظهار أو إخفاء خيار PayPal في شاشة الدفع. أوقفه لإخفاء PayPal عن المستخدمين.';
  static const String googlePayVisibility = 'إظهار Google Pay / Apple Pay';
  static const String googlePayVisibilityDesc =
      'إظهار أو إخفاء خيار المحفظة (Google Pay على أندرويد و Apple Pay على iOS) في شاشة الدفع. مُخفى افتراضياً.';
  static const String minVersionInvalid = 'صيغة الإصدار غير صحيحة. مثال: 1.2.3';
  static const String notifyUpdatePrompt =
      'هل تريد إرسال إشعار لجميع المستخدمين بتوفّر تحديث جديد؟';
  static const String notifyUpdateTitle = 'تحديث جديد متاح';
  static const String notifyUpdateBody =
      'يتوفّر إصدار جديد من تطبيق سند. يرجى التحديث للحصول على آخر الميزات.';
  static const String notifyUpdateSent = 'تم إرسال إشعار التحديث للمستخدمين';
  static const String currentPublishedVersion = 'النسخة المنشورة حالياً';
  static const String settingsLoadFailed = 'تعذّر تحميل الإعدادات';
  static const String settingsSaveFailed = 'تعذّر حفظ الإعداد';

  // Support trial paywall
  static const String supportTrialEnded =
      'لقد انتهت رسائل باقة التعارف المجانية… اشترك لمتابعة الدردشة غير المحدودة';
  static const String subscribeToContinue = 'اشترك للمتابعة';
  static const String report =
      'إبلاغ';
  static const String reportPost =
      'الإبلاغ عن المنشور';
  static const String reportComment =
      'الإبلاغ عن التعليق';
  static const String reportReasonSpam =
      'محتوى مزعج';
  static const String reportReasonHarassment =
      'تحرش أو إساءة';
  static const String reportReasonSelfHarm =
      'إيذاء النفس أو محتوى خطير';
  static const String reportReasonInappropriate =
      'محتوى غير لائق';
  static const String reportReasonOther =
      'سبب آخر';
  static const String reportThanks =
      'شكرًا لك، يراجع فريقنا البلاغات خلال 24 ساعة';
  static const String reportFailed =
      'تعذر إرسال البلاغ، حاول مرة أخرى';
  static const String blockedUsers =
      'المستخدمون المحظورون';
  static const String noBlockedUsers =
      'لا يوجد مستخدمون محظورون';
  static const String blockedUserLabel =
      'مستخدم محظور';
  static const String communityRulesTitle =
      'قواعد المجتمع';
  static const String communityRulesBody =
      'لا نتسامح مطلقًا مع المحتوى المسيء أو المستخدمين المسيئين. يُحظر التحرش والكراهية والتهديد والمحتوى الجنسي والترويج لإيذاء النفس والرسائل المزعجة. تتم إزالة المحتوى المخالف وحذف حسابات المخالفين. احترم الآخرين وساهم في بيئة آمنة وداعمة.';
  static const String communityRulesAgree =
      'أوافق';
  static const String blockUserCommunityConfirm =
      'لن ترى منشورات هذا المستخدم أو تعليقاته بعد الآن. يمكنك إلغاء الحظر من قائمة المحظورين.';
}

// ─── Loading / Error / Empty State Strings ──────────────────────────────
class AppStringsAsync {
  static const String loadingPosts = 'جاري تحميل المنشورات...';
  static const String loadingContent = 'جاري تحميل المحتوى...';
  static const String loadingData = 'جاري تحميل البيانات...';
  static const String errorLoadingPosts = 'حدث خطأ في تحميل المنشورات';
  static const String tapToRetry = 'اضغط لإعادة المحاولة';
  static const String pullToRefresh = 'اسحب للتحديث';
  static const String noPostsInCategory = 'لا توجد منشورات في هذه الفئة';
  static const String loadingMore = 'جاري تحميل المزيد...';
  static const String noDataAvailable = 'لا توجد بيانات متاحة';
}
