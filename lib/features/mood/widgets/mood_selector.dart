import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/l10n/language_provider.dart';
import '../models/mood_enums.dart';

class MoodData {
  final MoodType type;
  final String svgAsset;
  final String label;
  final Color backgroundColor;

  const MoodData({
    required this.type,
    required this.svgAsset,
    required this.label,
    required this.backgroundColor,
  });
}

class MoodSelector extends ConsumerWidget {
  final MoodType? selectedMood;
  final Function(MoodType) onMoodSelected;
  final VoidCallback? onViewHistory;

  const MoodSelector({
    super.key,
    this.selectedMood,
    required this.onMoodSelected,
    this.onViewHistory,
  });

  List<MoodData> _getMoods(S s) => MoodTypeExtension.canonicalOrder
      .map(
        (type) => MoodData(
          type: type,
          svgAsset: MoodTypeExtension.svgAsset(type),
          label: MoodTypeExtension.localizedLabel(type, s),
          backgroundColor: MoodTypeExtension.backgroundColor(type),
        ),
      )
      .toList(growable: false);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(stringsProvider);
    final moods = _getMoods(s);

    return Column(
      children: [
        Text(
          s.howAreYouFeeling,
          style: AppTypography.headingMedium.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppTheme.spacingLg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMd),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: moods.map((mood) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: _MoodItem(
                    mood: mood,
                    isSelected: selectedMood == mood.type,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      ref
                          .read(sanadSoundServiceProvider)
                          .play(SanadSoundCue.tap);
                      onMoodSelected(mood.type);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (onViewHistory != null) ...[
          const SizedBox(height: AppTheme.spacingMd),
          GestureDetector(
            onTap: onViewHistory,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.bar_chart_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  s.viewMoodHistory,
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_back_ios_rounded,
                  size: 12,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MoodItem extends StatefulWidget {
  final MoodData mood;
  final bool isSelected;
  final VoidCallback onTap;

  const _MoodItem({
    required this.mood,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_MoodItem> createState() => _MoodItemState();
}

class _MoodItemState extends State<_MoodItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: SanadMotion.standard,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.12,
    ).animate(CurvedAnimation(parent: _controller, curve: SanadMotion.calmOut));
  }

  @override
  void didUpdateWidget(_MoodItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) {
      _controller.forward().then((_) {
        if (mounted) _controller.reverse();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final reduce = SanadMotion.reduceMotion(context);

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: (!reduce && widget.isSelected)
                ? _scaleAnimation.value
                : 1.0,
            child: child,
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: reduce ? Duration.zero : SanadMotion.micro,
              curve: SanadMotion.calmOut,
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: isDark
                    ? widget.mood.backgroundColor.withValues(alpha: 0.25)
                    : widget.mood.backgroundColor.withValues(alpha: 0.85),
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.isSelected
                      ? tokens.tealPrimary
                      : tokens.glassBorder,
                  width: widget.isSelected ? 2.2 : 1.1,
                ),
                boxShadow: widget.isSelected
                    ? [
                        BoxShadow(
                          color: tokens.tealPrimary.withValues(alpha: 0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: tokens.glassShadow,
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: Center(
                child: SvgPicture.asset(
                  widget.mood.svgAsset,
                  width: 30,
                  height: 30,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.mood.label,
              style: AppTypography.labelSmall.copyWith(
                color: widget.isSelected
                    ? (isDark ? Colors.white : AppColors.textPrimary)
                    : AppColors.textMuted,
                fontWeight: widget.isSelected
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
