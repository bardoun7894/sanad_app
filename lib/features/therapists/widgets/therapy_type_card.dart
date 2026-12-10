import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../models/therapist.dart';

/// Enlarged (>= 92dp) Soft-Glass therapist category card with 56x56 pastel
/// duotone SVG squircle, reassuring subtitle, and 2px Teal selection ring (Spec 012).
class TherapyTypeCard extends ConsumerWidget {
  final TherapyType type;
  final bool isSelected;
  final VoidCallback onTap;

  const TherapyTypeCard({
    super.key,
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  String _svgAssetFor(TherapyType type) {
    switch (type) {
      case TherapyType.individual:
        return 'assets/icons/soft_glass/individual.svg';
      case TherapyType.couples:
        return 'assets/icons/soft_glass/couples.svg';
      case TherapyType.teen:
        return 'assets/icons/soft_glass/teens.svg';
    }
  }

  Color _tintFor(TherapyType type, SoftGlassTokens tokens) {
    switch (type) {
      case TherapyType.individual:
        return tokens.tealPrimary;
      case TherapyType.couples:
        return const Color(0xFFD96B7F);
      case TherapyType.teen:
        return const Color(0xFFE09A3E);
    }
  }

  String _subtitleFor(TherapyType type, bool isAr) {
    switch (type) {
      case TherapyType.individual:
        return isAr
            ? 'مساحة آمنة وخاصة للتركيز على مشاعرك وتوازنك اليومي'
            : 'A private space focused on your personal wellbeing and clarity';
      case TherapyType.couples:
        return isAr
            ? 'تعزيز التواصل والتفاهم وبناء علاقة أكثر هدوءاً واستقراراً'
            : 'Strengthen communication, trust, and emotional harmony together';
      case TherapyType.teen:
        return isAr
            ? 'دعم لطيف مخصص للمراهقين لمواجهة ضغوط الدراسة والنمو'
            : 'Gentle guidance tailored to teens navigating growth and stress';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final tint = _tintFor(type, tokens);
    final reduce = SanadMotion.reduceMotion(context);

    return AnimatedContainer(
      duration: reduce ? Duration.zero : SanadMotion.standard,
      curve: SanadMotion.calmOut,
      constraints: const BoxConstraints(minHeight: 96),
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? tokens.tealPrimary.withValues(alpha: isDark ? 0.22 : 0.10)
            : tokens.glassSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isSelected ? tokens.tealPrimary : tokens.glassBorder,
          width: isSelected ? 2.0 : 1.15,
        ),
        boxShadow: [
          BoxShadow(
            color: isSelected
                ? tokens.tealPrimary.withValues(alpha: 0.18)
                : tokens.glassShadow,
            blurRadius: isSelected ? 18 : 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
            onTap();
          },
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                // 56x56 pastel icon squircle
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: isDark ? 0.24 : 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: tint.withValues(alpha: isDark ? 0.40 : 0.24),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: SvgPicture.asset(
                    _svgAssetFor(type),
                    width: 30,
                    height: 30,
                  ),
                ),
                const SizedBox(width: 16),

                // Title & Reassuring Subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        TherapyTypeData.getLabel(type, strings: s),
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 17,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0F2933),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _subtitleFor(type, isAr),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          color: isDark
                              ? Colors.white70
                              : const Color(0xFF4F6B75),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                // Animated selection indicator
                AnimatedContainer(
                  duration: reduce ? Duration.zero : SanadMotion.micro,
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? tokens.tealPrimary
                        : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? tokens.tealPrimary
                          : (isDark ? Colors.white30 : const Color(0xFFB5C7CE)),
                      width: 1.8,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
