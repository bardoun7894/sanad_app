import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../providers/user_journey_provider.dart';
import '../../utils/user_journey_export.dart';
import '../admin_bento_ui.dart';
import 'journey_kpi_and_charts.dart';

class JourneyAiReportCard extends StatelessWidget {
  final UserJourneyInsights data;
  final AsyncValue<UserJourneyAiReport?> aiReportAsync;
  final bool isDark;
  final bool isAr;
  final bool exporting;
  final VoidCallback onGenerate;
  final JourneyExportCallback onRunExport;

  const JourneyAiReportCard({
    super.key,
    required this.data,
    required this.aiReportAsync,
    required this.isDark,
    required this.isAr,
    required this.exporting,
    required this.onGenerate,
    required this.onRunExport,
  });

  @override
  Widget build(BuildContext context) {
    final isLoading = aiReportAsync.isLoading;
    final report = aiReportAsync.valueOrNull;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: AdminBento.cardDecoration(
        isDark,
        borderColor: AppColors.primary.withValues(alpha: 0.35),
        borderWidth: 1.4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, Color(0xFF6366F1)],
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'تحليل شامل لجميع بيانات المستخدمين بالذكاء الاصطناعي'
                              : 'Comprehensive AI User Journey Analysis',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: AdminBento.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isAr
                              ? 'تقرير تنفيذي يجمع أوقات الذروة، الأقسام والوقت المنقضي، قمع التحويل، وشرائح الاستهداف مع خطة عمل عملية.'
                              : 'Generates an executive report covering peak hours, section dwell time, funnel drop-offs, customer segments, and a 30-day action plan.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AdminBento.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (report != null && report.markdown.isNotEmpty) ...[
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: report.markdown));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr ? 'تم نسخ التقرير' : 'Report copied',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(isAr ? 'نسخ التقرير' : 'Copy'),
                    ),
                    OutlinedButton.icon(
                      onPressed: exporting
                          ? null
                          : () => onRunExport(
                                () => UserJourneyExcelExporter.exportSingleSheet(
                                  UserJourneyExcelExporter.aiReportSheet(
                                    report,
                                    isAr: isAr,
                                  ),
                                  'sanad_ai_journey_report_${data.windowDays}d',
                                ),
                              ),
                      icon: const Icon(Icons.table_view_rounded, size: 16),
                      label: Text(isAr ? 'تصدير Excel' : 'Export Excel'),
                    ),
                  ],
                  ElevatedButton.icon(
                    onPressed: isLoading ? null : onGenerate,
                    icon: isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.psychology_rounded, size: 18),
                    label: Text(
                      isLoading
                          ? (isAr
                              ? 'جارٍ التحليل بالذكاء الاصطناعي…'
                              : 'Analyzing with AI…')
                          : report != null
                              ? (isAr ? 'إعادة التحليل' : 'Re-analyze')
                              : (isAr
                                  ? 'تحليل جميع البيانات بالذكاء الاصطناعي'
                                  : 'Analyze All Data with AI'),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (aiReportAsync.hasError) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: Text(
                isAr
                    ? 'تعذر إنشاء التقرير بالذكاء الاصطناعي: ${aiReportAsync.error}'
                    : 'AI analysis failed: ${aiReportAsync.error}',
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ),
          ],
          if (report != null && report.markdown.isNotEmpty) ...[
            const SizedBox(height: 18),
            Divider(color: AdminBento.border(isDark)),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AdminBento.surfaceMuted(isDark),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AdminBento.border(isDark)),
              ),
              child: MarkdownBody(
                data: report.markdown,
                selectable: true,
                styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                    .copyWith(
                  p: TextStyle(
                    fontSize: 14,
                    height: 1.65,
                    color: AdminBento.textPrimary(isDark),
                  ),
                  h2: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                    height: 1.5,
                  ),
                  h3: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AdminBento.textPrimary(isDark),
                  ),
                  listBullet: TextStyle(
                    fontSize: 14,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
