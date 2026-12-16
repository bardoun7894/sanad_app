import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../providers/user_journey_provider.dart';
import '../../utils/user_journey_export.dart';
import '../admin_bento_ui.dart';
import 'journey_bento_primitives.dart';

typedef JourneyExportCallback = void Function(Future<void> Function() action);

class JourneyKpiSection extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneyKpiSection({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final t = data.totals;
    final eng = data.engagementSummary;
    final topSection = data.sections.isNotEmpty ? data.sections.first : null;

    final cards = [
      JourneyKpiData(
        title: isAr ? 'المستخدمون النشطون' : 'Active Users',
        value: '${t.activeWindow}',
        subtitle: isAr
            ? 'آخر 24س: ${t.active1d} • آخر 7 أيام: ${t.active7d}'
            : '24h: ${t.active1d} • 7d: ${t.active7d}',
        icon: Icons.people_alt_rounded,
        color: AppColors.primary,
      ),
      JourneyKpiData(
        title: isAr ? 'إجمالي الحسابات المسجلة' : 'Registered Accounts',
        value: '${t.users}',
        subtitle: isAr
            ? '+${t.newUsers} جديد خلال ${data.windowDays} يوماً • بدون الزوار والتجربة'
            : '+${t.newUsers} new in ${data.windowDays}d • excludes guests & demo',
        icon: Icons.person_add_alt_1_rounded,
        color: const Color(0xFF0EA5E9),
      ),
      JourneyKpiData(
        title: isAr ? 'الوقت المنقضي المتتبع' : 'Tracked Dwell Time',
        value: formatJourneyDuration(eng.totalTrackedSeconds, isAr: isAr),
        subtitle: eng.hasScreenTelemetry
            ? (isAr
                ? '${eng.totalVisits} زيارة • متوسط ${formatJourneyDuration(eng.avgSecondsPerActiveUser, isAr: true)}/مستخدم'
                : '${eng.totalVisits} visits • avg ${formatJourneyDuration(eng.avgSecondsPerActiveUser, isAr: false)}/user')
            : (isAr
                ? 'التتبع مفعّل — سيبدأ الامتلاء مع استخدام التحديث'
                : 'Tracking active — populates as users update'),
        icon: Icons.timer_rounded,
        color: const Color(0xFF0D9488),
      ),
      JourneyKpiData(
        title: isAr ? 'القسم الأكثر جذباً' : 'Most Visited Section',
        value: topSection?.label(isAr) ?? '—',
        subtitle: topSection != null
            ? (isAr
                ? '${topSection.uniqueUsers} مستخدم • ${topSection.events} نشاط'
                : '${topSection.uniqueUsers} users • ${topSection.events} actions')
            : '',
        icon: Icons.auto_awesome_rounded,
        color: const Color(0xFF10B981),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        JourneySectionHeaderRow(
          title: isAr ? 'نظرة عامة ومؤشرات التفاعل' : 'Engagement Overview',
          subtitle: isAr
              ? 'ملخص فوري لحجم التفاعل والوقت المنقضي داخل التطبيق'
              : 'At-a-glance activity and tracked dwell-time metrics',
          isDark: isDark,
          isAr: isAr,
          onExport: () => onRunExport(
            () => UserJourneyExcelExporter.exportSingleSheet(
              UserJourneyExcelExporter.overviewSheet(data, isAr: isAr),
              'sanad_journey_overview_${data.windowDays}d',
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth > 1020
                ? 4
                : constraints.maxWidth > 620
                    ? 2
                    : 1;
            const spacing = 16.0;
            final itemWidth =
                (constraints.maxWidth - spacing * (cols - 1)) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: cards.map((c) {
                return SizedBox(
                  width: itemWidth,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: AdminBento.cardDecoration(isDark),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                c.title,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AdminBento.textSecondary(isDark),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: c.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(c.icon, color: c.color, size: 18),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          c.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AdminBento.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AdminBento.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class JourneyPeakTimesSection extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneyPeakTimesSection({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final maxHourCount = data.hourlyDistribution.fold<int>(
      1,
      (m, h) => h.count > m ? h.count : m,
    );
    final maxDayCount = data.weekdayDistribution.fold<int>(
      1,
      (m, d) => d.count > m ? d.count : m,
    );

    final hourlyCard = JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr
          ? 'تركّز أوقات الدخول خلال اليوم (24 ساعة)'
          : 'Peak Entry Hours (24h — Asia/Riyadh)',
      subtitle: isAr
          ? 'توزيع تفاعل المستخدمين ساعة بساعة بتوقيت الرياض'
          : 'Hourly active user distribution in Riyadh time',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.peakHoursSheet(data, isAr: isAr),
          'sanad_peak_hours_${data.windowDays}d',
        ),
      ),
      child: SizedBox(
        height: 230,
        child: BarChart(
          BarChartData(
            maxY: (maxHourCount * 1.2).ceilToDouble().clamp(4, double.infinity),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(
                color: AdminBento.border(isDark),
                strokeWidth: 1,
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (val, _) => Text(
                    val.toInt().toString(),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AdminBento.textSecondary(isDark),
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final h = val.toInt();
                    if (h % 3 != 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${h.toString().padLeft(2, '0')}:00',
                        style: TextStyle(
                          fontSize: 10,
                          color: AdminBento.textSecondary(isDark),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, _, rod, _) {
                  final h = group.x;
                  final stat = data.hourlyDistribution.firstWhere(
                    (e) => e.hour == h,
                    orElse: () => HourlyStat(hour: h, count: 0, durationSeconds: 0),
                  );
                  return BarTooltipItem(
                    '${h.toString().padLeft(2, '0')}:00\n'
                    '${stat.count} ${isAr ? "نشاط" : "active"}'
                    '${stat.durationSeconds > 0 ? "\n${formatJourneyDuration(stat.durationSeconds, isAr: isAr)}" : ""}',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                },
              ),
            ),
            barGroups: data.hourlyDistribution.map((h) {
              final isPeak = h.count == maxHourCount && h.count > 0;
              return BarChartGroupData(
                x: h.hour,
                barRods: [
                  BarChartRodData(
                    toY: h.count.toDouble(),
                    width: 9,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                    color: isPeak
                        ? const Color(0xFFF59E0B)
                        : AppColors.primary.withValues(alpha: 0.8),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );

    final weekdayCard = JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr ? 'النشاط حسب أيام الأسبوع' : 'Activity by Weekday',
      subtitle: isAr
          ? 'أكثر الأيام استقبالاً للمستخدمين خلال الفترة'
          : 'Busiest days of the week in this period',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.weekdaysSheet(data, isAr: isAr),
          'sanad_weekdays_${data.windowDays}d',
        ),
      ),
      child: SizedBox(
        height: 230,
        child: BarChart(
          BarChartData(
            maxY: (maxDayCount * 1.2).ceilToDouble().clamp(4, double.infinity),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(
                color: AdminBento.border(isDark),
                strokeWidth: 1,
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (val, _) => Text(
                    val.toInt().toString(),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AdminBento.textSecondary(isDark),
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx >= data.weekdayDistribution.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        data.weekdayDistribution[idx].label(isAr),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AdminBento.textSecondary(isDark),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: data.weekdayDistribution.map((d) {
              final isTop = d.count == maxDayCount && d.count > 0;
              return BarChartGroupData(
                x: d.day,
                barRods: [
                  BarChartRodData(
                    toY: d.count.toDouble(),
                    width: 22,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                    color: isTop
                        ? const Color(0xFF10B981)
                        : const Color(0xFF3B82F6).withValues(alpha: 0.78),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 980) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: hourlyCard),
              const SizedBox(width: 18),
              Expanded(flex: 2, child: weekdayCard),
            ],
          );
        }
        return Column(
          children: [
            hourlyCard,
            const SizedBox(height: 18),
            weekdayCard,
          ],
        );
      },
    );
  }
}
