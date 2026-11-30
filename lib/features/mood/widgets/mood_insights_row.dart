import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sanad_app/features/mood/models/mood_entry.dart';
import 'package:sanad_app/features/mood/models/mood_enums.dart';

import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/l10n/language_provider.dart';
import 'package:sanad_app/features/mood/providers/mood_tracker_provider.dart';

class MoodInsightsRow extends ConsumerWidget {
  const MoodInsightsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(moodTrackerProvider);
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);

    final dominantMood = state.dominantMood;
    final streak = state.currentStreak;
    final totalLogs = state.entries.length;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          // Dominant Mood Card
          if (dominantMood != null)
            _InsightCard(
              leading: SvgPicture.asset(
                MoodTypeExtension.svgAsset(dominantMood),
                width: 24,
                height: 24,
              ),
              label: s.todaysMood,
              value: MoodMetadata.getLabel(dominantMood, strings: s),
              color: MoodTypeExtension.backgroundColor(
                dominantMood,
              ).withValues(alpha: isDark ? 0.25 : 0.7),
            ),

          if (dominantMood != null) const SizedBox(width: 12),

          // Streak Card
          _InsightCard(
            leading: const Icon(
              Icons.local_fire_department_rounded,
              color: Color(0xFFE07A5F),
              size: 22,
            ),
            label: s.streak,
            value: '$streak ${s.days}',
            color: const Color(0xFFE07A5F).withValues(
              alpha: isDark ? 0.2 : 0.12,
            ),
          ),

          const SizedBox(width: 12),

          // Total Logs Card
          _InsightCard(
            leading: Icon(
              Icons.edit_note_rounded,
              color: tokens.tealPrimary,
              size: 22,
            ),
            label: s.history,
            value: '$totalLogs',
            color: tokens.tealPrimary.withValues(alpha: isDark ? 0.2 : 0.12),
          ),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  final Widget leading;
  final String label;
  final String value;
  final Color color;

  const _InsightCard({
    required this.leading,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.glassSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.glassBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: tokens.glassShadow,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: leading),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.labelSmall.copyWith(
                  color: isDark ? Colors.white60 : const Color(0xFF56707A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTypography.labelLarge.copyWith(
                  color: isDark ? Colors.white : const Color(0xFF0F2933),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
