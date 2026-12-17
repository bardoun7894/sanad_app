import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/content_conversion_analytics_provider.dart';

/// Content Analytics & Per-Content Rating Score card embedded inside
/// [AnalyticsScreen]. Displays real views, completions, 7-day subscription &
/// booking conversion attribution, and honest explicit ratings (never fake 3.0).
class ContentConversionAnalyticsCard extends ConsumerStatefulWidget {
  const ContentConversionAnalyticsCard({super.key});

  @override
  ConsumerState<ContentConversionAnalyticsCard> createState() =>
      _ContentConversionAnalyticsCardState();
}

class _ContentConversionAnalyticsCardState
    extends ConsumerState<ContentConversionAnalyticsCard> {
  String _typeFilter = 'all'; // all | article | exercise | video
  String _sortBy = 'conversions'; // conversions | views | completions | rating

  String _formatFreshness(DateTime? dt) {
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'آخر تحديث: الآن';
    if (diff.inMinutes < 60) return 'آخر تحديث: قبل ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'آخر تحديث: قبل ${diff.inHours} ساعة';
    return 'آخر تحديث: قبل ${diff.inDays} يوم';
  }

  String _typeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'exercise':
        return 'تمرين';
      case 'video':
      case 'podcast':
        return 'فيديو';
      default:
        return 'مقال';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(contentConversionAnalyticsProvider);

    final filtered = state.metrics.where((m) {
      if (_typeFilter == 'all') return true;
      if (_typeFilter == 'video') {
        return m.type == 'video' || m.type == 'podcast';
      }
      return m.type == _typeFilter;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'rating':
          return (b.ratingScore ?? -1.0).compareTo(a.ratingScore ?? -1.0);
        case 'views':
          return b.views.compareTo(a.views);
        case 'completions':
          return b.completions.compareTo(a.completions);
        case 'conversions':
        default:
          final convDiff = (b.subscriptionConversions + b.bookingConversions)
              .compareTo(a.subscriptionConversions + a.bookingConversions);
          if (convDiff != 0) return convDiff;
          return b.views.compareTo(a.views);
      }
    });

    final avgRating = state.averageRatingScore;
    final freshness = _formatFreshness(state.generatedAt);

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
                      'تحليلات المحتوى والتحويلات الحقيقية',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'المشاهدات، الإكمال، وتحويلات الاشتراك والحجز خلال 7 أيام من التفاعل + التقييمات الحقيقية فقط',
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
              if (freshness.isNotEmpty) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    state.cached ? '$freshness (محفوظة)' : freshness,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? AppColors.adminTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              OutlinedButton.icon(
                onPressed: state.isLoading
                    ? null
                    : () => ref
                        .read(contentConversionAnalyticsProvider.notifier)
                        .refresh(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('تحديث الآن'),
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
                label: 'المشاهدات',
                value: '${state.totalViews}',
                icon: Icons.visibility_outlined,
                color: AppColors.statusInfo,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'الإكمال',
                value: '${state.totalCompletions}',
                icon: Icons.check_circle_outline_rounded,
                color: Colors.teal,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'تحويلات الاشتراك (7 أيام)',
                value: '${state.totalSubscriptions}',
                icon: Icons.workspace_premium_rounded,
                color: Colors.amber.shade700,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'تحويلات الحجز (7 أيام)',
                value: '${state.totalBookings}',
                icon: Icons.calendar_month_rounded,
                color: AppColors.statusSuccess,
                isDark: isDark,
              ),
              _MiniKpi(
                label: 'متوسط التقييم الحقيقي',
                value: avgRating != null
                    ? '${avgRating.toStringAsFixed(1)} (${state.ratedCount})'
                    : 'غير متاح بعد',
                icon: Icons.star_rounded,
                color: avgRating != null ? Colors.orange : AppColors.textMuted,
                isDark: isDark,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Non-alarming partial-telemetry info banner when global views == 0
          if (!state.isLoading &&
              state.error == null &&
              state.metrics.isNotEmpty &&
              !state.hasLiveTelemetry) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.statusInfo.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.statusInfo.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppColors.statusInfo,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'تتبع المشاهدات والإكمال الحقيقي يبدأ مع إصدار التطبيق v1.2.2+، وتظهر التقييمات والمشاهدات الفعلية فور وصولها فقط.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Filter & sort chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _FilterChip(
                label: 'الكل',
                selected: _typeFilter == 'all',
                isDark: isDark,
                onTap: () => setState(() => _typeFilter = 'all'),
              ),
              _FilterChip(
                label: 'المقالات',
                selected: _typeFilter == 'article',
                isDark: isDark,
                onTap: () => setState(() => _typeFilter = 'article'),
              ),
              _FilterChip(
                label: 'التمارين',
                selected: _typeFilter == 'exercise',
                isDark: isDark,
                onTap: () => setState(() => _typeFilter = 'exercise'),
              ),
              _FilterChip(
                label: 'الفيديو',
                selected: _typeFilter == 'video',
                isDark: isDark,
                onTap: () => setState(() => _typeFilter = 'video'),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: _sortBy,
                underline: const SizedBox.shrink(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'conversions',
                    child: Text('ترتيب: الأعلى تحويلاً'),
                  ),
                  DropdownMenuItem(
                    value: 'views',
                    child: Text('ترتيب: الأكثر مشاهدة'),
                  ),
                  DropdownMenuItem(
                    value: 'completions',
                    child: Text('ترتيب: الأكثر إكمالاً'),
                  ),
                  DropdownMenuItem(
                    value: 'rating',
                    child: Text('ترتيب: الأعلى تقييماً'),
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
            Padding(
              padding: const EdgeInsets.all(28),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: AppColors.primary),
                    const SizedBox(height: 12),
                    Text(
                      'جارٍ تحميل تحليلات المحتوى...',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (state.error != null && state.metrics.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.statusDanger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.statusDanger.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.statusDanger,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'تعذر تحميل تحليلات المحتوى — تحقق من الاتصال أو أعد المحاولة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => ref
                        .read(contentConversionAnalyticsProvider.notifier)
                        .refresh(forceRefresh: true),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            )
          else if (state.metrics.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'لا يوجد محتوى مسجّل حالياً.',
                  style: TextStyle(
                    color: isDark
                        ? AppColors.adminTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'لا توجد نتائج مطابقة للفلتر الحالي.',
                      style: TextStyle(
                        color: isDark
                            ? AppColors.adminTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _typeFilter = 'all'),
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                      label: const Text('إعادة ضبط الفلتر'),
                    ),
                  ],
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                headingRowColor: WidgetStateProperty.all(
                  AppColors.primary.withValues(alpha: 0.08),
                ),
                columns: const [
                  DataColumn(label: Text('المحتوى')),
                  DataColumn(label: Text('النوع')),
                  DataColumn(label: Text('المشاهدات')),
                  DataColumn(label: Text('الإكمال')),
                  DataColumn(label: Text('تحويل اشتراك (7 أيام)')),
                  DataColumn(label: Text('تحويل حجز (7 أيام)')),
                  DataColumn(label: Text('التقييم')),
                  DataColumn(label: Text('تعديل التقييم')),
                ],
                rows: filtered.take(25).map((m) {
                  return DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 210,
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
                      DataCell(Text(_typeLabel(m.type))),
                      DataCell(
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text('${m.views}'),
                        ),
                      ),
                      DataCell(
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '${m.completions} (${m.completionRate.toStringAsFixed(1)}%)',
                          ),
                        ),
                      ),
                      DataCell(
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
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
                      ),
                      DataCell(
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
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
                      ),
                      DataCell(
                        m.ratingScore != null && m.ratingCount > 0
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 16,
                                    color: Colors.amber,
                                  ),
                                  const SizedBox(width: 4),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      '${m.ratingScore!.toStringAsFixed(1)} (${m.ratingCount})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (isDark
                                          ? Colors.white
                                          : AppColors.textMuted)
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'غير متاح بعد',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark
                                        ? AppColors.adminTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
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
    double selected = metric.ratingScore ?? 4.0;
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
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${selected.toStringAsFixed(1)} / 5.0',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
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
                  fontSize: 15,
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
  final bool isDark;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeFg = isDark ? Colors.white : AppColors.primary;
    final inactiveFg =
        isDark ? AppColors.adminTextSecondary : AppColors.textSecondary;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.14),
      backgroundColor: Colors.transparent,
      checkmarkColor: activeFg,
      labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? activeFg : inactiveFg,
      ),
      side: BorderSide(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.6)
            : (isDark ? AppColors.adminBorder : AppColors.borderLight),
      ),
    );
  }
}
