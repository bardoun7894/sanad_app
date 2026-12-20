import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'admin_ai_model_types.dart';

/// Loading placeholder while fetching `system_settings/ai_config`.
class AdminAiConfigLoadingBox extends StatelessWidget {
  final Color surfaceAlt;
  final Color border;
  final Color textSecondary;

  const AdminAiConfigLoadingBox({
    super.key,
    required this.surfaceAlt,
    required this.border,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('admin_ai_config_loading'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      decoration: BoxDecoration(
        color: surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'جاري تحميل إعدادات الذكاء الاصطناعي...',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
              color: textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Vetted Gemini model dropdown with LTR code pill inside Arabic RTL layout.
class AdminAiModelDropdownField extends StatelessWidget {
  final Key dropdownKey;
  final String label;
  final String value;
  final bool isOwner;
  final ValueChanged<String?>? onChanged;
  final bool isDark;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;

  const AdminAiModelDropdownField({
    super.key,
    required this.dropdownKey,
    required this.label,
    required this.value,
    required this.isOwner,
    required this.onChanged,
    required this.isDark,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
  });

  GeminiModelOption _optionFor(String modelId) {
    return kAllowedGeminiModels.firstWhere(
      (m) => m.id == modelId,
      orElse: () => kAllowedGeminiModels.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final option = _optionFor(value);
    final pillFg = isDark ? const Color(0xFF99F6E4) : const Color(0xFF0F766E);

    Widget dropdown = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: dropdownKey,
            initialValue: value,
            isExpanded: true,
            onChanged: onChanged,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              filled: true,
              fillColor: isDark ? const Color(0xFF151B2B) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: border),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: border.withValues(alpha: 0.7)),
              ),
            ),
            dropdownColor: isDark ? const Color(0xFF151B2B) : Colors.white,
            items: kAllowedGeminiModels.map((item) {
              return DropdownMenuItem<String>(
                value: item.id,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary
                            .withValues(alpha: isDark ? 0.25 : 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          item.id,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0,
                            color: pillFg,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.labelAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 0,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 5),
          Text(
            option.helperAr,
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0,
              color: textSecondary,
            ),
          ),
        ],
      ),
    );

    if (!isOwner) {
      dropdown = Tooltip(message: 'متاح للمالك فقط', child: dropdown);
    }
    return dropdown;
  }
}

/// 5-State Diagnostic Status Banner for `AdminAiModelCard`.
class AdminAiDiagnosticBanner extends StatelessWidget {
  final bool isDark;
  final bool testingConnection;
  final bool showSlowHint;
  final bool configuredInDb;
  final String primaryModel;
  final AdminAiProbeResult? probeResult;
  final VoidCallback onRetry;

  const AdminAiDiagnosticBanner({
    super.key,
    required this.isDark,
    required this.testingConnection,
    required this.showSlowHint,
    required this.configuredInDb,
    required this.primaryModel,
    required this.probeResult,
    required this.onRetry,
  });

  String _formatRiyadhTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '';
    final riyadh = parsed.toUtc().add(const Duration(hours: 3));
    final hh = riyadh.hour.toString().padLeft(2, '0');
    final mm = riyadh.minute.toString().padLeft(2, '0');
    return '$hh:$mm بتوقيت الرياض';
  }

  @override
  Widget build(BuildContext context) {
    // State 1: Loading probe in flight
    if (testingConnection) {
      return _statusCard(
        key: const ValueKey('admin_ai_status_loading'),
        icon: Icons.sync_rounded,
        accent: const Color(0xFF0EA5A4),
        title: 'جاري فحص الاتصال...',
        detail: showSlowHint
            ? 'الاتصال يستغرق وقتاً أطول من المعتاد — جاري انتظار رد الخادم...'
            : 'فحص مباشر للنماذج المفعّلة على الخادم دون استخدام الكاش',
      );
    }

    final result = probeResult;

    // State 2: Empty / never tested yet
    if (result == null) {
      return _statusCard(
        key: const ValueKey('admin_ai_status_empty'),
        icon: Icons.tune_rounded,
        accent: const Color(0xFF64748B),
        title: configuredInDb
            ? 'تم حفظ الإعداد — لم يُجرَ اختبار اتصال بعد'
            : 'الإعداد الافتراضي مفعل — لم يُجرَ اختبار بعد',
        detail: 'اضغط "اختبار الاتصال الآن" للتحقق من جاهزية المفتاح والنموذج.',
      );
    }

    // State 3: Error
    if (!result.ok) {
      final isMissingKey = result.errorCode == 'missing_api_key';
      return _statusCard(
        key: const ValueKey('admin_ai_status_error'),
        icon: Icons.error_outline_rounded,
        accent: const Color(0xFFEF4444),
        title: isMissingKey
            ? 'غير متصل — أضف مفتاح Gemini أولاً'
            : 'غير متصل — تعذّر الاتصال بـ Gemini',
        detail: result.arabicMessage,
        trailing: TextButton(
          key: const ValueKey('admin_ai_retry_button'),
          onPressed: testingConnection ? null : onRetry,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            foregroundColor:
                isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
          ),
          child: const Text(
            'إعادة الاختبار',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
          ),
        ),
      );
    }

    final checkedStr = _formatRiyadhTime(result.checkedAt);
    final modelLabel = result.activeModel ?? primaryModel;

    // State 4: Partial (Fallback Active)
    if (result.fallbackUsed) {
      return _statusCard(
        key: const ValueKey('admin_ai_status_partial'),
        icon: Icons.warning_amber_rounded,
        accent: const Color(0xFFF59E0B),
        title: 'يعمل عبر النموذج الاحتياطي',
        detail: 'الخدمة متاحة عبر الاحتياطي بعد تعذّر النموذج الأساسي.'
            '${checkedStr.isNotEmpty ? ' · آخر فحص: $checkedStr' : ''}',
        ltrPill: '$modelLabel · ${result.latencyMs} ms',
      );
    }

    // State 5: Success
    return _statusCard(
      key: const ValueKey('admin_ai_status_success'),
      icon: Icons.check_circle_rounded,
      accent: const Color(0xFF10B981),
      title: 'متصل ويعمل',
      detail: checkedStr.isNotEmpty
          ? 'آخر فحص مباشر: $checkedStr'
          : 'الاستجابة سليمة من النموذج الأساسي.',
      ltrPill: '$modelLabel · ${result.latencyMs} ms',
    );
  }

  Widget _statusCard({
    required Key key,
    required IconData icon,
    required Color accent,
    required String title,
    required String detail,
    String? ltrPill,
    Widget? trailing,
  }) {
    final fg = isDark
        ? Color.lerp(accent, Colors.white, 0.35)!
        : Color.lerp(accent, Colors.black, 0.28)!;
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0,
                        color: fg,
                      ),
                    ),
                    if (ltrPill != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: isDark ? 0.24 : 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            ltrPill,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: fg,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }
}
