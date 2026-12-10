import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../providers/user_journey_provider.dart';
import '../../utils/user_journey_export.dart';
import '../admin_bento_ui.dart';
import 'journey_bento_primitives.dart';
import 'journey_kpi_and_charts.dart';

class JourneyFunnelAndOnboardingSection extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneyFunnelAndOnboardingSection({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final funnelCard = JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr ? 'قمع التحويل ورحلة العميل' : 'User Conversion Funnel',
      subtitle: isAr
          ? 'تتبّع انتقال المستخدمين من التسجيل حتى حجز الجلسات والاشتراك'
          : 'Progression from registration through core engagement to booking & subscription',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.funnelAndOnboardingSheet(data, isAr: isAr),
          'sanad_conversion_funnel_${data.windowDays}d',
        ),
      ),
      child: Column(
        children: data.funnel.asMap().entries.map((entry) {
          final i = entry.key;
          final stage = entry.value;
          final barFraction = (stage.rateFromTotal / 100.0).clamp(0.03, 1.0);
          final colors = [
            AppColors.primary,
            const Color(0xFF0EA5E9),
            const Color(0xFF6366F1),
            const Color(0xFF8B5CF6),
            const Color(0xFF10B981),
            const Color(0xFFF59E0B),
          ];
          final color = colors[i % colors.length];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${i + 1}. ${stage.label(isAr)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AdminBento.textPrimary(isDark),
                        ),
                      ),
                    ),
                    Text(
                      '${stage.count}  (${stage.rateFromTotal}%)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: barFraction,
                    minHeight: 10,
                    backgroundColor: AdminBento.surfaceMuted(isDark),
                    color: color,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );

    final totalFirst = data.firstFeature.fold<int>(0, (s, f) => s + f.users);
    final firstFeatureCard = JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr ? 'أول ميزة يجرّبها المستخدم الجديد' : 'First Feature Tried',
      subtitle: isAr
          ? 'ما الذي يجذب المستخدمين الجدد فور دخول التطبيق لأول مرة؟'
          : 'Which section captures new users first after signing up?',
      child: data.firstFeature.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  isAr ? 'لا توجد بيانات بعد' : 'No data yet',
                  style: TextStyle(color: AdminBento.textSecondary(isDark)),
                ),
              ),
            )
          : Column(
              children: data.firstFeature.take(7).map((ff) {
                final share = totalFirst > 0 ? ff.users / totalFirst : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          ff.label(isAr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AdminBento.textPrimary(isDark),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 4,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: share.clamp(0.02, 1.0),
                            minHeight: 8,
                            backgroundColor: AdminBento.surfaceMuted(isDark),
                            color: const Color(0xFF0EA5E9),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 68,
                        child: Text(
                          '${ff.users} (${(share * 100).toStringAsFixed(0)}%)',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AdminBento.textPrimary(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 980) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: funnelCard),
              const SizedBox(width: 18),
              Expanded(flex: 2, child: firstFeatureCard),
            ],
          );
        }
        return Column(
          children: [
            funnelCard,
            const SizedBox(height: 18),
            firstFeatureCard,
          ],
        );
      },
    );
  }
}

class JourneySegmentsAndPlatformsSection extends StatelessWidget {
  final UserJourneyInsights data;
  final bool isDark;
  final bool isAr;
  final JourneyExportCallback onRunExport;

  const JourneySegmentsAndPlatformsSection({
    super.key,
    required this.data,
    required this.isDark,
    required this.isAr,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final segmentIcons = <String, (IconData, Color)>{
      'highIntentUnbooked': (Icons.event_available_rounded, const Color(0xFF10B981)),
      'frequentAiUsers': (Icons.auto_awesome_rounded, const Color(0xFF8B5CF6)),
      'freeEngaged': (Icons.workspace_premium_rounded, const Color(0xFFF59E0B)),
      'powerUsers': (Icons.favorite_rounded, const Color(0xFFEC4899)),
      'atRiskInactive': (Icons.notifications_active_rounded, const Color(0xFFEF4444)),
    };

    return JourneyBentoCard(
      isDark: isDark,
      isAr: isAr,
      title: isAr
          ? 'شرائح العملاء للاستهداف التسويقي والخدمي'
          : 'Customer Targeting Segments & Platforms',
      subtitle: isAr
          ? 'تصنيف جاهز لعملاء التطبيق بناءً على السلوك الفعلي لاستهدافهم بالعروض والخدمات المناسبة'
          : 'Actionable behavioral cohorts ready for targeted offers, bookings, and win-back campaigns',
      onExport: () => onRunExport(
        () => UserJourneyExcelExporter.exportSingleSheet(
          UserJourneyExcelExporter.segmentsAndPlatformsSheet(data, isAr: isAr),
          'sanad_targeting_segments_${data.windowDays}d',
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 1020
                  ? 3
                  : constraints.maxWidth > 620
                      ? 2
                      : 1;
              const spacing = 14.0;
              final width = (constraints.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: data.segments.map((seg) {
                  final visual = segmentIcons[seg.key] ??
                      (Icons.group_rounded, AppColors.primary);
                  return SizedBox(
                    width: width,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AdminBento.surfaceMuted(isDark),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AdminBento.border(isDark)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: visual.$2.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(visual.$1, color: visual.$2, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  seg.label(isAr),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AdminBento.textPrimary(isDark),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${seg.count}',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: visual.$2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${seg.shareOfUsers}% ${isAr ? "من العملاء" : "of users"}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AdminBento.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            seg.description(isAr),
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: AdminBento.textSecondary(isDark),
                            ),
                          ),
                          if (seg.topSections.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: seg.topSections.map((ts) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AdminBento.surface(isDark),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AdminBento.border(isDark),
                                    ),
                                  ),
                                  child: Text(
                                    ts.label(isAr),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AdminBento.textPrimary(isDark),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          if (data.platforms.isNotEmpty) ...[
            const SizedBox(height: 18),
            Divider(color: AdminBento.border(isDark)),
            const SizedBox(height: 12),
            Text(
              isAr ? 'توزيع المنصات المتتبعة' : 'Tracked Platforms',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AdminBento.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: data.platforms.map((p) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AdminBento.surfaceMuted(isDark),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AdminBento.border(isDark)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        p.platform == 'ios'
                            ? Icons.phone_iphone_rounded
                            : p.platform == 'android'
                                ? Icons.android_rounded
                                : Icons.language_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${p.label(isAr)}: ${p.uniqueUsers} ${isAr ? "مستخدم" : "users"} • '
                        '${p.visits} ${isAr ? "زيارة" : "visits"} • '
                        '${formatJourneyDuration(p.durationSeconds, isAr: isAr)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AdminBento.textPrimary(isDark),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
