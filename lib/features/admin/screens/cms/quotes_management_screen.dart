import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/admin_content_provider.dart';
import '../../models/cms_models.dart';
import '../../widgets/cms_mobile_preview.dart';
import '../../widgets/monthly_calendar_import_dialog.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/providers/system_settings_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/glass_card.dart';

class QuotesManagementScreen extends ConsumerStatefulWidget {
  const QuotesManagementScreen({super.key});

  @override
  ConsumerState<QuotesManagementScreen> createState() =>
      _QuotesManagementScreenState();
}

class _QuotesManagementScreenState
    extends ConsumerState<QuotesManagementScreen> {
  final Set<String> _selectedIds = {};
  bool _bulkWorking = false;

  Future<void> _bulkToggleActive(bool active, bool isAr) async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    setState(() => _bulkWorking = true);
    try {
      await ref
          .read(adminContentProvider.notifier)
          .bulkSetQuotesActive(ids, active);
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            active
                ? (isAr
                      ? 'تم تفعيل ${ids.length} اقتباس'
                      : 'Activated ${ids.length} quotes')
                : (isAr
                      ? 'تم إيقاف ${ids.length} اقتباس'
                      : 'Deactivated ${ids.length} quotes'),
          ),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  Future<void> _bulkDelete(bool isAr) async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'تأكيد الحذف الجماعي' : 'Confirm Bulk Delete'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف ${ids.length} اقتباس نهائياً؟'
              : 'Permanently delete ${ids.length} selected quotes?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isAr ? 'حذف الكل' : 'Delete All'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _bulkWorking = true);
    try {
      await ref.read(adminContentProvider.notifier).bulkDeleteQuotes(ids);
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم حذف ${ids.length} اقتباس بنجاح'
                : 'Deleted ${ids.length} quotes',
          ),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  String _localizeQuoteCategory(String raw, bool isAr) {
    if (!isAr) return raw;
    switch (raw.toLowerCase()) {
      case 'general':
        return 'عام';
      case 'inspirational':
        return 'تحفيزي';
      case 'mental health':
        return 'صحة نفسية';
      case 'anxiety':
        return 'القلق';
      case 'hope':
        return 'الأمل';
      default:
        return raw;
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(adminContentProvider.notifier).loadQuotes();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminContentProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final settings =
        ref.watch(systemSettingsProvider).valueOrNull ?? const SystemSettings();
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final allSelected =
        state.quotes.isNotEmpty &&
        state.quotes.every((q) => _selectedIds.contains(q.id));

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isAr ? 'إدارة الاقتباسات اليومية' : 'Quotes Management',
          style: TextStyle(color: textColor),
        ),
        actions: [
          if (state.quotes.isNotEmpty)
            TextButton.icon(
              onPressed: () {
                setState(() {
                  if (allSelected) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds.addAll(state.quotes.map((q) => q.id));
                  }
                });
              },
              icon: Icon(
                allSelected
                    ? Icons.deselect_rounded
                    : Icons.select_all_rounded,
                size: 17,
              ),
              label: Text(
                allSelected
                    ? (isAr ? 'إلغاء التحديد' : 'Deselect all')
                    : (isAr ? 'تحديد الكل' : 'Select all'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: OutlinedButton.icon(
              onPressed: () => showMonthlyCalendarAndImportDialog(
                context,
                isAr: isAr,
                onImported: () =>
                    ref.read(adminContentProvider.notifier).loadQuotes(),
              ),
              icon: const Icon(Icons.calendar_month_rounded, size: 16),
              label: Text(
                isAr ? 'تقويم واستيراد الشهر' : 'Monthly Calendar & Import',
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textColor),
            tooltip: isAr ? 'تحديث' : 'Refresh',
            onPressed: () =>
                ref.read(adminContentProvider.notifier).loadQuotes(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showQuoteDialog(),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: GlassCard(
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                secondary: Icon(
                  settings.showDailyQuoteCard
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: settings.showDailyQuoteCard
                      ? AppColors.primary
                      : AppColors.statusWarning,
                ),
                title: Text(
                  isAr
                      ? 'إظهار بطاقة الاقتباسات اليومية في الصفحة الرئيسية'
                      : 'Show Daily Quotes Card on Home Screen',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  settings.showDailyQuoteCard
                      ? (isAr
                            ? 'ظاهرة حالياً — إيقاف المفتاح يخفيها فوراً دون حذف الاقتباسات أو جدولها'
                            : 'Visible now — turning off hides immediately without deleting quotes')
                      : (isAr
                            ? 'مخفية حالياً لتقليل ازدحام الرئيسية — يمكنك إعادتها في أي وقت'
                            : 'Currently hidden — turn on anytime to show again'),
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.65),
                    fontSize: 12,
                  ),
                ),
                value: settings.showDailyQuoteCard,
                onChanged: (v) async {
                  await ref
                      .read(systemSettingsProvider.notifier)
                      .updateSetting('show_daily_quote_card', v);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          v
                              ? (isAr
                                    ? 'تم إظهار بطاقة الاقتباسات اليومية في الرئيسية'
                                    : 'Daily Quote card enabled on Home')
                              : (isAr
                                    ? 'تم إخفاء بطاقة الاقتباسات اليومية مؤقتاً'
                                    : 'Daily Quote card hidden on Home'),
                        ),
                        backgroundColor: AppColors.statusSuccess,
                      ),
                    );
                  }
                },
              ),
            ),
          ),
          if (_selectedIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isAr
                          ? 'تم تحديد ${_selectedIds.length} اقتباس'
                          : '${_selectedIds.length} selected',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _bulkWorking
                          ? null
                          : () => _bulkToggleActive(true, isAr),
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: Text(isAr ? 'تفعيل المحدد' : 'Activate'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _bulkWorking
                          ? null
                          : () => _bulkToggleActive(false, isAr),
                      icon: const Icon(Icons.pause_circle_outline, size: 16),
                      label: Text(isAr ? 'إيقاف المحدد' : 'Deactivate'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _bulkWorking ? null : () => _bulkDelete(isAr),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: Text(isAr ? 'حذف المحدد' : 'Delete'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _selectedIds.clear()),
                      child: Text(isAr ? 'إلغاء التحديد' : 'Clear'),
                    ),
                  ],
                ),
              ),
            ),
          if (state.isLoading && state.quotes.isNotEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: LinearProgressIndicator(color: AppColors.primary),
            ),
          Expanded(
            child: state.isLoading && state.quotes.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isAr
                              ? 'جارٍ تحميل الاقتباسات اليومية...'
                              : 'Loading daily quotes...',
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.7),
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  )
                : state.error != null && state.quotes.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: GlassCard(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppColors.statusDanger,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    isAr
                                        ? 'تعذر تحميل الاقتباسات اليومية — تحقق من الاتصال أو أعد المحاولة'
                                        : 'Could not load daily quotes — check your connection and retry',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed: () => ref
                                        .read(adminContentProvider.notifier)
                                        .loadQuotes(),
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text(
                                      isAr ? 'إعادة المحاولة' : 'Retry',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    : state.quotes.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 460),
                                child: GlassCard(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.format_quote_rounded,
                                        size: 48,
                                        color: AppColors.primary
                                            .withValues(alpha: 0.65),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        isAr
                                            ? 'لا توجد اقتباسات يومية حالياً'
                                            : 'No daily quotes yet',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: textColor,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        isAr
                                            ? 'أضف أول اقتباس يومي أو استورد جدول الشهر كاملاً بضغطة واحدة.'
                                            : 'Add your first daily quote or import a monthly calendar.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color:
                                              textColor.withValues(alpha: 0.65),
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 10,
                                        alignment: WrapAlignment.center,
                                        children: [
                                          FilledButton.icon(
                                            onPressed: () => _showQuoteDialog(),
                                            icon: const Icon(Icons.add_rounded),
                                            label: Text(
                                              isAr
                                                  ? 'إضافة اقتباس'
                                                  : 'Add Quote',
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                showMonthlyCalendarAndImportDialog(
                                              context,
                                              isAr: isAr,
                                              onImported: () => ref
                                                  .read(
                                                    adminContentProvider
                                                        .notifier,
                                                  )
                                                  .loadQuotes(),
                                            ),
                                            icon: const Icon(
                                              Icons.calendar_month_rounded,
                                              size: 18,
                                            ),
                                            label: Text(
                                              isAr
                                                  ? 'استيراد تقويم الشهر'
                                                  : 'Import Calendar',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(24),
                            itemCount: state.quotes.length,
                            itemBuilder: (context, index) {
                              final quote = state.quotes[index];
                              final isSelected = _selectedIds.contains(quote.id);
                              final dateLabel = quote.publishDate != null
                                  ? '${quote.publishDate!.year}-${quote.publishDate!.month.toString().padLeft(2, '0')}-${quote.publishDate!.day.toString().padLeft(2, '0')}'
                                  : null;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: GlassCard(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Flexible(
                                            child: Wrap(
                                              spacing: 8,
                                              runSpacing: 6,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Checkbox(
                                                  value: isSelected,
                                                  activeColor:
                                                      AppColors.primary,
                                                  onChanged: (v) {
                                                    setState(() {
                                                      if (v == true) {
                                                        _selectedIds
                                                            .add(quote.id);
                                                      } else {
                                                        _selectedIds
                                                            .remove(quote.id);
                                                      }
                                                    });
                                                  },
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    _localizeQuoteCategory(
                                                      quote.category,
                                                      isAr,
                                                    ),
                                                    style: const TextStyle(
                                                      color: AppColors.primary,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: (quote.isActive
                                                            ? AppColors
                                                                .statusSuccess
                                                            : AppColors
                                                                .statusWarning)
                                                        .withValues(
                                                          alpha: 0.14,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          999,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    quote.isActive
                                                        ? (isAr
                                                            ? 'مفعّل'
                                                            : 'Active')
                                                        : (isAr
                                                            ? 'موقوف'
                                                            : 'Paused'),
                                                    style: TextStyle(
                                                      color: quote.isActive
                                                          ? AppColors
                                                              .statusSuccess
                                                          : AppColors
                                                              .statusWarning,
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                if (dateLabel != null)
                                                  Directionality(
                                                    textDirection:
                                                        TextDirection.ltr,
                                                    child: Text(
                                                      dateLabel,
                                                      style: TextStyle(
                                                        color: textColor
                                                            .withValues(
                                                              alpha: 0.6,
                                                            ),
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Row(
                                            children: [
                                              IconButton(
                                                tooltip: isAr
                                                    ? 'معاينة على الهاتف'
                                                    : 'Mobile Preview',
                                                icon: Icon(
                                                  Icons.phone_iphone_rounded,
                                                  color: textColor.withValues(
                                                    alpha: 0.6,
                                                  ),
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    showCmsMobilePreviewDialog(
                                                      context,
                                                      kind: CmsPreviewKind
                                                          .dailyQuote,
                                                      title:
                                                          _localizeQuoteCategory(
                                                            quote.category,
                                                            isAr,
                                                          ),
                                                      body: quote.text,
                                                      author: quote.author,
                                                      category:
                                                          _localizeQuoteCategory(
                                                            quote.category,
                                                            isAr,
                                                          ),
                                                      isDraft: !quote.isActive,
                                                    ),
                                              ),
                                              IconButton(
                                                tooltip:
                                                    isAr ? 'تعديل' : 'Edit',
                                                icon: Icon(
                                                  Icons.edit_outlined,
                                                  color: textColor.withValues(
                                                    alpha: 0.6,
                                                  ),
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    _showQuoteDialog(quote),
                                              ),
                                              IconButton(
                                                tooltip:
                                                    isAr ? 'حذف' : 'Delete',
                                                icon: Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: AppColors.error
                                                      .withValues(alpha: 0.7),
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    _deleteQuote(quote.id),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        '«${quote.text}»',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontStyle: FontStyle.italic,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        '— ${quote.author}',
                                        style: TextStyle(
                                          color:
                                              textColor.withValues(alpha: 0.6),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  void _showQuoteDialog([DailyQuote? quote]) {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final textController = TextEditingController(text: quote?.text);
    final textEnController = TextEditingController(text: quote?.textEn);
    final authorController = TextEditingController(text: quote?.author);
    final authorEnController = TextEditingController(text: quote?.authorEn);
    String category = quote?.category ?? 'General';
    bool isActive = quote?.isActive ?? true;
    bool notifyUsers = false;

    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
        final primaryText = isDark ? Colors.white : AppColors.textPrimary;
        final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;
        final borderColor = isDark ? AppColors.adminBorder : AppColors.border;
        return StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            backgroundColor: dialogBg,
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    quote == null
                        ? (isAr ? 'إضافة اقتباس يومي' : 'Add Quote')
                        : (isAr ? 'تعديل الاقتباس' : 'Edit Quote'),
                    style: TextStyle(color: primaryText),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => showCmsMobilePreviewDialog(
                    context,
                    kind: CmsPreviewKind.dailyQuote,
                    title: _localizeQuoteCategory(category, isAr),
                    body: textController.text.trim(),
                    author: authorController.text.trim().isEmpty
                        ? 'سند ثيرابي'
                        : authorController.text.trim(),
                    category: _localizeQuoteCategory(category, isAr),
                    isDraft: !isActive,
                  ),
                  icon: const Icon(Icons.phone_iphone_rounded, size: 17),
                  label: Text(isAr ? 'معاينة' : 'Preview'),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: textController,
                      maxLines: 3,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: primaryText),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'نص الاقتباس (بالعربية) *'
                            : 'Quote (Arabic) *',
                        labelStyle: TextStyle(color: secondaryText),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: textEnController,
                      maxLines: 3,
                      style: TextStyle(color: primaryText),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'نص الاقتباس (بالإنجليزية)'
                            : 'Quote (English)',
                        labelStyle: TextStyle(color: secondaryText),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: authorController,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: primaryText),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'القائل / المصدر (بالعربية)'
                            : 'Author (Arabic)',
                        labelStyle: TextStyle(color: secondaryText),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: authorEnController,
                      style: TextStyle(color: primaryText),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'القائل / المصدر (بالإنجليزية)'
                            : 'Author (English)',
                        labelStyle: TextStyle(color: secondaryText),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      dropdownColor: dialogBg,
                      style: TextStyle(color: primaryText),
                      decoration: InputDecoration(
                        labelText: isAr ? 'التصنيف' : 'Category',
                        labelStyle: TextStyle(color: secondaryText),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: borderColor),
                        ),
                      ),
                      items:
                          [
                            'General',
                            'Inspirational',
                            'Mental Health',
                            'Anxiety',
                            'Hope',
                          ].map((c) {
                            return DropdownMenuItem(
                              value: c,
                              child: Text(_localizeQuoteCategory(c, isAr)),
                            );
                          }).toList(),
                      onChanged: (v) => setLocal(() => category = v!),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: isActive,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => setLocal(() {
                        isActive = v;
                        if (!v) notifyUsers = false;
                      }),
                      title: Text(
                        isAr ? 'مفعّل في التطبيق' : 'Active in app',
                        style: TextStyle(color: primaryText, fontSize: 14),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      value: isActive && notifyUsers,
                      activeColor: AppColors.primary,
                      onChanged: isActive
                          ? (v) => setLocal(() => notifyUsers = v ?? false)
                          : null,
                      title: Text(
                        isAr ? 'إشعار جميع المستخدمين' : 'Notify all users',
                        style: TextStyle(color: primaryText, fontSize: 14),
                      ),
                      subtitle: Text(
                        isAr
                            ? 'يرسل إشعاراً وتنبيهاً داخل الجرس لكل مستخدم.'
                            : 'Sends a push + bell entry to every user.',
                        style: TextStyle(color: secondaryText, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (textController.text.trim().isEmpty) return;
                  final newQuote = DailyQuote(
                    id: quote?.id ?? '',
                    text: textController.text.trim(),
                    textEn: textEnController.text.trim(),
                    author: authorController.text.trim().isEmpty
                        ? 'سند ثيرابي'
                        : authorController.text.trim(),
                    authorEn: authorEnController.text.trim(),
                    category: category,
                    isActive: isActive,
                    publishDate: quote?.publishDate ?? DateTime.now(),
                  );
                  if (quote == null) {
                    await ref
                        .read(adminContentProvider.notifier)
                        .addQuote(
                          newQuote,
                          notifyUsers: isActive && notifyUsers,
                        );
                  } else {
                    await ref
                        .read(adminContentProvider.notifier)
                        .updateQuote(
                          newQuote,
                          notifyUsers: isActive && notifyUsers,
                        );
                  }
                  if (!context.mounted) return;
                  Navigator.pop(context);
                },
                child: Text(isAr ? 'حفظ' : 'Save'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _deleteQuote(String id) async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
        final primaryText = isDark ? Colors.white : AppColors.textPrimary;
        final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;
        return AlertDialog(
          backgroundColor: dialogBg,
          title: Text(
            isAr ? 'تأكيد الحذف' : 'Confirm Delete',
            style: TextStyle(color: primaryText),
          ),
          content: Text(
            isAr
                ? 'هل أنت متأكد من حذف هذا الاقتباس؟'
                : 'Are you sure you want to delete this quote?',
            style: TextStyle(color: secondaryText),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                isAr ? 'حذف' : 'Delete',
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );
    if (confirm == true) {
      await ref.read(adminContentProvider.notifier).deleteQuote(id);
    }
  }
}
