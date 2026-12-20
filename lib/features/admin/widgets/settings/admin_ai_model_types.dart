/// Metadata for each vetted Gemini model allowed by `functions/lib/aiConfig.js`.
class GeminiModelOption {
  final String id;
  final String labelAr;
  final String helperAr;

  const GeminiModelOption({
    required this.id,
    required this.labelAr,
    required this.helperAr,
  });
}

const List<GeminiModelOption> kAllowedGeminiModels = [
  GeminiModelOption(
    id: 'gemini-4-helium',
    labelAr: 'الأحدث والأكثر ذكاءً (موصى به)',
    helperAr: 'نموذج Gemini 4 Helium سريع ودقيق للمحادثة الذكية والتقارير',
  ),
  GeminiModelOption(
    id: 'gemini-4-hydrogen',
    labelAr: 'قدرات تحليل أعلى',
    helperAr: 'تحليل أعمق للمحادثات والتقارير الشاملة بتكلفة أعلى',
  ),
  GeminiModelOption(
    id: 'gemini-3.8-flash',
    labelAr: 'سريع ومتوازن',
    helperAr: 'سريع ومتوازن للمحادثة الذكية والتقارير بتكلفة معتدلة',
  ),
  GeminiModelOption(
    id: 'gemini-2.5-flash',
    labelAr: 'اقتصادي ومستقر (احتياطي)',
    helperAr: 'يعمل تلقائياً عند انشغال النموذج الأساسي بتكلفة اقتصادية',
  ),
  GeminiModelOption(
    id: 'gemini-2.5-flash-lite',
    labelAr: 'خفيف جداً للتصنيف',
    helperAr: 'أسرع استجابة وأقل تكلفة للتصنيف والمهام القصيرة',
  ),
];

const String kDefaultPrimaryGeminiModel = 'gemini-4-helium';
const String kDefaultFallbackGeminiModel = 'gemini-2.5-flash';
const String kDefaultClassifierGeminiModel = 'gemini-2.5-flash-lite';

/// Structured diagnostic outcome returned by `testAiConnection`.
class AdminAiProbeResult {
  final bool ok;
  final String? activeModel;
  final bool fallbackUsed;
  final int latencyMs;
  final String? checkedAt;
  final String? errorCode;
  final String arabicMessage;

  const AdminAiProbeResult({
    required this.ok,
    required this.activeModel,
    required this.fallbackUsed,
    required this.latencyMs,
    this.checkedAt,
    this.errorCode,
    required this.arabicMessage,
  });

  factory AdminAiProbeResult.fromMap(Map<String, dynamic> map) {
    final ok = map['ok'] == true;
    final activeModel = (map['activeModel'] as String?)?.trim();
    final fallbackUsed = map['fallbackUsed'] == true;
    final rawLatency = map['latencyMs'];
    final latencyMs = rawLatency is num ? rawLatency.round() : 0;
    final checkedAt = (map['checkedAt'] as String?)?.trim();
    final errorCode = (map['errorCode'] as String?)?.trim();
    final rawMsg = (map['arabicMessage'] as String?)?.trim();

    return AdminAiProbeResult(
      ok: ok,
      activeModel: (activeModel != null && activeModel.isNotEmpty)
          ? activeModel
          : null,
      fallbackUsed: fallbackUsed,
      latencyMs: latencyMs,
      checkedAt: checkedAt,
      errorCode: errorCode,
      arabicMessage: (rawMsg != null && rawMsg.isNotEmpty)
          ? rawMsg
          : arabicMessageForAiErrorCode(errorCode),
    );
  }
}

/// Maps structured `errorCode` values from `functions/lib/aiConfig.js` into
/// calm, actionable Arabic guidance with zero raw English stack dumps.
String arabicMessageForAiErrorCode(String? errorCode) {
  switch ((errorCode ?? '').trim().toLowerCase()) {
    case 'missing_api_key':
      return 'مفتاح Gemini API غير مضاف بعد. أضف مفتاح Gemini أولاً من الأعلى ثم أعد الاختبار.';
    case 'invalid_key':
      return 'مفتاح Gemini API غير صالح أو لا يملك الصلاحيات المطلوبة. تحقق من المفتاح ثم أعد الاختبار.';
    case 'model_unavailable':
      return 'النموذج المحدد غير متاح حالياً لدى Google AI. جرّب اختيار نموذج آخر من القائمة.';
    case 'quota_exceeded':
      return 'تم تجاوز الحصة أو رصيد Gemini API. تحقق من الفوترة أو حاول مجدداً بعد قليل.';
    case 'timeout':
      return 'انتهت مهلة الاتصال بخدمة Gemini (15 ثانية). تحقق من الشبكة ثم أعد المحاولة.';
    default:
      return 'تعذر الاتصال بخدمة الذكاء الاصطناعي حالياً. يرجى إعادة الاختبار بعد قليل.';
  }
}
