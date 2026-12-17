import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../providers/user_journey_provider.dart';
import '../../utils/user_journey_export.dart';
import '../admin_bento_ui.dart';
import 'journey_bento_primitives.dart';
import 'journey_kpi_and_charts.dart';

class JourneySectionsEngagementCard extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneySectionsEngagementCard({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final maxUsers = data.sections.fold<int>(
      1,
      (m, s) => s.uniqueUsers > m ? s.uniqueUsers : m,
    );

    return JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr
          ? 'تركّز الزيارات والوقت المنقضي في كل قسم بالتطبيق'
          : 'Section Visits, Actions & Time Spent',
      subtitle: isAr
          ? 'مقارنة شاملة لأكثر الأقسام استخداماً وزيارة ووقت مكوث داخل سند'
          : 'Complete breakdown of unique users, recorded actions, tracked visits, and dwell time per section',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.sectionsSheet(data, isAr: isAr),
          'sanad_sections_engagement_${data.windowDays}d',
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 780),
          child: DataTable(
            columns: [
              DataColumn(label: Text(isAr ? 'القسم' : 'Section')),
              DataColumn(
                numeric: true,
                label: Text(isAr ? 'المستخدمون' : 'Users'),
              ),
              DataColumn(
                numeric: true,
                label: Text(isAr ? 'الأنشطة' : 'Actions'),
              ),
              DataColumn(
                numeric: true,
                label: Text(isAr ? 'الزيارات' : 'Visits'),
              ),
              DataColumn(
                label: Text(isAr ? 'إجمالي الوقت' : 'Total Dwell'),
              ),
              DataColumn(
                label: Text(isAr ? 'متوسط الزيارة' : 'Avg / Visit'),
              ),
              DataColumn(
                numeric: true,
                label: Text(isAr ? 'منذ البداية' : 'All-Time'),
              ),
            ],
            dataRowMinHeight: 52,
            dataRowMaxHeight: 68,
            rows: data.sections.map((s) {
              final ratio = (s.uniqueUsers / maxUsers).clamp(0.0, 1.0);
              final isJournal = s.key == 'journal';
              return DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 260,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.label(isAr),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AdminBento.textPrimary(isDark),
                            ),
                          ),
                          if (isJournal) ...[
                            const SizedBox(height: 2),
                            Text(
                              isAr
                                  ? 'محتوى التدوين مشفّر محلياً — تُحسب الزيارات والتفاعلات فقط'
                                  : 'Encrypted on-device — privacy-safe visits & check-ins only',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AdminBento.textSecondary(isDark),
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 5,
                              backgroundColor: AdminBento.surfaceMuted(isDark),
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(Text('${s.uniqueUsers}')),
                  DataCell(Text('${s.events}')),
                  DataCell(Text('${s.visits}')),
                  DataCell(
                    Text(
                      s.totalDurationSeconds > 0
                          ? formatJourneyDuration(
                              s.totalDurationSeconds,
                              isAr: isAr,
                            )
                          : '—',
                      style: TextStyle(
                        fontWeight: s.totalDurationSeconds > 0
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: s.totalDurationSeconds > 0
                            ? AppColors.primary
                            : AdminBento.textSecondary(isDark),
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      s.avgDurationSeconds > 0
                          ? formatJourneyDuration(
                              s.avgDurationSeconds,
                              isAr: isAr,
                            )
                          : '—',
                    ),
                  ),
                  DataCell(
                    Text(
                      '${s.uniqueUsersAllTime} (${s.eventsAllTime})',
                      style: TextStyle(
                        fontSize: 12,
                        color: AdminBento.textSecondary(isDark),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class JourneyTopUsersCard extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneyTopUsersCard({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    return JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr ? 'المستخدمون الأكثر تفاعلاً' : 'Most Active Users',
      subtitle: isAr
          ? 'أكثر العملاء نشاطاً خلال الفترة مع اهتماماتهم الأساسية وحالة الاشتراك والحجز'
          : 'Top engaged patients in this period with primary interest, subscription, and booking status',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.topUsersSheet(data, isAr: isAr),
          'sanad_top_active_users_${data.windowDays}d',
        ),
      ),
      child: data.topUsers.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  isAr
                      ? 'لا يوجد مستخدمون نشطون مسجلون خلال هذه الفترة'
                      : 'No active users recorded in this period',
                  style: TextStyle(color: AdminBento.textSecondary(isDark)),
                ),
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 780),
                child: DataTable(
                  columns: [
                    const DataColumn(label: Text('#')),
                    DataColumn(label: Text(isAr ? 'العميل' : 'User')),
                    DataColumn(
                      numeric: true,
                      label: Text(isAr ? 'أيام النشاط' : 'Active Days'),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(isAr ? 'الأنشطة' : 'Actions'),
                    ),
                    DataColumn(
                      label: Text(isAr ? 'وقت المكوث' : 'Dwell Time'),
                    ),
                    DataColumn(
                      label: Text(isAr ? 'الاهتمام الأبرز' : 'Top Interest'),
                    ),
                    DataColumn(
                      label: Text(isAr ? 'الحالة' : 'Status'),
                    ),
                  ],
                  rows: data.topUsers.take(15).toList().asMap().entries.map((e) {
                    final idx = e.key + 1;
                    final u = e.value;
                    return DataRow(
                      cells: [
                        DataCell(Text('$idx')),
                        DataCell(
                          Text(
                            u.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text('${u.activeDays}')),
                        DataCell(Text('${u.events}')),
                        DataCell(
                          Text(
                            u.totalDurationSeconds > 0
                                ? formatJourneyDuration(
                                    u.totalDurationSeconds,
                                    isAr: isAr,
                                  )
                                : '—',
                          ),
                        ),
                        DataCell(
                          Text(data.sectionLabel(u.topSectionKey, isAr)),
                        ),
                        DataCell(
                          Wrap(
                            spacing: 6,
                            children: [
                              if (u.isPremium)
                                JourneyStatusPill(
                                  label: isAr ? 'مشترك' : 'Premium',
                                  color: const Color(0xFFF59E0B),
                                ),
                              if (u.hasBooked)
                                JourneyStatusPill(
                                  label: isAr ? 'حجز جلسة' : 'Booked',
                                  color: const Color(0xFF10B981),
                                ),
                              if (!u.isPremium && !u.hasBooked)
                                JourneyStatusPill(
                                  label: isAr ? 'مجاني' : 'Free',
                                  color: AdminBento.textSecondary(isDark),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
    );
  }
}
