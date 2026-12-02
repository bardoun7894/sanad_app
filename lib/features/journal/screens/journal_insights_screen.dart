import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../../mood/models/mood_enums.dart';
import '../l10n/journal_strings.dart';
import '../providers/journal_provider.dart';

/// On-device (no network) analytics over the current month's entries.
/// Requires at least 3 entries in the current month before rendering charts
/// (Spec 006 US4 AC3), uses zero emojis, and links gentle reflections to
/// in-app calming exercises (Spec 006 FR-008).
class JournalInsightsScreen extends ConsumerWidget {
  const JournalInsightsScreen({super.key});

  static const int minEntriesForInsights = 3;

  static const _stopwords = {
    // Arabic
    'في', 'من', 'على', 'الى', 'إلى', 'عن', 'مع', 'هذا', 'هذه', 'ذلك', 'التي',
    'الذي', 'كان', 'كانت', 'انا', 'أنا', 'هو', 'هي', 'ان', 'أن', 'او', 'أو',
    'لا', 'ما', 'قد', 'كل', 'يوم', 'اليوم', 'كنت', 'وقد', 'ثم', 'بعد', 'قبل',
    // English
    'the', 'and', 'was', 'for', 'that', 'this', 'with', 'you', 'have', 'not',
    'but', 'are', 'his', 'her', 'they', 'from', 'were', 'today', 'about',
    'what', 'when', 'just', 'like', 'been', 'will', 'them', 'then',
  };

  Color _moodColor(MoodType m) {
    switch (m) {
      case MoodType.happy:
        return AppColors.moodHappyIcon;
      case MoodType.calm:
        return AppColors.moodCalmIcon;
      case MoodType.anxious:
        return AppColors.moodAnxiousIcon;
      case MoodType.sad:
        return AppColors.moodSadIcon;
      case MoodType.angry:
        return AppColors.moodAngryIcon;
      case MoodType.tired:
        return AppColors.statusPending;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = ref.watch(languageProvider).language;
    final s = ref.watch(stringsProvider);
    final js = JournalStrings(lang);
    final state = ref.watch(journalProvider);
    final ink = isDark ? AppColors.journalInkDark : AppColors.journalInkLight;

    final now = DateTime.now();
    final monthEntries = state.entries
        .where((e) => e.createdAt.year == now.year && e.createdAt.month == now.month)
        .toList();

    // Mood distribution
    final moodCounts = <MoodType, int>{};
    var totalMoodTags = 0;
    for (final e in monthEntries) {
      if (e.mood != null) {
        moodCounts[e.mood!] = (moodCounts[e.mood!] ?? 0) + 1;
        totalMoodTags++;
      }
    }

    // Word frequency
    final wordCounts = <String, int>{};
    for (final e in monthEntries) {
      final tokens = e.body
          .toLowerCase()
          .replaceAll(RegExp(r'[^\p{L}\s]', unicode: true), ' ')
          .split(RegExp(r'\s+'));
      for (final t in tokens) {
        if (t.length < 3 || _stopwords.contains(t)) continue;
        wordCounts[t] = (wordCounts[t] ?? 0) + 1;
      }
    }
    final topWords = wordCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top6 = topWords.take(6).toList();

    MoodType? dominant;
    var maxC = 0;
    moodCounts.forEach((k, v) {
      if (v > maxC) {
        maxC = v;
        dominant = k;
      }
    });

    final hasEnoughData = monthEntries.length >= minEntriesForInsights;
    final remaining = (minEntriesForInsights - monthEntries.length).clamp(1, 3);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(js.insights),
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: !hasEnoughData
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTheme.spacing2xl),
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppTheme.spacing2xl),
                      borderRadius: 24,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.insights_rounded,
                              size: 34,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spacingLg),
                          Text(
                            js.noData,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ink,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spacingSm),
                          Text(
                            js.entriesRemaining(remaining),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spacingXl),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => context.push(AppRoutes.journalNew),
                              icon: const Icon(Icons.edit_note_rounded),
                              label: Text(js.newEntry),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusXl),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppTheme.spacingXl),
                  children: [
                    GlassCard(
                      padding: const EdgeInsets.all(AppTheme.spacingLg),
                      borderRadius: 22,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            js.monthSummary,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spacingLg),
                          if (moodCounts.isEmpty)
                            const Text(
                              '—',
                              style: TextStyle(color: AppColors.textSecondary),
                            )
                          else
                            SizedBox(
                              height: 184,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  PieChart(
                                    PieChartData(
                                      sectionsSpace: 2,
                                      centerSpaceRadius: 52,
                                      sections: moodCounts.entries.map((e) {
                                        final pct = totalMoodTags > 0
                                            ? ((e.value / totalMoodTags) * 100)
                                                .round()
                                            : 0;
                                        return PieChartSectionData(
                                          value: e.value.toDouble(),
                                          color: _moodColor(e.key),
                                          title: pct >= 12 ? '$pct%' : '',
                                          radius: 34,
                                          titleStyle: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${monthEntries.length}',
                                        style: TextStyle(
                                          fontSize: 26,
                                          fontWeight: FontWeight.bold,
                                          color: ink,
                                        ),
                                      ),
                                      Text(
                                        js.entriesCount,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: AppTheme.spacingMd),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: moodCounts.entries
                                .map(
                                  (e) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SvgPicture.asset(
                                        MoodTypeExtension.svgAsset(e.key),
                                        width: 18,
                                        height: 18,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${MoodTypeExtension.localizedLabel(e.key, s)} (${e.value})',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white70
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacingLg),
                    if (top6.isNotEmpty)
                      GlassCard(
                        padding: const EdgeInsets.all(AppTheme.spacingLg),
                        borderRadius: 22,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              js.topWords,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacingMd),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: top6
                                  .map(
                                    (w) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        '${w.key} (${w.value})',
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    if (dominant != null) ...[
                      const SizedBox(height: AppTheme.spacingLg),
                      GlassCard(
                        padding: const EdgeInsets.all(AppTheme.spacingLg),
                        borderRadius: 22,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SvgPicture.asset(
                                  MoodTypeExtension.svgAsset(dominant!),
                                  width: 24,
                                  height: 24,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  js.smartNotes,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: ink,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppTheme.spacingSm),
                            Text(
                              js.smartNoteSummary(
                                MoodTypeExtension.localizedLabel(dominant!, s),
                                top6.isNotEmpty ? top6.first.key : null,
                              ),
                              style: TextStyle(
                                height: 1.55,
                                color: isDark
                                    ? Colors.white70
                                    : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacingMd),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    context.push(AppRoutes.exercises),
                                icon: const Icon(
                                  Icons.self_improvement_rounded,
                                  size: 18,
                                ),
                                label: Text(js.tryExercise),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: BorderSide(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.4),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTheme.spacingLg),
                    Row(
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            js.privateNote,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
