import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../mood/models/mood_enums.dart';
import '../../profile/providers/profile_provider.dart';
import '../models/musaid_models.dart';
import '../providers/musaid_provider.dart';

/// Dismissible follow-up card that appears beneath MoodSelector right after
/// a user logs a mood (at most once per calendar day per mood).
/// - Celebrates positive moods (happy, calm).
/// - Offers calm zero-cost guidance for heavy moods (anxious, sad, angry, tired).
/// - Always includes an explicit "لا، شكراً" / "No, thanks" dismiss action.
class MusaidPostMoodCard extends ConsumerWidget {
  const MusaidPostMoodCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mood = ref.watch(musaidPostMoodPromptProvider);
    if (mood == null) return const SizedBox.shrink();

    final config =
        ref.watch(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    if (!config.enabled || !config.postMoodEnabled) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final gender = ref.watch(profileProvider).user?.gender;
    String t(String text) =>
        isAr ? MusaidGenderText.adapt(text, gender: gender) : text;

    final copy = _copyForMood(mood, isAr);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spacingXl,
        12,
        AppTheme.spacingXl,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1A2630) : const Color(0xFFF6FCFB),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: copy.accent.withValues(alpha: isDark ? 0.45 : 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: copy.accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(copy.icon, color: copy.accent, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(copy.title),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t(copy.subtitle),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (copy.suggestionId != null)
                  ElevatedButton(
                    onPressed: () {
                      ref.read(musaidPostMoodPromptProvider.notifier).state =
                          null;
                      context.push(
                        AppRoutes.musaidSanad,
                        extra: {'suggestionId': copy.suggestionId},
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      copy.primaryLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  ElevatedButton(
                    onPressed: () {
                      ref.read(musaidPostMoodPromptProvider.notifier).state =
                          null;
                      context.push(AppRoutes.journal);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      copy.primaryLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                TextButton(
                  key: const ValueKey('musaid_post_mood_dismiss'),
                  onPressed: () {
                    ref.read(musaidPostMoodPromptProvider.notifier).state =
                        null;
                  },
                  child: Text(
                    isAr ? 'لا، شكراً' : 'No, thanks',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  _PostMoodCopy _copyForMood(MoodType mood, bool isAr) {
    return switch (mood) {
      MoodType.happy => _PostMoodCopy(
        title: isAr ? 'ما شاء الله! يومك حلو 🌿' : 'Wonderful to see you feeling good 🌿',
        subtitle: isAr
            ? 'جميل إنك حاسس بخير اليوم — تحب تكتب سبب فرحتك في مذكرتك عشان ترجع ليهو؟'
            : 'Love seeing a bright day — want to save this moment in your journal?',
        primaryLabel: isAr ? 'سجّل اللحظة' : 'Save in journal',
        icon: Icons.celebration_rounded,
        accent: const Color(0xFF10B981),
      ),
      MoodType.calm => _PostMoodCopy(
        title: isAr ? 'الهدوء دا نعمة ✨' : 'That calm energy is wonderful ✨',
        subtitle: isAr
            ? 'استمتع بهدوءك اليوم، ولو حبيت توثّق إحساسك في مذكرتي بابها مفتوح.'
            : 'Enjoy this calm moment — you can capture it in your journal anytime.',
        primaryLabel: isAr ? 'افتح مذكرتي' : 'Open journal',
        icon: Icons.spa_rounded,
        accent: const Color(0xFF0EA5A4),
      ),
      MoodType.anxious => _PostMoodCopy(
        title: isAr ? 'لاحظنا إنك قلقان شوية' : 'Noticed you are feeling anxious',
        subtitle: isAr
            ? 'مساعد سند يقدر يساعدك بتمرين تنفس هادي لـ 3 دقائق بدون أي ضغط.'
            : 'Sanad Assistant can guide you through a calm 3-minute reset.',
        primaryLabel: isAr ? 'جرّب خطوة هادية' : 'Try a calm step',
        icon: Icons.air_rounded,
        accent: const Color(0xFFF59E0B),
        suggestionId: 'anxiety',
      ),
      MoodType.sad => _PostMoodCopy(
        title: isAr ? 'إحنا جنبك اليوم' : 'We are here with you today',
        subtitle: isAr
            ? 'لو حابب تفرّغ الجواك بخطوة بسيطة، مساعد سند جاهز يساعدك.'
            : 'If you want a gentle space to unload, Sanad Assistant is ready.',
        primaryLabel: isAr ? 'افتح مساعد سند' : 'Open Assistant',
        icon: Icons.favorite_outline_rounded,
        accent: const Color(0xFF6366F1),
        suggestionId: 'sadness',
      ),
      MoodType.angry => _PostMoodCopy(
        title: isAr ? 'ناخد نفس يهدّي التوتر؟' : 'Want a quick cool-down step?',
        subtitle: isAr
            ? 'لحظات الغضب متعبة — نبدأ بتهدئة بسيطة في 3 دقائق.'
            : 'Anger can be draining — start with a simple 3-minute cool-down.',
        primaryLabel: isAr ? 'ابدأ التهدئة' : 'Start cool-down',
        icon: Icons.bolt_rounded,
        accent: const Color(0xFFEF4444),
        suggestionId: 'anger',
      ),
      MoodType.tired => _PostMoodCopy(
        title: isAr ? 'باين عليك التعب والإرهاق' : 'Sounds like you are feeling drained',
        subtitle: isAr
            ? 'خطوة استرخاء سريعة ممكن تريح جسمك وراسك شوية.'
            : 'A short relaxation step can help your mind and body unwind.',
        primaryLabel: isAr ? 'استرخاء سريع' : 'Quick unwind',
        icon: Icons.bedtime_rounded,
        accent: const Color(0xFF8B5CF6),
        suggestionId: 'sleep',
      ),
    };
  }
}

class _PostMoodCopy {
  final String title;
  final String subtitle;
  final String primaryLabel;
  final IconData icon;
  final Color accent;
  final String? suggestionId;

  const _PostMoodCopy({
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.icon,
    required this.accent,
    this.suggestionId,
  });
}
