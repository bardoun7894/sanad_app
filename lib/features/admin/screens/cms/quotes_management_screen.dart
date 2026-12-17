import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/admin_content_provider.dart';
import '../../models/cms_models.dart';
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
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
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
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  quote.category.toUpperCase(),
                                                  style: const TextStyle(
                                                    color: AppColors.primary,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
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
                                                              alpha: 0.6),
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          Row(
                                            children: [
                                              IconButton(
                                                icon: Icon(
                                                  Icons.edit_outlined,
                                                  color: textColor.withValues(
                                                    alpha: 0.5,
                                                  ),
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    _showQuoteDialog(quote),
                                              ),
                                              IconButton(
                                                icon: Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: AppColors.error
                                                      .withValues(alpha: 0.5),
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    _deleteQuote(quote.id),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        '"${quote.text}"',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 16,
                                          fontStyle: FontStyle.italic,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        '- ${quote.author}',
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
    final textController = TextEditingController(text: quote?.text);
    final textEnController = TextEditingController(text: quote?.textEn);
    final authorController = TextEditingController(text: quote?.author);
    final authorEnController = TextEditingController(text: quote?.authorEn);
    String category = quote?.category ?? 'General';
    bool notifyUsers = true;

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
        title: Text(
          quote == null ? 'Add Quote' : 'Edit Quote',
          style: TextStyle(color: primaryText),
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
                    labelText: 'Quote (Arabic) *',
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
                    labelText: 'Quote (English)',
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
                    labelText: 'Author (Arabic)',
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
                    labelText: 'Author (English)',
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
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: primaryText,
              ),
              decoration: InputDecoration(
                labelText: 'Category',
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
                    return DropdownMenuItem(value: c, child: Text(c));
                  }).toList(),
              onChanged: (v) => category = v!,
                ),
                const SizedBox(height: 16),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: notifyUsers,
                  activeColor: AppColors.primary,
                  onChanged: (v) =>
                      setLocal(() => notifyUsers = v ?? false),
                  title: Text(
                    'Notify all users',
                    style: TextStyle(color: primaryText, fontSize: 14),
                  ),
                  subtitle: Text(
                    'Sends a push + bell entry to every user.',
                    style:
                        TextStyle(color: secondaryText, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final newQuote = DailyQuote(
                id: quote?.id ?? '',
                text: textController.text.trim(),
                textEn: textEnController.text.trim(),
                author: authorController.text.trim(),
                authorEn: authorEnController.text.trim(),
                category: category,
                publishDate: quote?.publishDate ?? DateTime.now(),
              );
              if (quote == null) {
                await ref
                    .read(adminContentProvider.notifier)
                    .addQuote(newQuote, notifyUsers: notifyUsers);
              } else {
                await ref
                    .read(adminContentProvider.notifier)
                    .updateQuote(newQuote, notifyUsers: notifyUsers);
              }
              if (!context.mounted) return;
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
      );
      },
    );
  }

  void _deleteQuote(String id) async {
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
          'Confirm Delete',
          style: TextStyle(color: primaryText),
        ),
        content: Text(
          'Are you sure you want to delete this quote?',
          style: TextStyle(color: secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.error),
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
