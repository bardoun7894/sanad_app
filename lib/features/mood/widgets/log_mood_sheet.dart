import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/mood_enums.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/sanad_button.dart';
import '../../../core/l10n/language_provider.dart';
import '../screens/journal_entry_screen.dart';

class LogMoodSheet extends ConsumerStatefulWidget {
  final Function(MoodType mood, String? note) onSave;
  final MoodType? initialMood;

  const LogMoodSheet({super.key, required this.onSave, this.initialMood});

  @override
  ConsumerState<LogMoodSheet> createState() => _LogMoodSheetState();
}

class _LogMoodSheetState extends ConsumerState<LogMoodSheet> {
  MoodType? _selectedMood;
  final _noteController = TextEditingController();
  bool _showSuccess = false;

  @override
  void initState() {
    super.initState();
    _selectedMood = widget.initialMood;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _saveMood() {
    if (_selectedMood == null) return;

    HapticFeedback.mediumImpact();
    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.complete);
    widget.onSave(
      _selectedMood!,
      _noteController.text.isEmpty ? null : _noteController.text,
    );

    setState(() {
      _showSuccess = true;
    });

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final s = ref.watch(stringsProvider);

    if (_showSuccess) {
      return _SuccessAnimation(isDark: isDark);
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: tokens.glassSurfaceElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: tokens.glassBorder, width: 1.2)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textMuted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              Text(
                s.howDoYouFeel,
                style: AppTypography.displaySmall.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.selectMoodAndNote,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),

              // Mood options (canonical 6-mood 3x2 grid matching Home MoodSelector)
              _MoodGrid(
                selectedMood: _selectedMood,
                onMoodSelected: (mood) {
                  HapticFeedback.lightImpact();
                  ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                  setState(() {
                    _selectedMood = mood;
                  });
                },
                strings: s,
              ),
              const SizedBox(height: 24),

              // Note input
              Text(
                s.addNote,
                style: AppTypography.labelMedium.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.backgroundDark
                      : AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(
                    color: isDark
                        ? AppColors.borderDark
                        : AppColors.borderLight,
                  ),
                ),
                child: TextField(
                  controller: _noteController,
                  maxLength: 280,
                  maxLines: 3,
                  style: AppTypography.bodyMedium.copyWith(
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: s.notePlaceholder,
                    hintStyle: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textMuted,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(16),
                    counterStyle: AppTypography.caption.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Save button
              SanadButton(
                text: s.logMood,
                icon: Icons.check_rounded,
                onPressed: _selectedMood != null ? _saveMood : null,
                isFullWidth: true,
                size: SanadButtonSize.large,
              ),
              const SizedBox(height: 12),

              // Transition to Journaling
              Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            JournalEntryScreen(initialMood: _selectedMood),
                      ),
                    );
                  },
                  child: Text(
                    s.writeMore,
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodGrid extends StatelessWidget {
  final MoodType? selectedMood;
  final Function(MoodType) onMoodSelected;
  final S strings;

  const _MoodGrid({
    required this.selectedMood,
    required this.onMoodSelected,
    required this.strings,
  });

  List<_MoodOption> get moods => MoodTypeExtension.canonicalOrder
      .map(
        (type) => _MoodOption(
          type,
          MoodTypeExtension.svgAsset(type),
          MoodTypeExtension.localizedLabel(type, strings),
          MoodTypeExtension.backgroundColor(type),
        ),
      )
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final reduce = SanadMotion.reduceMotion(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: moods.map((mood) {
            final isSelected = selectedMood == mood.type;

            return GestureDetector(
              onTap: () => onMoodSelected(mood.type),
              child: AnimatedContainer(
                duration: reduce ? Duration.zero : SanadMotion.micro,
                curve: SanadMotion.calmOut,
                width: itemWidth,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark
                            ? mood.color.withValues(alpha: 0.28)
                            : mood.color.withValues(alpha: 0.9))
                      : tokens.glassSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected
                        ? tokens.tealPrimary
                        : tokens.glassBorder,
                    width: isSelected ? 2 : 1.1,
                  ),
                ),
                child: Column(
                  children: [
                    SvgPicture.asset(
                      mood.svgAsset,
                      width: isSelected ? 34 : 30,
                      height: isSelected ? 34 : 30,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      mood.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSmall.copyWith(
                        color: isSelected
                            ? (isDark ? Colors.white : AppColors.textPrimary)
                            : AppColors.textMuted,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _MoodOption {
  final MoodType type;
  final String svgAsset;
  final String label;
  final Color color;

  const _MoodOption(this.type, this.svgAsset, this.label, this.color);
}

class _SuccessAnimation extends ConsumerStatefulWidget {
  final bool isDark;

  const _SuccessAnimation({required this.isDark});

  @override
  ConsumerState<_SuccessAnimation> createState() => _SuccessAnimationState();
}

class _SuccessAnimationState extends ConsumerState<_SuccessAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Container(
      padding: const EdgeInsets.all(48),
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _scaleAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: _scaleAnimation.value,
                  child: child,
                );
              },
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 40,
                  color: AppColors.success,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              s.moodLogged,
              style: AppTypography.headingMedium.copyWith(
                color: widget.isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              s.keepTracking,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
