import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/config/store_profile.dart';
import '../../../core/theme/app_typography.dart';
import '../models/monthly_gamification_models.dart';

/// Branded Soft-Glass achievement card suitable for capturing as PNG and sharing.
/// Contains zero private user information (no email, phone, or notes).
class BadgeShareCard extends StatelessWidget {
  final MonthlyBadgeTier tier;
  final String yearMonth;
  final int completedDays;
  final int totalDays;
  final bool isArabic;

  const BadgeShareCard({
    super.key,
    required this.tier,
    required this.yearMonth,
    required this.completedDays,
    required this.totalDays,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final monthLabel = MonthlyGamificationMath.formatMonthLabel(
      yearMonth,
      isArabic: isArabic,
    );
    final pct = totalDays > 0 ? ((completedDays / totalDays) * 100).round() : 0;
    final appBrand = isAppleCoachingBuild
        ? (isArabic ? 'سند لايف كوتش' : 'Sanad Life Coach')
        : (isArabic ? 'سند ثيرابي' : 'Sanad Therapy');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color(0xFFE7F6F8),
              Color(0xFFFDF2EC),
              Color(0xFFE6F1F6),
            ],
          ),
          border: Border.all(
            color: tier.accentColor.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              appBrand,
              style: AppTypography.labelMedium.copyWith(
                color: const Color(0xFF0C5A67),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: 96,
              height: 96,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: tier.ringGradient,
                ),
                boxShadow: [
                  BoxShadow(
                    color: tier.accentColor.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: SvgPicture.asset(tier.assetPath),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              tier.title(isArabic: isArabic),
              textAlign: TextAlign.center,
              style: AppTypography.headingMedium.copyWith(
                color: const Color(0xFF0F2933),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isArabic
                  ? 'إنجاز شهر $monthLabel — $completedDays من $totalDays يوماً ($pct%)'
                  : '$monthLabel Achievement — $completedDays of $totalDays days ($pct%)',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: const Color(0xFF3E5A64),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1594AC).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isArabic
                    ? 'معاً نحو حياة أهدأ — sanad.app'
                    : 'Together towards calmer days — sanad.app',
                style: AppTypography.caption.copyWith(
                  color: const Color(0xFF0C5A67),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BadgeShareService {
  static String buildShareCopy({
    required MonthlyBadgeTier tier,
    required String yearMonth,
    required int completedDays,
    required int totalDays,
    required bool isArabic,
  }) {
    final monthLabel = MonthlyGamificationMath.formatMonthLabel(
      yearMonth,
      isArabic: isArabic,
    );
    final pct = totalDays > 0 ? ((completedDays / totalDays) * 100).round() : 0;
    final appBrand = isAppleCoachingBuild
        ? (isArabic ? 'سند لايف كوتش' : 'Sanad Life Coach')
        : (isArabic ? 'سند ثيرابي' : 'Sanad Therapy');
    if (isArabic) {
      return 'حصلت على ${tier.tierLabel(isArabic: true)} (${tier.title(isArabic: true)}) '
          'لشهر $monthLabel بعد إتمام $completedDays من $totalDays يوماً ($pct%) في تطبيق $appBrand.\n'
          'https://sanad.app';
    }
    return 'I earned the ${tier.tierLabel(isArabic: false)} (${tier.title(isArabic: false)}) '
        'for $monthLabel by completing $completedDays/$totalDays daily challenges ($pct%) on $appBrand.\n'
        'https://sanad.app';
  }

  /// Captures [boundaryKey] to PNG and invokes native share sheet; falls back to
  /// text-only sharing on web or if image capture is unavailable.
  static Future<void> shareBadge({
    required GlobalKey boundaryKey,
    required MonthlyBadgeTier tier,
    required String yearMonth,
    required int completedDays,
    required int totalDays,
    required bool isArabic,
  }) async {
    final text = buildShareCopy(
      tier: tier,
      yearMonth: yearMonth,
      completedDays: completedDays,
      totalDays: totalDays,
      isArabic: isArabic,
    );

    if (!kIsWeb) {
      try {
        final boundary = boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        if (boundary != null) {
          final image = await boundary.toImage(pixelRatio: 2.5);
          final byteData = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (byteData != null) {
            final dir = await getTemporaryDirectory();
            final file = File(
              '${dir.path}/sanad_badge_${yearMonth}_${tier.wireValue}.png',
            );
            await file.writeAsBytes(byteData.buffer.asUint8List());
            await SharePlus.instance.share(
              ShareParams(files: [XFile(file.path)], text: text),
            );
            return;
          }
        }
      } catch (e) {
        debugPrint('BadgeShareService image capture fallback: $e');
      }
    }

    await SharePlus.instance.share(ShareParams(text: text));
  }
}
