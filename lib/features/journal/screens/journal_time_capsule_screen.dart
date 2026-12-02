import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../l10n/journal_strings.dart';
import '../models/journal_entry.dart';
import '../providers/journal_provider.dart';
import '../widgets/journal_entry_card.dart';

/// Pure Time Capsule matcher (Spec 006 US5): returns past entries written on
/// the same calendar day in a prior month or prior year, newest first.
List<JournalEntry> findTimeCapsuleEntries(
  List<JournalEntry> entries,
  DateTime now,
) {
  final matches = entries.where((e) {
    if (e.createdAt.day != now.day) return false;
    final isPriorYear = e.createdAt.year < now.year;
    final isPriorMonthSameYear =
        e.createdAt.year == now.year && e.createdAt.month < now.month;
    return isPriorYear || isPriorMonthSameYear;
  }).toList();
  matches.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return matches;
}

/// Formats relative elapsed time for a Time Capsule entry (years or months).
String formatTimeCapsuleAgo(JournalStrings js, DateTime now, DateTime then) {
  final totalMonths = (now.year - then.year) * 12 + (now.month - then.month);
  if (totalMonths >= 12 && then.month == now.month) {
    final years = now.year - then.year;
    return years <= 1 ? js.yearAgo : js.yearsAgo(years);
  }
  if (totalMonths <= 1) return js.monthAgo;
  return js.monthsAgo(totalMonths);
}

class JournalTimeCapsuleScreen extends ConsumerWidget {
  const JournalTimeCapsuleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider).language;
    final js = JournalStrings(lang);
    final state = ref.watch(journalProvider);

    final now = DateTime.now();
    final capsule = findTimeCapsuleEntries(state.entries, now);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(js.timeCapsule),
      ),
      body: SanadGlassBackground(
        child: SafeArea(
          child: capsule.isEmpty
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
                              color: AppColors.journalAccent
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.history_toggle_off_rounded,
                              size: 36,
                              color: AppColors.journalAccent,
                            ),
                          ),
                          const SizedBox(height: AppTheme.spacingLg),
                          Text(
                            js.noCapsule,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              height: 1.5,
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
                    Text(
                      js.timeCapsuleSubtitle,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppTheme.spacingLg),
                    ...capsule.map((e) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppTheme.spacingXs,
                              ),
                              child: Text(
                                formatTimeCapsuleAgo(js, now, e.createdAt),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.journalAccent,
                                ),
                              ),
                            ),
                            JournalEntryCard(
                              entry: e,
                              localeCode: lang.code,
                              onTap: () =>
                                  context.push(AppRoutes.journalNew, extra: e),
                            ),
                          ],
                        )),
                  ],
                ),
        ),
      ),
    );
  }
}
