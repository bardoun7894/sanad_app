import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Mandatory Arabic/English confirmation dialog before toggling any
/// immediate-impact production setting (maintenance mode, payments, force
/// update, home visibility, seasonal splash).
Future<bool> confirmImmediateImpactToggle(
  BuildContext context, {
  required String titleAr,
  required String titleEn,
  required String impactAr,
  required String impactEn,
  required bool enabling,
  required bool isAr,
  bool highRisk = false,
  String? confirmLabelAr,
  String? confirmLabelEn,
}) async {
  final dangerColor = highRisk
      ? AppColors.statusDanger
      : (enabling ? AppColors.statusWarning : AppColors.primary);

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(
        highRisk
            ? Icons.warning_amber_rounded
            : Icons.shield_outlined,
        color: dangerColor,
        size: 36,
      ),
      title: Text(isAr ? titleAr : titleEn),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(isAr ? impactAr : impactEn),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: dangerColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: dangerColor.withValues(alpha: 0.35)),
            ),
            child: Text(
              isAr
                  ? 'هذا التغيير فوري الأثر ويُطبّق مباشرة على التطبيق لكل المستخدمين، وسيتم تسجيله في سجل التدقيق الإداري.'
                  : 'This change takes effect immediately for all users and will be recorded in the Admin Audit Log.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: dangerColor,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(isAr ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: dangerColor),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            isAr
                ? (confirmLabelAr ?? (enabling ? 'تأكيد التفعيل' : 'تأكيد الإيقاف'))
                : (confirmLabelEn ?? (enabling ? 'Confirm Enable' : 'Confirm Disable')),
          ),
        ),
      ],
    ),
  );

  return result == true;
}
