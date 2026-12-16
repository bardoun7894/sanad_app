import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/content_conversion_analytics_provider.dart';

/// Content Analytics & Per-Content Rating Score card embedded inside
/// [AnalyticsScreen]. Ties articles/exercises to subscription & booking
/// conversions within a 7-day attribution window and lets admins inspect or
/// rate each content piece.
class ContentConversionAnalyticsCard extends ConsumerStatefulWidget {
  const ContentConversionAnalyticsCard({super.key});

  @override
  ConsumerState<ContentConversionAnalyticsCard> createState() =>
      _ContentConversionAnalyticsCardState();
}

class _ContentConversionAnalyticsCardState
    extends ConsumerState<ContentConversionAnalyticsCard> {
  String _typeFilter = 'all'; // all | article | exercise
  String _sortBy = 'conversions'; // conversions | rating | views

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(contentConversionAnalyticsProvider);

    final filtered = state.metrics.where((m) {
      if (_typeFilter == 'all') return true;
      return m.type == _typeFilter;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'rating':
          return b.ratingScore.compareTo(a.ratingScore);
        case 'views':
          return b.views.compareTo(a.views);
        case 'conversions':
        default:
          return (b.subscriptionConversions + b.bookingConversions)
              .compareTo(a.subscriptionConversions + a.bookingConversions);
      }
    });

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminGlass : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.adminBorder : AppColors.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_graph_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تحليلات المحتوى المرتبطة بالاشتراك والحجز وتقييم كل محتوى',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'نسبة التحويل للاشتراكات والجلسات خلال ٧ أيام من التفاعل مع المحتوى + درجة تقييم كل مادة',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تحديث تحليلات المحتوى',
                onPressed: () => ref
                    .read(contentConversionAnalyticsProvider.notifier)
                    .refresh(),
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Summary KPIs
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _MiniKpi(
                label: 'إجمالي المحتوى',
                value: '${state.metrics.length}',
                icon: Icons.article_outlined,
                color: AppColors.primary,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'تحويلات الاشتراك',
                value: '${state.totalSubscriptions}',
                icon: Icons.workspace_premium_rounded,
                color: Colors.amber.shade700,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'تحويلات الحجز',
                value: '${state.totalBookings}',
                icon: Icons.calendar_month_rounded,
                color: AppColors.statusSuccess,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'متوسط تقييم المحتوى',
                value: state.averageRatingScore > 0
                    ? '${state.averageRatingScore.toStringAsFixed(1)} / 5'
                    : '—',
                icon: Icons.star_rounded,
                color: Colors.orange,
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Filter & sort chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _FilterChip(
                label: 'الكل',
                selected: _typeFilter == 'all',
                onTap: () => setState(() => _typeFilter = 'all'),
              ),
              _FilterChip(
                label: 'المقالات',
                selected: _typeFilter == 'article',
                onTap: () => setState(() => _typeFilter = 'article'),
              ),
              _FilterChip(
                label: 'التمارين',
                selected: _typeFilter == 'exercise',
                onTap: () => setState(() => _typeFilter = 'exercise'),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: _sortBy,
                underline: const SizedBox.shrink(),
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'conversions',
                    child: Text('ترتيب: الأعلى تحويلاً'),
                  ),
                  DropdownMenuItem(
                    value: 'rating',
                    child: Text('ترتيب: الأعلى تقييماً'),
                  ),
                  DropdownMenuItem(
                    value: 'views',
                    child: Text('ترتيب: الأكثر مشاهدة'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _sortBy = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (state.isLoading && state.metrics.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else if (state.error != null && state.metrics.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'تعذر تحميل تحليلات المحتوى: ${state.error}',
                style: const TextStyle(color: AppColors.statusDanger),
              ),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'لا يوجد محتوى مطابق للفلتر الحالي.',
                style: TextStyle(
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 20,
                headingRowColor: WidgetStateProperty.all(
                  AppColors.primary.withValues(alpha: 0.08),
                ),
                columns: const [
                  DataColumn(label: Text('المحتوى')),
                  DataColumn(label: Text('النوع')),
                  DataColumn(label: Text('المشاهدات')),
                  DataColumn(label: Text('تحويل اشتراك')),
                  DataColumn(label: Text('تحويل حجز')),
                  DataColumn(label: Text('درجة التقييم')),
                  DataColumn(label: Text('تعديل التقييم')),
                ],
                rows: filtered.take(25).map((m) {
                  return DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 220,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                m.category,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? AppColors.adminTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      DataCell(
                        Text(m.type == 'exercise' ? 'تمرين' : 'مقال'),
                      ),
                      DataCell(Text('${m.views}')),
                      DataCell(
                        Text(
                          '${m.subscriptionConversions} (${m.subscriptionConversionRate.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            color: m.subscriptionConversions > 0
                                ? Colors.amber.shade700
                                : null,
                            fontWeight: m.subscriptionConversions > 0
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          '${m.bookingConversions} (${m.bookingConversionRate.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            color: m.bookingConversions > 0
                                ? AppColors.statusSuccess
                                : null,
                            fontWeight: m.bookingConversions > 0
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              m.ratingScore > 0
                                  ? m.ratingScore.toStringAsFixed(1)
                                  : '—',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (!m.isRatingExplicit && m.ratingScore > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '(تقديري)',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isDark
                                      ? AppColors.adminTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      DataCell(
                        IconButton(
                          tooltip: 'تحديد درجة تقييم المحتوى',
                          icon: const Icon(
                            Icons.rate_review_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          onPressed: () => _showRatingDialog(context, m),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showRatingDialog(
    BuildContext context,
    ContentConversionMetric metric,
  ) async {
    double selected = metric.ratingScore > 0 ? metric.ratingScore : 4.0;
    final confirmed = await showDialog<double>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('درجة تقييم المحتوى'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                metric.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 28),
                  const SizedBox(width: 8),
                  Text(
                    '${selected.toStringAsFixed(1)} / 5.0',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Slider(
                value: selected,
                min: 1.0,
                max: 5.0,
                divisions: 8,
                label: selected.toStringAsFixed(1),
                onChanged: (v) => setDialogState(() => selected = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('حفظ التقييم'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != null) {
      await ref
          .read(contentConversionAnalyticsProvider.notifier)
          .setContentRatingScore(
            contentId: metric.contentId,
            score: confirmed,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ درجة تقييم المحتوى بنجاح')),
        );
      }
    }
  }
}

class _MiniKpi extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isDark;

  const _MiniKpi({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? AppColors.adminTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primary.withValues(alpha: 0.18),
    );
  }
}
