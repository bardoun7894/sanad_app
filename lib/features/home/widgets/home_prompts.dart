import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../routes/app_routes.dart';

/// Modal bottom sheet prompting authenticated users with incomplete profiles.
void showHomeProfileCompletionPrompt(BuildContext context, S s) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => Container(
      padding: const EdgeInsets.all(AppTheme.spacing2xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF172934), Color(0xFF101D26)]
              : const [Color(0xFFFFFFFF), Color(0xFFF3FAFC)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.18),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.white24 : Colors.black12,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: AppTheme.spacing2xl),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1594AC), Color(0xFF0E768A)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1594AC).withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.person_add_alt_1_rounded,
              size: 32,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppTheme.spacingLg),
          Text(
            s.completeProfile,
            style: AppTypography.headingMedium.copyWith(
              color: isDark ? Colors.white : const Color(0xFF0C222D),
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppTheme.spacingSm),
          Text(
            s.helpUsKnowYou,
            style: AppTypography.bodyMedium.copyWith(
              color: isDark
                  ? const Color(0xFFA6BCC8)
                  : const Color(0xFF4B6472),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppTheme.spacing2xl),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                sheetCtx.pop();
                context.push(AppRoutes.profileCompletion);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: Text(
                s.completeProfile,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spacingMd),
          TextButton(
            onPressed: () => sheetCtx.pop(),
            child: Text(
              s.skipForNow,
              style: AppTypography.labelLarge.copyWith(
                color: isDark ? AppColors.textMuted : AppColors.textMutedLight,
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spacingLg),
        ],
      ),
    ),
  );
}

/// Dialog notifying the user that their premium subscription has expired.
void showHomeSubscriptionExpiredDialog(
  BuildContext context, {
  required S strings,
  required bool isArabic,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: isDark ? const Color(0xFF172934) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.error,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isArabic ? 'انتهت صلاحية الاشتراك' : 'Subscription Expired',
              style: AppTypography.headingSmall.copyWith(
                color: isDark ? Colors.white : const Color(0xFF0C222D),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        isArabic
            ? 'لقد انتهت صلاحية اشتراكك المميز. يرجى التجديد للاستمرار في الاستمتاع بالميزات اللا محدودة.'
            : 'Your premium subscription has expired. Please renew to continue enjoying unlimited features.',
        style: AppTypography.bodyMedium.copyWith(
          color: isDark ? const Color(0xFFA6BCC8) : const Color(0xFF4B6472),
          height: 1.45,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogCtx),
          child: Text(
            strings.cancel,
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(dialogCtx);
            context.push(AppRoutes.subscription);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
          child: Text(
            strings.upgradeToPremium,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
