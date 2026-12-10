import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/admin_content_provider.dart';
import '../providers/admin_gamification_provider.dart';

String _defaultYearMonth() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
}

/// Dialog allowing admins to seed 28..31 curated bilingual daily challenges
/// for a target month directly from the CMS via `adminSeedMonthlyChallenges`.
Future<void> showSeedMonthlyChallengesDialog(
  BuildContext context,
  WidgetRef ref, {
  required bool isAr,
}) async {
  final monthCtrl = TextEditingController(text: _defaultYearMonth());
  bool overwrite = false;
  bool loading = false;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(isAr ? 'توليد تحديات شهر كامل' : 'Seed Monthly Challenges'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr
                    ? 'يولّد 28 إلى 31 تحدياً يومياً ثنائي اللغة مرتباً عبر 4 مسارات أسبوعية.'
                    : 'Populates 28–31 bilingual daily challenges across 4 weekly therapeutic arcs.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: monthCtrl,
                decoration: InputDecoration(
                  labelText: isAr ? 'الشهر (YYYY-MM)' : 'Target Month (YYYY-MM)',
                  hintText: '2027-02',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: overwrite,
                onChanged: (v) => setState(() => overwrite = v ?? false),
                title: Text(
                  isAr
                      ? 'استبدال التحديات الموجودة لنفس الشهر'
                      : 'Overwrite existing challenges for this month',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: loading ? null : () => Navigator.pop(dialogCtx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: loading
                ? null
                : () async {
                    final ym = monthCtrl.text.trim();
                    if (!RegExp(r'^\d{4}-\d{2}$').hasMatch(ym)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'استخدم الصيغة YYYY-MM مثل 2027-02'
                                : 'Use YYYY-MM format (e.g. 2027-02)',
                          ),
                        ),
                      );
                      return;
                    }
                    setState(() => loading = true);
                    try {
                      final res = await ref
                          .read(adminGamificationActionsProvider)
                          .seedMonthlyChallenges(
                            yearMonth: ym,
                            overwrite: overwrite,
                          );
                      await ref
                          .read(adminContentProvider.notifier)
                          .loadChallenges();
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      if (context.mounted) {
                        final seeded = res['seeded'] ?? 0;
                        final skipped = res['skipped'] ?? 0;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تمت إضافة $seeded تحدياً لشهر $ym (تخطي $skipped موجود)'
                                  : 'Seeded $seeded challenges for $ym ($skipped skipped)',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      setState(() => loading = false);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.statusDanger,
                            content: Text('$e'),
                          ),
                        );
                      }
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(isAr ? 'توليد' : 'Seed Month'),
          ),
        ],
      ),
    ),
  );
}

/// Dialog allowing admins to manually trigger monthly badge evaluation for a
/// specific `YYYY-MM` period via `adminTriggerMonthlyBadgeEvaluation`.
Future<void> showEvaluateBadgesDialog(
  BuildContext context,
  WidgetRef ref, {
  required bool isAr,
}) async {
  final monthCtrl = TextEditingController(text: _defaultYearMonth());
  bool loading = false;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(isAr ? 'تقييم أوسمة الشهر' : 'Evaluate Monthly Badges'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr
                    ? 'يقيّم إنجازات المستخدمين للشهر المحدد ويمنح أوسمة الذهبي (100%) والفضي (66%) والبرونزي (50%) دون تكرار.'
                    : 'Evaluates completions for the chosen month and awards Gold (100%), Silver (66%), and Bronze (50%) badges idempotently.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: monthCtrl,
                decoration: InputDecoration(
                  labelText: isAr ? 'الشهر (YYYY-MM)' : 'Target Month (YYYY-MM)',
                  hintText: '2026-12',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: loading ? null : () => Navigator.pop(dialogCtx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: loading
                ? null
                : () async {
                    final ym = monthCtrl.text.trim();
                    if (!RegExp(r'^\d{4}-\d{2}$').hasMatch(ym)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'استخدم الصيغة YYYY-MM'
                                : 'Use YYYY-MM format',
                          ),
                        ),
                      );
                      return;
                    }
                    setState(() => loading = true);
                    try {
                      final res = await ref
                          .read(adminGamificationActionsProvider)
                          .triggerMonthlyBadgeEvaluation(yearMonth: ym);
                      ref.invalidate(adminGamificationOverviewProvider);
                      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                      if (context.mounted) {
                        final awarded = res['awarded'] ?? 0;
                        final evaluated = res['evaluatedUsers'] ?? 0;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تم تقييم $evaluated مستخدماً ومنح $awarded وساماً لشهر $ym'
                                  : 'Evaluated $evaluated users and awarded $awarded badges for $ym',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      setState(() => loading = false);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.statusDanger,
                            content: Text('$e'),
                          ),
                        );
                      }
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(isAr ? 'تقييم الآن' : 'Evaluate Now'),
          ),
        ],
      ),
    ),
  );
}
