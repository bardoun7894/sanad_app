import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../providers/user_journey_provider.dart';
import '../../utils/user_journey_export.dart';
import '../admin_bento_ui.dart';
import 'journey_bento_primitives.dart';
import 'journey_kpi_and_charts.dart';

/// Displays reconstructed session metrics, first destinations after entry,
/// top multi-step navigation paths, and screen-to-screen transitions.
class JourneyNavigationPathsCard extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneyNavigationPathsCard({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final nav = data.navigationFlow;
    final sess = nav.sessionStats;

    return JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr
          ? 'مسارات التنقل خطوة بخطوة داخل الجلسة'
          : 'Step-by-Step Navigation Paths & Session Flows',
      subtitle: isAr
          ? 'أين يدخل المستخدم أولاً، وما القسم التالي الذي ينتقل إليه، وأكثر المسارات تكراراً داخل الجلسة'
          : 'Where users go first after opening the app, screen-to-screen transitions, and top multi-step session paths',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.navigationPathsSheet(data, isAr: isAr),
          'sanad_navigation_paths_${data.windowDays}d',
        ),
      ),
      child: sess.totalSessions == 0
          ? _buildEmptyState()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSessionStatsRow(sess),
                if (nav.firstAfterEntry.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _buildFirstDestinationStrip(nav.firstAfterEntry),
                ],
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 860;
                    final pathsBox = _buildCommonPathsColumn(nav.commonPaths);
                    final transBox = _buildTransitionsColumn(nav.transitions);
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: pathsBox),
                          const SizedBox(width: 18),
                          Expanded(flex: 5, child: transBox),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        pathsBox,
                        const SizedBox(height: 18),
                        transBox,
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AdminBento.surfaceMuted(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminBento.border(isDark)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.alt_route_rounded,
            color: AppColors.primary.withValues(alpha: 0.85),
            size: 26,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'بانتظار تجمع جلسات التصفح من النسخة المحدّثة (1.1.0+110)'
                      : 'Awaiting session telemetry from the updated app (1.1.0+110)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AdminBento.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'بمجرد تنقّل المستخدمين بين شاشات التطبيق في النسخة الجديدة، ستظهر هنا تلقائياً مسارات التنقل خطوة بخطوة، أول وجهة بعد الدخول، ونسب الانتقال بين الأقسام دون الحاجة لأي تحديث إضافي للتطبيق.'
                      : 'As users browse screens on the updated release, multi-step paths, first destinations, and screen-to-screen transitions will populate here automatically with no extra mobile build required.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: AdminBento.textSecondary(isDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionStatsRow(JourneySessionStats sess) {
    final items = <(String, String, IconData, Color)>[
      (
        isAr ? 'إجمالي الجلسات' : 'Total Sessions',
        '${sess.totalSessions}',
        Icons.route_rounded,
        AppColors.primary,
      ),
      (
        isAr ? 'متوسط مدة الجلسة' : 'Avg Session Duration',
        formatJourneyDuration(sess.avgSessionDurationSeconds, isAr: isAr),
        Icons.timer_outlined,
        const Color(0xFF0D9488),
      ),
      (
        isAr ? 'متوسط الشاشات / جلسة' : 'Avg Screens / Session',
        sess.avgScreensPerSession.toStringAsFixed(1),
        Icons.layers_outlined,
        const Color(0xFF6366F1),
      ),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: items.map((item) {
        return Container(
          constraints: const BoxConstraints(minWidth: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AdminBento.surfaceMuted(isDark),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AdminBento.border(isDark)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: item.$4.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.$3, size: 18, color: item.$4),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AdminBento.textPrimary(isDark),
                    ),
                  ),
                  Text(
                    item.$1,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AdminBento.textSecondary(isDark),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFirstDestinationStrip(List<JourneyFirstDestination> firsts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isAr ? 'أول وجهة بعد الدخول' : 'First Destination After Entry',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AdminBento.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: firsts.take(6).map((f) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    f.label(isAr),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AdminBento.textPrimary(isDark),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${f.sharePct.toStringAsFixed(0)}% (${f.sessions})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildCommonPathsColumn(List<JourneyPathStat> paths) {
    final arrowIcon =
        isAr ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AdminBento.surfaceMuted(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminBento.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr ? 'أكثر مسارات التنقل شيوعاً' : 'Top Multi-Step Paths',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AdminBento.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 10),
          if (paths.isEmpty)
            Text(
              isAr
                  ? 'لا توجد مسارات متعددة الخطوات بعد (جلسات بشاشة واحدة فقط).'
                  : 'No multi-step paths yet (single-screen sessions only).',
              style: TextStyle(
                fontSize: 12,
                color: AdminBento.textSecondary(isDark),
              ),
            )
          else
            ...paths.take(8).toList().asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final p = entry.value;
              final labels = p.stepLabels(isAr);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AdminBento.surface(isDark),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AdminBento.border(isDark)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$rank',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        for (var i = 0; i < labels.length; i++) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AdminBento.surfaceMuted(isDark),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              labels[i],
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AdminBento.textPrimary(isDark),
                              ),
                            ),
                          ),
                          if (i < labels.length - 1)
                            Icon(
                              arrowIcon,
                              size: 14,
                              color: AdminBento.textSecondary(isDark),
                            ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr
                          ? '${p.sessions} جلسة  •  ${p.uniqueUsers} مستخدم  •  متوسط ${formatJourneyDuration(p.avgDurationSeconds, isAr: true)}'
                          : '${p.sessions} sessions  •  ${p.uniqueUsers} users  •  avg ${formatJourneyDuration(p.avgDurationSeconds, isAr: false)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AdminBento.textSecondary(isDark),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildTransitionsColumn(List<JourneyTransitionStat> transitions) {
    final maxCount = transitions.fold<int>(
      1,
      (m, t) => t.count > m ? t.count : m,
    );
    final arrowIcon =
        isAr ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AdminBento.surfaceMuted(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminBento.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr ? 'الانتقال من قسم إلى قسم' : 'Screen-to-Screen Transitions',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AdminBento.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 10),
          if (transitions.isEmpty)
            Text(
              isAr
                  ? 'لا توجد انتقالات بين الأقسام بعد.'
                  : 'No screen transitions recorded yet.',
              style: TextStyle(
                fontSize: 12,
                color: AdminBento.textSecondary(isDark),
              ),
            )
          else
            ...transitions.take(10).map((tr) {
              final ratio = (tr.count / maxCount).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                tr.fromLabel(isAr),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminBento.textPrimary(isDark),
                                ),
                              ),
                              Icon(
                                arrowIcon,
                                size: 13,
                                color: AppColors.primary,
                              ),
                              Text(
                                tr.toLabel(isAr),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AdminBento.textPrimary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${tr.count} (${tr.pctFromSource.toStringAsFixed(0)}%)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AdminBento.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 5,
                        backgroundColor: AdminBento.surface(isDark),
                        color: const Color(0xFF0D9488),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
