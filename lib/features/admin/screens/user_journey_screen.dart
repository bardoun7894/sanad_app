import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../providers/user_journey_provider.dart';
import '../utils/user_journey_export.dart';
import '../widgets/admin_bento_ui.dart';
import '../widgets/user_journey/journey_ai_report_card.dart';
import '../widgets/user_journey/journey_cohorts.dart';
import '../widgets/user_journey/journey_kpi_and_charts.dart';
import '../widgets/user_journey/journey_navigation_paths_card.dart';
import '../widgets/user_journey/journey_tables.dart';

/// Admin Dashboard — User Journey Analytics (`رحلة المستخدم`).
///
/// Covers:
/// 1. Executive KPIs (active 24h/7d/window, new users, tracked dwell time)
/// 2. Peak entry hours (24h Riyadh) & busiest weekdays (7d)
/// 3. Section visits, actions & time spent per section
/// 4. Conversion funnel & first feature tried
/// 5. Customer targeting segments & platform distribution
/// 6. Top active users
/// 7. Per-section & full-workbook `.xlsx` Excel export
/// 8. Comprehensive AI analysis report at the bottom of the page
class UserJourneyScreen extends ConsumerStatefulWidget {
  const UserJourneyScreen({super.key});

  @override
  ConsumerState<UserJourneyScreen> createState() => _UserJourneyScreenState();
}

class _UserJourneyScreenState extends ConsumerState<UserJourneyScreen> {
  int _windowDays = 30;
  bool _exporting = false;

  Future<void> _runExport(
    Future<void> Function() action, {
    required bool isAr,
  }) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تم تحميل ملف Excel بنجاح' : 'Excel file downloaded',
            ),
            backgroundColor: AppColors.statusSuccess,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر تصدير ملف Excel: $e' : 'Failed to export Excel: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = ref.watch(languageProvider).language;
    final isAr = lang == AppLanguage.arabic;
    final isMobile = AdminResponsive.isMobile(context);
    final insightsAsync = ref.watch(userJourneyProvider(_windowDays));
    final aiReportAsync = ref.watch(userJourneyAiReportProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: AdminResponsive.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              isDark: isDark,
              isAr: isAr,
              isMobile: isMobile,
              insights: insightsAsync.valueOrNull,
              aiReport: aiReportAsync.valueOrNull,
            ),
            const SizedBox(height: 24),
            insightsAsync.when(
              loading: () => _buildLoadingState(isDark, isAr),
              error: (err, _) => _buildErrorState(isDark, isAr, err),
              data: (data) => data.isEmptyDataset
                  ? _buildEmptyState(isDark, isAr)
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  JourneyKpiSection(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 22),
                  JourneyPeakTimesSection(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 22),
                  JourneySectionsEngagementCard(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 22),
                  JourneyNavigationPathsCard(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 22),
                  JourneyFunnelAndOnboardingSection(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 22),
                  JourneySegmentsAndPlatformsSection(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 22),
                  JourneyTopUsersCard(
                    data: data,
                    isDark: isDark,
                    isAr: isAr,
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 26),
                  JourneyAiReportCard(
                    data: data,
                    aiReportAsync: aiReportAsync,
                    isDark: isDark,
                    isAr: isAr,
                    exporting: _exporting,
                    onGenerate: () => ref
                        .read(userJourneyAiReportProvider.notifier)
                        .generate(
                          windowDays: _windowDays,
                          locale: isAr ? 'ar' : 'en',
                        ),
                    onRunExport: (action) => _runExport(action, isAr: isAr),
                  ),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required bool isDark,
    required bool isAr,
    required bool isMobile,
    required UserJourneyInsights? insights,
    required UserJourneyAiReport? aiReport,
  }) {
    final periods = <(int, String)>[
      (7, isAr ? '7 أيام' : '7d'),
      (30, isAr ? '30 يوماً' : '30d'),
      (90, isAr ? '90 يوماً' : '90d'),
      (365, isAr ? 'سنة' : '1y'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 14,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.route_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          isAr ? 'رحلة المستخدم' : 'User Journey Analytics',
                          style: TextStyle(
                            fontSize: isMobile ? 21 : 26,
                            fontWeight: FontWeight.w800,
                            color: AdminBento.textPrimary(isDark),
                            letterSpacing: isAr ? 0 : -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'إحصائيات شاملة لاهتمامات المستخدمين، أوقات الدخول خلال اليوم، تركّز الزيارات، الوقت المنقضي، وشرائح الاستهداف مع تصدير Excel وتحليل بالذكاء الاصطناعي.'
                        : 'Complete insights into user interests, peak entry hours, section visits, dwell time, conversion funnel, and targeting segments — with Excel export & AI analysis.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AdminBento.textSecondary(isDark),
                      height: 1.45,
                    ),
                  ),
                  if (insights != null && insights.generatedAt.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                formatJourneyCacheFreshness(
                                  insights.generatedAt,
                                  isAr: isAr,
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                              if (insights.cached) ...[
                                const SizedBox(width: 6),
                                Text(
                                  isAr ? '• محفوظة' : '• Cached',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AdminBento.textSecondary(isDark),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AdminBento.surface(isDark),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AdminBento.border(isDark)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: periods.map((p) {
                      final selected = _windowDays == p.$1;
                      return InkWell(
                        onTap: () {
                          if (_windowDays != p.$1) {
                            setState(() => _windowDays = p.$1);
                            ref
                                .read(userJourneyAiReportProvider.notifier)
                                .reset();
                          }
                        },
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            p.$2,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : AdminBento.textSecondary(isDark),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    requestUserJourneyForceRefresh(ref, _windowDays);
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(isAr ? 'تحديث الآن' : 'Refresh Now'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: insights == null || _exporting
                      ? null
                      : () => _runExport(
                            () => UserJourneyExcelExporter.exportFullWorkbook(
                              insights,
                              isAr: isAr,
                              aiReport: aiReport,
                            ),
                            isAr: isAr,
                          ),
                  icon: const Icon(Icons.table_view_rounded, size: 18),
                  label: Text(
                    isAr ? 'تصدير الكل (Excel)' : 'Export All (Excel)',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoadingState(bool isDark, bool isAr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 72),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 16),
          Text(
            isAr
                ? 'جارٍ تجميع بيانات رحلة المستخدم…'
                : 'Aggregating user journey analytics…',
            style: TextStyle(
              fontSize: 14,
              color: AdminBento.textSecondary(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, bool isAr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 28),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        children: [
          Icon(
            Icons.route_outlined,
            size: 46,
            color: AdminBento.textSecondary(isDark),
          ),
          const SizedBox(height: 14),
          Text(
            isAr
                ? 'لا توجد بيانات في هذه الفترة'
                : 'No activity data in this period',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AdminBento.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'جرّب اختيار فترة زمنية أطول أو أعد تحديث البيانات الآن.'
                : 'Try selecting a wider time window or force refresh now.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: AdminBento.textSecondary(isDark),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => requestUserJourneyForceRefresh(ref, _windowDays),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(isAr ? 'تحديث الآن' : 'Refresh Now'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(bool isDark, bool isAr, Object err) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: AdminBento.cardDecoration(isDark),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(
            isAr
                ? 'تعذر تحميل إحصائيات رحلة المستخدم — تحقق من الاتصال أو أعد المحاولة'
                : 'Could not load User Journey analytics — check your connection and retry',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AdminBento.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => requestUserJourneyForceRefresh(ref, _windowDays),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
          ),
        ],
      ),
    );
  }
}
