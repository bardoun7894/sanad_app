import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../models/monthly_gamification_models.dart';
import '../providers/monthly_gamification_provider.dart';
import '../services/badge_share_service.dart';

/// Day-1 Glassmorphic celebration pop-up when a user earns a monthly badge.
Future<void> showMonthlyCelebrationModal({
  required BuildContext context,
  required WidgetRef ref,
  required MonthlyBadgeTier tier,
  required String yearMonth,
  required int completedDays,
  required int totalDays,
}) async {
  ref.read(sanadSoundServiceProvider).play(SanadSoundCue.celebrate);

  await showSanadGlassModal<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _MonthlyCelebrationContent(
      tier: tier,
      yearMonth: yearMonth,
      completedDays: completedDays,
      totalDays: totalDays,
    ),
  );

  await ref
      .read(monthlyGamificationProvider.notifier)
      .markCelebrated(yearMonth);
}

class _MonthlyCelebrationContent extends ConsumerStatefulWidget {
  final MonthlyBadgeTier tier;
  final String yearMonth;
  final int completedDays;
  final int totalDays;

  const _MonthlyCelebrationContent({
    required this.tier,
    required this.yearMonth,
    required this.completedDays,
    required this.totalDays,
  });

  @override
  ConsumerState<_MonthlyCelebrationContent> createState() =>
      _MonthlyCelebrationContentState();
}

class _MonthlyCelebrationContentState
    extends ConsumerState<_MonthlyCelebrationContent> {
  final GlobalKey _shareBoundary = GlobalKey();
  bool _equipping = false;
  bool _equipped = false;
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final tokens = SoftGlassTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF47636E);
    final pct = widget.totalDays > 0
        ? ((widget.completedDays / widget.totalDays) * 100).round()
        : 0;
    final monthLabel = MonthlyGamificationMath.formatMonthLabel(
      widget.yearMonth,
      isArabic: isArabic,
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: secondaryText),
                visualDensity: VisualDensity.compact,
              ),
            ),
            RepaintBoundary(
              key: _shareBoundary,
              child: BadgeShareCard(
                tier: widget.tier,
                yearMonth: widget.yearMonth,
                completedDays: widget.completedDays,
                totalDays: widget.totalDays,
                isArabic: isArabic,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              isArabic ? 'تهانينا على التزامك' : 'Congratulations',
              textAlign: TextAlign.center,
              style: AppTypography.headingMedium.copyWith(
                color: primaryText,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isArabic
                  ? 'أتممت $pct% من تحديات شهر $monthLabel واستحققت ${widget.tier.tierLabel(isArabic: true)}.'
                  : 'You completed $pct% of $monthLabel challenges and unlocked the ${widget.tier.tierLabel(isArabic: false)}.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: secondaryText,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _equipping
                    ? null
                    : () async {
                        setState(() => _equipping = true);
                        final ok = await ref
                            .read(monthlyGamificationProvider.notifier)
                            .equipBadge(widget.yearMonth);
                        if (!mounted) return;
                        setState(() {
                          _equipping = false;
                          _equipped = ok;
                        });
                        if (ok) {
                          ref
                              .read(sanadSoundServiceProvider)
                              .play(SanadSoundCue.badgeEquip);
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.tealPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _equipping
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _equipped
                            ? Icons.check_circle_rounded
                            : Icons.verified_outlined,
                        size: 20,
                      ),
                label: Text(
                  _equipped
                      ? (isArabic
                            ? 'تم تعليق الشارة بالبروفايل'
                            : 'Pinned to Your Profile')
                      : (isArabic
                            ? 'تعليق الشارة بالبروفايل'
                            : 'Pin Badge to Profile'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _sharing
                    ? null
                    : () async {
                        setState(() => _sharing = true);
                        await BadgeShareService.shareBadge(
                          boundaryKey: _shareBoundary,
                          tier: widget.tier,
                          yearMonth: widget.yearMonth,
                          completedDays: widget.completedDays,
                          totalDays: widget.totalDays,
                          isArabic: isArabic,
                        );
                        if (mounted) setState(() => _sharing = false);
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.tealDeep,
                  side: BorderSide(
                    color: tokens.tealPrimary.withValues(alpha: 0.45),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 19),
                label: Text(
                  isArabic ? 'مشاركة الإنجاز' : 'Share Achievement',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
