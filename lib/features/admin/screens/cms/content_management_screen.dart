import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../providers/admin_content_provider.dart';
import '../../models/cms_models.dart';
import '../../widgets/admin_templates_sheet.dart';
import '../../widgets/cms_mobile_preview.dart';
import '../../widgets/pre_publish_media_validator.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/glass_card.dart';
import 'cms_editor_helpers.dart';
import 'rich_text_helpers.dart';

enum _ContentStatusFilter { all, published, drafts }

class ContentManagementScreen extends ConsumerStatefulWidget {
  const ContentManagementScreen({super.key});

  @override
  ConsumerState<ContentManagementScreen> createState() =>
      _ContentManagementScreenState();
}

class _ContentManagementScreenState
    extends ConsumerState<ContentManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentTab = 0;
  final Set<String> _selectedContentIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  _ContentStatusFilter _statusFilter = _ContentStatusFilter.all;
  bool _bulkWorking = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          _currentTab = _tabController.index;
          _selectedContentIds.clear();
        });
      }
    });
    Future.microtask(() {
      ref.read(adminContentProvider.notifier).loadContent();
      ref.read(adminContentProvider.notifier).loadQuotes();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _bulkSetPublished(bool publish, bool isAr) async {
    final ids = _selectedContentIds.toList();
    if (ids.isEmpty) return;
    setState(() => _bulkWorking = true);
    try {
      await ref
          .read(adminContentProvider.notifier)
          .bulkSetContentPublished(ids, publish);
      if (!mounted) return;
      setState(() => _selectedContentIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            publish
                ? (isAr
                      ? 'تم نشر ${ids.length} عنصر بنجاح'
                      : 'Published ${ids.length} items')
                : (isAr
                      ? 'تم تحويل ${ids.length} عنصر إلى مسودة'
                      : 'Moved ${ids.length} items to draft'),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  Future<void> _bulkChangeCategory(bool isAr) async {
    final ids = _selectedContentIds.toList();
    if (ids.isEmpty) return;
    final ctrl = TextEditingController();
    final newCategory = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isAr ? 'تغيير تصنيف العناصر المحددة' : 'Change Category for Selected',
        ),
        content: TextField(
          controller: ctrl,
          textDirection: TextDirection.rtl,
          decoration: InputDecoration(
            labelText: isAr ? 'التصنيف الجديد' : 'New Category',
            hintText: isAr ? 'مثال: القلق، النوم، التوازن' : 'e.g. Anxiety',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty) Navigator.pop(ctx, v);
            },
            child: Text(isAr ? 'تطبيق' : 'Apply'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newCategory == null || newCategory.isEmpty) return;
    setState(() => _bulkWorking = true);
    try {
      await ref
          .read(adminContentProvider.notifier)
          .bulkUpdateContentCategory(ids, newCategory);
      if (!mounted) return;
      setState(() => _selectedContentIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم تحديث تصنيف ${ids.length} عنصر إلى «$newCategory»'
                : 'Updated category for ${ids.length} items',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  Future<void> _bulkDeleteSelected(bool isAr) async {
    final ids = _selectedContentIds.toList();
    if (ids.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'تأكيد الحذف الجماعي' : 'Confirm Bulk Delete'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف ${ids.length} عنصر نهائياً؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Permanently delete ${ids.length} selected content items?',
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
      await ref.read(adminContentProvider.notifier).bulkDeleteContent(ids);
      if (!mounted) return;
      setState(() => _selectedContentIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم حذف ${ids.length} عنصر بنجاح'
                : 'Deleted ${ids.length} items',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminContentProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor =
        theme.textTheme.bodyLarge?.color ??
        (isDark ? Colors.white : AppColors.textPrimary);

    final articles = state.contentList
        .where((c) => c.type == ContentType.article)
        .toList();
    final exercises = state.contentList
        .where((c) => c.type == ContentType.exercise)
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isAr ? 'إدارة المحتوى' : 'Content Management',
          style: TextStyle(color: textColor),
        ),
        actions: [
          if (_currentTab > 0 && state.contentList.any((c) => !c.isPublished))
            TextButton.icon(
              icon: const Icon(Icons.publish_rounded, color: AppColors.primary),
              label: Text(
                isAr ? 'نشر جميع المسودات' : 'Publish all drafts',
                style: const TextStyle(color: AppColors.primary),
              ),
              onPressed: () => _publishAllDrafts(state.contentList),
            ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textColor),
            tooltip: isAr ? 'تحديث' : 'Refresh',
            onPressed: () {
              ref.read(adminContentProvider.notifier).loadContent();
              ref.read(adminContentProvider.notifier).loadQuotes();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: isDark
              ? Colors.white54
              : AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          tabs: [
            Tab(text: isAr ? 'النصيحة اليومية' : 'Daily Tip'),
            Tab(text: isAr ? 'المقالات' : 'Articles'),
            Tab(text: isAr ? 'التمارين' : 'Exercises'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_currentTab == 0) {
            _showQuoteDialog();
          } else {
            _showContentDialog(
              defaultType: _currentTab == 2
                  ? ContentType.exercise
                  : ContentType.article,
            );
          }
        },
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDailyTipTab(state, textColor, isDark, isAr),
          _buildContentList(
            articles,
            textColor,
            isDark,
            isAr,
            isAr ? 'لا توجد مقالات بعد' : 'No articles yet',
          ),
          _buildContentList(
            exercises,
            textColor,
            isDark,
            isAr,
            isAr ? 'لا توجد تمارين بعد' : 'No exercises yet',
          ),
        ],
      ),
    );
  }

  Widget _buildDailyTipTab(
    dynamic state,
    Color textColor,
    bool isDark,
    bool isAr,
  ) {
    if (state.isLoading && state.quotes.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (state.quotes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lightbulb_outline,
              size: 64,
              color: textColor.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              isAr ? 'لا توجد نصائح يومية بعد' : 'No daily tips yet',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.5),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isAr ? 'اضغط + لإضافة نصيحة يومية' : 'Tap + to add a daily tip',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.3),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: state.quotes.length,
      itemBuilder: (context, index) {
        final quote = state.quotes[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: GlassCard(
            color: isDark
                ? AppColors.surfaceGlass.withValues(alpha: 0.6)
                : Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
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
                    Row(
                      children: [
                        IconButton(
                          tooltip: isAr ? 'معاينة على الهاتف' : 'Preview',
                          icon: Icon(
                            Icons.phone_iphone_rounded,
                            color: textColor.withValues(alpha: 0.55),
                            size: 20,
                          ),
                          onPressed: () => showCmsMobilePreviewDialog(
                            context,
                            kind: CmsPreviewKind.dailyQuote,
                            title: quote.category,
                            body: quote.text,
                            author: quote.author,
                            category: quote.category,
                          ),
                        ),
                        IconButton(
                          tooltip: isAr ? 'تعديل' : 'Edit',
                          icon: Icon(
                            Icons.edit_outlined,
                            color: textColor.withValues(alpha: 0.5),
                            size: 20,
                          ),
                          onPressed: () => _showQuoteDialog(quote),
                        ),
                        IconButton(
                          tooltip: isAr ? 'حذف' : 'Delete',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.error.withValues(alpha: 0.5),
                            size: 20,
                          ),
                          onPressed: () => _deleteQuote(quote.id),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '«${quote.text}»',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontStyle: FontStyle.italic,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '— ${quote.author}',
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildContentList(
    List<AppContent> items,
    Color textColor,
    bool isDark,
    bool isAr,
    String emptyLabel,
  ) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = items.where((item) {
      if (_statusFilter == _ContentStatusFilter.published &&
          !item.isPublished) {
        return false;
      }
      if (_statusFilter == _ContentStatusFilter.drafts && item.isPublished) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay =
            '${item.title} ${item.titleEn} ${item.category} ${item.categoryEn} ${item.contentText ?? ''}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    final visibleIds = filtered.map((e) => e.id).toSet();
    final selectedVisibleCount = _selectedContentIds
        .where(visibleIds.contains)
        .length;
    final allVisibleSelected =
        filtered.isNotEmpty && selectedVisibleCount == filtered.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    hintText: isAr
                        ? 'بحث في العنوان أو التصنيف...'
                        : 'Search title or category...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              ChoiceChip(
                label: Text(isAr ? 'الكل (${items.length})' : 'All (${items.length})'),
                selected: _statusFilter == _ContentStatusFilter.all,
                onSelected: (_) =>
                    setState(() => _statusFilter = _ContentStatusFilter.all),
              ),
              ChoiceChip(
                label: Text(
                  isAr
                      ? 'منشور (${items.where((i) => i.isPublished).length})'
                      : 'Published',
                ),
                selected: _statusFilter == _ContentStatusFilter.published,
                onSelected: (_) => setState(
                  () => _statusFilter = _ContentStatusFilter.published,
                ),
              ),
              ChoiceChip(
                label: Text(
                  isAr
                      ? 'مسودة (${items.where((i) => !i.isPublished).length})'
                      : 'Drafts',
                ),
                selected: _statusFilter == _ContentStatusFilter.drafts,
                onSelected: (_) =>
                    setState(() => _statusFilter = _ContentStatusFilter.drafts),
              ),
              if (filtered.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (allVisibleSelected) {
                        _selectedContentIds.removeAll(visibleIds);
                      } else {
                        _selectedContentIds.addAll(visibleIds);
                      }
                    });
                  },
                  icon: Icon(
                    allVisibleSelected
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                    size: 18,
                  ),
                  label: Text(
                    allVisibleSelected
                        ? (isAr ? 'إلغاء تحديد الكل' : 'Deselect all')
                        : (isAr
                              ? 'تحديد الكل (${filtered.length})'
                              : 'Select all (${filtered.length})'),
                  ),
                ),
            ],
          ),
        ),
        if (_selectedContentIds.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                        ? 'تم تحديد ${_selectedContentIds.length} عنصر'
                        : '${_selectedContentIds.length} selected',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _bulkWorking
                        ? null
                        : () => _bulkSetPublished(true, isAr),
                    icon: const Icon(Icons.publish_rounded, size: 16),
                    label: Text(isAr ? 'نشر المحدد' : 'Publish'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _bulkWorking
                        ? null
                        : () => _bulkSetPublished(false, isAr),
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: Text(isAr ? 'تحويل لمسودة' : 'Move to Draft'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _bulkWorking
                        ? null
                        : () => _bulkChangeCategory(isAr),
                    icon: const Icon(Icons.label_outline_rounded, size: 16),
                    label: Text(isAr ? 'تغيير التصنيف' : 'Change Category'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _bulkWorking
                        ? null
                        : () => _bulkDeleteSelected(isAr),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: Text(isAr ? 'حذف المحدد' : 'Delete'),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _selectedContentIds.clear()),
                    child: Text(isAr ? 'إلغاء التحديد' : 'Clear'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.article_outlined,
                        size: 64,
                        color: textColor.withValues(alpha: 0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        items.isEmpty
                            ? emptyLabel
                            : (isAr
                                  ? 'لا توجد نتائج مطابقة للفلتر'
                                  : 'No matching items'),
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.5),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAr ? 'اضغط + للإضافة' : 'Tap + to add',
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.3),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    return _buildContentCard(
                      filtered[index],
                      textColor,
                      isDark,
                      isAr,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildContentCard(
    AppContent item,
    Color textColor,
    bool isDark,
    bool isAr,
  ) {
    final selected = _selectedContentIds.contains(item.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        color: isDark
            ? AppColors.surfaceGlass.withValues(alpha: 0.6)
            : Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Checkbox(
                  value: selected,
                  activeColor: AppColors.primary,
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _selectedContentIds.add(item.id);
                      } else {
                        _selectedContentIds.remove(item.id);
                      }
                    });
                  },
                ),
                // Type icon
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getContentIcon(item.type),
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                // Title and category
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              item.category,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: item.categoryEn.trim().isNotEmpty
                                  ? Colors.teal.withValues(alpha: 0.12)
                                  : Colors.amber.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              item.categoryEn.trim().isNotEmpty
                                  ? 'EN: ${item.categoryEn}'
                                  : (isAr ? 'وسم إنجليزي ناقص' : 'EN Tag Missing'),
                              style: TextStyle(
                                color: item.categoryEn.trim().isNotEmpty
                                    ? Colors.teal
                                    : Colors.amber.shade800,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: item.isPublished
                                  ? Colors.green.withValues(alpha: 0.1)
                                  : Colors.orange.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              item.isPublished
                                  ? (isAr ? 'منشور' : 'Published')
                                  : (isAr ? 'مسودة' : 'Draft'),
                              style: TextStyle(
                                color: item.isPublished
                                    ? Colors.green
                                    : Colors.orange,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Action buttons
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: isAr ? 'معاينة على الهاتف' : 'Mobile Preview',
                      icon: Icon(
                        Icons.phone_iphone_rounded,
                        color: textColor.withValues(alpha: 0.55),
                        size: 20,
                      ),
                      onPressed: () => showCmsMobilePreviewDialog(
                        context,
                        kind: CmsPreviewKind.content,
                        title: item.title,
                        body: item.contentText ?? '',
                        category: item.category,
                        imageUrl: item.mediaUrl,
                        mediaLink: item.linkUrl,
                        isDraft: !item.isPublished,
                      ),
                    ),
                    IconButton(
                      tooltip: isAr ? 'تعديل' : 'Edit',
                      icon: Icon(
                        Icons.edit_outlined,
                        color: textColor.withValues(alpha: 0.5),
                        size: 20,
                      ),
                      onPressed: () => _showContentDialog(
                        content: item,
                        defaultType: item.type,
                      ),
                    ),
                    IconButton(
                      tooltip: isAr ? 'حذف' : 'Delete',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.error.withValues(alpha: 0.5),
                        size: 20,
                      ),
                      onPressed: () => _deleteContent(item.id),
                    ),
                  ],
                ),
              ],
            ),
            // Content preview
            if (item.contentText != null && item.contentText!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                item.contentText!.length > 100
                    ? '${item.contentText!.substring(0, 100)}...'
                    : item.contentText!,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.6),
                  fontSize: 13,
                ),
              ),
            ],
            // URLs
            if (item.mediaUrl != null || item.linkUrl != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (item.mediaUrl != null)
                    _buildUrlChip(
                      Icons.image_outlined,
                      isAr ? 'صورة مرفقة' : 'Media',
                      textColor,
                    ),
                  if (item.linkUrl != null)
                    _buildUrlChip(
                      Icons.link_outlined,
                      isAr ? 'رابط خارجي' : 'Link',
                      textColor,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUrlChip(IconData icon, String label, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: textColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: textColor.withValues(alpha: 0.5)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.5),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getContentIcon(ContentType type) {
    switch (type) {
      case ContentType.article:
        return Icons.article_outlined;
      case ContentType.video:
        return Icons.play_circle_outline_rounded;
      case ContentType.exercise:
        return Icons.fitness_center_outlined;
    }
  }

  void _showQuoteDialog([DailyQuote? quote]) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
    final primaryText = isDark ? Colors.white : AppColors.textPrimary;
    final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;
    final borderColor = isDark ? Colors.white24 : AppColors.border;
    final textController = TextEditingController(text: quote?.text);
    final authorController = TextEditingController(text: quote?.author);
    String category = quote?.category ?? 'General';
    bool notifyUsers = true;

    showDialog(
      context: context,
      builder: (context) => Theme(
        data: theme,
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: dialogBg,
            title: Text(
              quote == null ? 'Add Daily Tip' : 'Edit Daily Tip',
              style: TextStyle(color: primaryText),
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: textController,
                    maxLines: 4,
                    style: TextStyle(color: primaryText),
                    decoration: InputDecoration(
                      labelText: 'Tip / Quote Text',
                      labelStyle: TextStyle(color: secondaryText),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderSide: BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: authorController,
                    style: TextStyle(color: primaryText),
                    decoration: InputDecoration(
                      labelText: 'Author (optional)',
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
                            ]
                            .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)),
                            )
                            .toList(),
                    onChanged: (v) => setDialogState(() => category = v!),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    value: notifyUsers,
                    activeColor: AppColors.primary,
                    onChanged: (v) =>
                        setDialogState(() => notifyUsers = v ?? false),
                    title: Text(
                      'Notify all users',
                      style: TextStyle(color: primaryText, fontSize: 14),
                    ),
                    subtitle: Text(
                      'Push + bell entry to every user when saved.',
                      style: TextStyle(color: secondaryText, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: () async {
                  if (textController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Tip text is required'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                    return;
                  }
                  final newQuote = DailyQuote(
                    id: quote?.id ?? '',
                    text: textController.text.trim(),
                    author: authorController.text.trim().isNotEmpty
                        ? authorController.text.trim()
                        : 'Sanad',
                    category: category,
                    textEn: quote?.textEn ?? '',
                    authorEn: quote?.authorEn ?? '',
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
                child: Text(quote == null ? 'Add' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _deleteQuote(String id) async {
    final outerTheme = Theme.of(context);
    final isDark = outerTheme.brightness == Brightness.dark;
    final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
    final primaryText = isDark ? Colors.white : AppColors.textPrimary;
    final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Theme(
        data: outerTheme,
        child: AlertDialog(
          backgroundColor: dialogBg,
          title: Text('Confirm Delete', style: TextStyle(color: primaryText)),
          content: Text(
            'Delete this daily tip?',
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
        ),
      ),
    );
    if (confirm == true) {
      await ref.read(adminContentProvider.notifier).deleteQuote(id);
    }
  }

  void _showContentDialog({
    AppContent? content,
    ContentType defaultType = ContentType.article,
  }) {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final existingItems = ref.read(adminContentProvider).contentList;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
    final primaryText = isDark ? Colors.white : AppColors.textPrimary;
    final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;
    final hintText = isDark ? Colors.white30 : AppColors.textMuted;
    final borderColor = isDark ? Colors.white24 : AppColors.border;
    final cardSurface = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : const Color(0xFFF8FAFC);
    final isEditing = content != null;
    final titleController = TextEditingController(text: content?.title ?? '');
    final titleEnController = TextEditingController(
      text: content?.titleEn ?? '',
    );
    final categoryController = TextEditingController(
      text: content?.category ?? '',
    );
    final categoryEnController = TextEditingController(
      text: content?.categoryEn ?? '',
    );
    final tagsEnController = TextEditingController(
      text: (content?.tagsEn ?? const <String>[]).join(', '),
    );
    final descriptionFocusNode = FocusNode();
    final descriptionController = TextEditingController(
      text: content?.contentText ?? '',
    );
    final descriptionEnController = TextEditingController(
      text: content?.contentTextEn ?? '',
    );
    final mediaUrlController = TextEditingController(
      text: content?.mediaUrl ?? '',
    );
    final linkUrlController = TextEditingController(
      text: content?.linkUrl ?? '',
    );
    ContentType type = content?.type ?? defaultType;
    bool isPublished = content?.isPublished ?? true;
    bool notifyUsers = true;
    final selectedMoodTags = <String>{
      ...(content?.moodTags ?? const <String>[]),
    };
    const allMoodTags = <String>[
      'happy',
      'calm',
      'sad',
      'anxious',
      'tired',
      'energetic',
      'angry',
    ];
    const moodTagAr = <String, String>{
      'happy': 'سعيد',
      'calm': 'هادئ',
      'sad': 'حزين',
      'anxious': 'قلق',
      'tired': 'متعب',
      'energetic': 'نشيط',
      'angry': 'غاضب',
    };

    Map<String, Object> captureSnapshot() => {
      'title': titleController.text,
      'titleEn': titleEnController.text,
      'category': categoryController.text,
      'categoryEn': categoryEnController.text,
      'tagsEn': tagsEnController.text,
      'description': descriptionController.text,
      'descriptionEn': descriptionEnController.text,
      'type': type,
      'moodTags': Set<String>.from(selectedMoodTags),
    };

    final initialSnapshot = captureSnapshot();
    final undoStack = <Map<String, Object>>[];
    String? appliedTemplateId;

    void restoreSnapshot(Map<String, Object> snap) {
      titleController.text = snap['title'] as String;
      titleEnController.text = snap['titleEn'] as String;
      categoryController.text = snap['category'] as String;
      categoryEnController.text = snap['categoryEn'] as String;
      tagsEnController.text = snap['tagsEn'] as String;
      descriptionController.text = snap['description'] as String;
      descriptionEnController.text = snap['descriptionEn'] as String;
      type = snap['type'] as ContentType;
      selectedMoodTags
        ..clear()
        ..addAll(snap['moodTags'] as Set<String>);
    }

    bool hasChangesFromInitial() {
      return titleController.text != initialSnapshot['title'] ||
          titleEnController.text != initialSnapshot['titleEn'] ||
          categoryController.text != initialSnapshot['category'] ||
          categoryEnController.text != initialSnapshot['categoryEn'] ||
          tagsEnController.text != initialSnapshot['tagsEn'] ||
          descriptionController.text != initialSnapshot['description'] ||
          descriptionEnController.text != initialSnapshot['descriptionEn'] ||
          type != initialSnapshot['type'];
    }

    showDialog<void>(
      context: context,
      builder: (context) => Theme(
        data: theme,
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final duplicates = findDuplicateContentTitles(
              existingItems,
              titleAr: titleController.text,
              titleEn: titleEnController.text,
              excludeId: content?.id,
            );
            final readiness = evaluateCmsReadiness(
              titleAr: titleController.text,
              categoryAr: categoryController.text,
              categoryEn: categoryEnController.text,
              bodyAr: descriptionController.text,
              moodTags: selectedMoodTags,
              hasDuplicateTitle: duplicates.isNotEmpty,
            );
            final canUndo = undoStack.isNotEmpty || hasChangesFromInitial();

            return AlertDialog(
              backgroundColor: dialogBg,
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing
                          ? (isAr ? 'تعديل المحتوى' : 'Edit Content')
                          : (isAr ? 'إضافة محتوى جديد' : 'Add Content'),
                      style: TextStyle(
                        color: primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => showCmsMobilePreviewDialog(
                      context,
                      kind: CmsPreviewKind.content,
                      title: titleController.text.trim(),
                      body: descriptionController.text.trim(),
                      category: categoryController.text.trim(),
                      imageUrl: mediaUrlController.text.trim().isEmpty
                          ? null
                          : mediaUrlController.text.trim(),
                      mediaLink: linkUrlController.text.trim().isEmpty
                          ? null
                          : linkUrlController.text.trim(),
                      isDraft: !isPublished,
                    ),
                    icon: const Icon(Icons.phone_iphone_rounded, size: 16),
                    label: Text(isAr ? 'معاينة الهاتف' : 'Preview'),
                  ),
                  TextButton.icon(
                    onPressed: canUndo
                        ? () {
                            setDialogState(() {
                              if (undoStack.isNotEmpty) {
                                restoreSnapshot(undoStack.removeLast());
                              } else {
                                restoreSnapshot(initialSnapshot);
                              }
                              appliedTemplateId = null;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: Text(isAr ? 'تراجع' : 'Undo'),
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── 1-Click Bilingual Templates Bar ────────────────────
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: borderColor.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.auto_awesome_mosaic_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'قوالب جاهزة (تعبئة سريعة بنقرة واحدة)'
                                        : 'Quick Templates (1-click prefill)',
                                    style: TextStyle(
                                      color: primaryText,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () async {
                                    final tpl = await showAdminTemplatesDialog(
                                      context,
                                      category: AdminTemplateCategory.content,
                                      isAr: isAr,
                                      initialTitle: titleController.text,
                                      initialBody: descriptionController.text,
                                    );
                                    if (tpl == null) return;
                                    setDialogState(() {
                                      undoStack.add(captureSnapshot());
                                      if (undoStack.length > 10) {
                                        undoStack.removeAt(0);
                                      }
                                      if (tpl.title.isNotEmpty) {
                                        titleController.text = tpl.title;
                                      }
                                      if (tpl.body.isNotEmpty) {
                                        descriptionController.text = tpl.body;
                                      }
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.bookmarks_outlined,
                                    size: 15,
                                  ),
                                  label: Text(
                                    isAr ? 'مكتبة القوالب المحفوظة' : 'Saved Library',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: kCmsContentTemplates.map((tpl) {
                                final isApplied = appliedTemplateId == tpl.id;
                                return ActionChip(
                                  avatar: Icon(
                                    _getContentIcon(tpl.type),
                                    size: 15,
                                    color: isApplied
                                        ? Colors.white
                                        : AppColors.primary,
                                  ),
                                  label: Text(
                                    isAr ? tpl.labelAr : tpl.labelEn,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isApplied
                                          ? Colors.white
                                          : primaryText,
                                    ),
                                  ),
                                  backgroundColor: isApplied
                                      ? AppColors.primary
                                      : (isDark
                                            ? Colors.white10
                                            : Colors.white),
                                  side: BorderSide(
                                    color: isApplied
                                        ? AppColors.primary
                                        : borderColor,
                                  ),
                                  onPressed: () {
                                    setDialogState(() {
                                      undoStack.add(captureSnapshot());
                                      if (undoStack.length > 10) {
                                        undoStack.removeAt(0);
                                      }
                                      titleController.text = tpl.titleAr;
                                      titleEnController.text = tpl.titleEn;
                                      categoryController.text = tpl.categoryAr;
                                      categoryEnController.text =
                                          tpl.categoryEn;
                                      tagsEnController.text = tpl.tagsEn.join(
                                        ', ',
                                      );
                                      type = tpl.type;
                                      descriptionController.text = tpl.bodyAr;
                                      descriptionEnController.text = tpl.bodyEn;
                                      selectedMoodTags
                                        ..clear()
                                        ..addAll(tpl.moodTags);
                                      appliedTemplateId = tpl.id;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: titleController,
                        style: TextStyle(color: primaryText),
                        textDirection: TextDirection.rtl,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'العنوان (بالعربية) *'
                              : 'Title (Arabic) *',
                          labelStyle: TextStyle(color: secondaryText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: titleEnController,
                        style: TextStyle(color: primaryText),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'العنوان (بالإنجليزية)'
                              : 'Title (English)',
                          labelStyle: TextStyle(color: secondaryText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                      // ── Live Duplicate-Title Warning Banner ────────────────
                      if (duplicates.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.warning,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isAr
                                      ? 'تنبيه: يوجد محتوى آخر بنفس العنوان (${duplicates.map((d) => d.title.isNotEmpty ? d.title : d.titleEn).take(2).join('، ')}). يُفضّل تعديل العنوان لتجنّب التكرار.'
                                      : 'Duplicate title detected (${duplicates.map((d) => d.titleEn.isNotEmpty ? d.titleEn : d.title).take(2).join(', ')}). Consider using a distinct title.',
                                  style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFF92400E),
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextField(
                        controller: categoryController,
                        style: TextStyle(color: primaryText),
                        textDirection: TextDirection.rtl,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'التصنيف / الوسم (بالعربية) *'
                              : 'Category / Tag (Arabic) *',
                          labelStyle: TextStyle(color: secondaryText),
                          hintText: 'مثال: القلق، النوم، العلاقات والتواصل',
                          hintStyle: TextStyle(color: hintText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: categoryEnController,
                        style: TextStyle(color: primaryText),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'الوسم / التصنيف (بالإنجليزية)'
                              : 'Tag / Category (English)',
                          labelStyle: TextStyle(color: secondaryText),
                          hintText: 'e.g., Anxiety, Sleep, CBT, Mindfulness',
                          hintStyle: TextStyle(color: hintText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: tagsEnController,
                        style: TextStyle(color: primaryText),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'وسوم إنجليزية إضافية (مفصولة بفاصلة)'
                              : 'Extra English Tags (comma-separated)',
                          labelStyle: TextStyle(color: secondaryText),
                          hintText: 'e.g., breathing, calm, stress relief',
                          hintStyle: TextStyle(color: hintText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<ContentType>(
                        initialValue: type,
                        dropdownColor: dialogBg,
                        style: TextStyle(color: primaryText),
                        decoration: InputDecoration(
                          labelText: isAr ? 'نوع المحتوى' : 'Type',
                          labelStyle: TextStyle(color: secondaryText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                        items: ContentType.values.map((t) {
                          return DropdownMenuItem(
                            value: t,
                            child: Row(
                              children: [
                                Icon(
                                  _getContentIcon(t),
                                  color: AppColors.primary,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(t.name.toUpperCase()),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (v) => setDialogState(() => type = v!),
                      ),
                      const SizedBox(height: 16),
                      ExcludeFocus(
                        child: _RichTextToolbar(
                          controller: descriptionController,
                          focusNode: descriptionFocusNode,
                          iconColor: AppColors.primary,
                        ),
                      ),
                      TextField(
                        controller: descriptionController,
                        focusNode: descriptionFocusNode,
                        style: TextStyle(color: primaryText),
                        maxLines: 10,
                        textDirection: TextDirection.rtl,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'نص المحتوى (بالعربية)'
                              : 'Content Text (Arabic)',
                          labelStyle: TextStyle(color: secondaryText),
                          hintText: 'أدخل المحتوى هنا...',
                          hintStyle: TextStyle(color: hintText),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                          focusedBorder: const OutlineInputBorder(
                            borderSide: BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: descriptionEnController,
                        style: TextStyle(color: primaryText),
                        maxLines: 8,
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'نص المحتوى (بالإنجليزية)'
                              : 'Content Text (English)',
                          labelStyle: TextStyle(color: secondaryText),
                          hintText: 'Enter the content in English...',
                          hintStyle: TextStyle(color: hintText),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                          focusedBorder: const OutlineInputBorder(
                            borderSide: BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _ImageUploadField(
                        controller: mediaUrlController,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                        hintText: hintText,
                        borderColor: borderColor,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: linkUrlController,
                        style: TextStyle(color: primaryText),
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'رابط خارجي (اختياري)'
                              : 'External Link URL (optional)',
                          labelStyle: TextStyle(color: secondaryText),
                          hintText: 'https://...',
                          hintStyle: TextStyle(color: hintText),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PrePublishValidationBar(
                        linkController: linkUrlController,
                        imageUrlController: mediaUrlController,
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: isAr
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Text(
                          isAr
                              ? 'وسوم المزاج (للتوصيات المخصصة)'
                              : 'Mood tags (for personalized recommendations)',
                          style: TextStyle(color: secondaryText, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: allMoodTags.map((tag) {
                          final selected = selectedMoodTags.contains(tag);
                          return FilterChip(
                            label: Text(isAr ? (moodTagAr[tag] ?? tag) : tag),
                            selected: selected,
                            onSelected: (v) => setDialogState(() {
                              if (v) {
                                selectedMoodTags.add(tag);
                              } else {
                                selectedMoodTags.remove(tag);
                              }
                            }),
                            backgroundColor: isDark
                                ? Colors.white12
                                : AppColors.borderLight,
                            selectedColor: AppColors.primary.withValues(
                              alpha: 0.2,
                            ),
                            labelStyle: TextStyle(
                              color: selected ? AppColors.primary : primaryText,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                            checkmarkColor: AppColors.primary,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      // ── Pre-Publish Readiness Checklist ────────────────────
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: readiness.allPassed
                                ? AppColors.success.withValues(alpha: 0.45)
                                : borderColor.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  readiness.allPassed
                                      ? Icons.verified_rounded
                                      : Icons.checklist_rounded,
                                  size: 17,
                                  color: readiness.allPassed
                                      ? AppColors.success
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'قائمة جاهزية النشر'
                                        : 'Pre-Publish Readiness Checklist',
                                    style: TextStyle(
                                      color: primaryText,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (readiness.allPassed
                                                ? AppColors.success
                                                : AppColors.warning)
                                            .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${readiness.passedCount}/${readiness.totalCount}',
                                    style: TextStyle(
                                      color: readiness.allPassed
                                          ? AppColors.success
                                          : AppColors.warning,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...readiness.items.map(
                              (item) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2.5,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      item.passed
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked,
                                      size: 15,
                                      color: item.passed
                                          ? AppColors.success
                                          : secondaryText,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        isAr ? item.labelAr : item.labelEn,
                                        style: TextStyle(
                                          color: item.passed
                                              ? primaryText
                                              : secondaryText,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          isAr ? 'منشور في التطبيق' : 'Published',
                          style: TextStyle(
                            color: primaryText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          isPublished
                              ? (isAr
                                    ? 'مرئي لجميع المستخدمين في التطبيق'
                                    : 'Visible to users in the app')
                              : (isAr
                                    ? 'محفوظ كمسودة — غير مرئي للمستخدمين'
                                    : 'Saved as draft — NOT visible in the app'),
                          style: TextStyle(
                            color: isPublished
                                ? AppColors.success
                                : AppColors.warning,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        value: isPublished,
                        activeThumbColor: AppColors.primary,
                        onChanged: (v) => setDialogState(() {
                          isPublished = v;
                          if (!v) notifyUsers = false;
                        }),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        value: isPublished && notifyUsers,
                        activeColor: AppColors.primary,
                        onChanged: isPublished
                            ? (v) =>
                                  setDialogState(() => notifyUsers = v ?? false)
                            : null,
                        title: Text(
                          isAr ? 'إشعار جميع المستخدمين' : 'Notify all users',
                          style: TextStyle(color: primaryText, fontSize: 14),
                        ),
                        subtitle: Text(
                          isPublished
                              ? (isAr
                                    ? 'يرسل إشعاراً وتنبيهاً داخل الجرس عند النشر.'
                                    : 'Push + bell entry to every user when published.')
                              : (isAr
                                    ? 'معطّل للمسودات — لا يُرسل إشعار قبل النشر.'
                                    : 'Disabled for drafts — no push sent until published.'),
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
                OutlinedButton.icon(
                  icon: const Icon(Icons.edit_note_rounded, size: 17),
                  label: Text(isAr ? 'حفظ كمسودة' : 'Save Draft'),
                  onPressed: () async {
                    if (titleController.text.trim().isEmpty ||
                        categoryController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'العنوان والتصنيف بالعربية مطلوبان'
                                : 'Title and Category are required',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }
                    final parsedTagsEn = tagsEnController.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(growable: false);
                    final draftContent = AppContent(
                      id: content?.id ?? '',
                      title: titleController.text.trim(),
                      titleEn: titleEnController.text.trim(),
                      category: categoryController.text.trim(),
                      categoryEn: categoryEnController.text.trim(),
                      tagsEn: parsedTagsEn,
                      type: type,
                      contentText: descriptionController.text.trim().isNotEmpty
                          ? descriptionController.text.trim()
                          : null,
                      contentTextEn:
                          descriptionEnController.text.trim().isNotEmpty
                          ? descriptionEnController.text.trim()
                          : null,
                      mediaUrl: mediaUrlController.text.trim().isNotEmpty
                          ? mediaUrlController.text.trim()
                          : null,
                      linkUrl: linkUrlController.text.trim().isNotEmpty
                          ? linkUrlController.text.trim()
                          : null,
                      isPublished: false,
                      moodTags: selectedMoodTags.toList(),
                      createdAt: content?.createdAt ?? DateTime.now(),
                    );
                    if (isEditing) {
                      await ref
                          .read(adminContentProvider.notifier)
                          .updateContent(draftContent, notifyUsers: false);
                    } else {
                      await ref
                          .read(adminContentProvider.notifier)
                          .addContent(draftContent, notifyUsers: false);
                    }
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (titleController.text.trim().isEmpty ||
                        categoryController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'العنوان والتصنيف بالعربية مطلوبان'
                                : 'Title and Category are required',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }

                    // Mandatory pre-publish URL & media validation when publishing
                    if (isPublished) {
                      final mediaUrl = mediaUrlController.text.trim();
                      if (mediaUrl.isNotEmpty) {
                        final imgRes =
                            await PrePublishMediaValidator.checkImageUrl(
                              mediaUrl,
                            );
                        if (!imgRes.isValid) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(imgRes.messageAr),
                              backgroundColor: AppColors.error,
                            ),
                          );
                          return;
                        }
                      }
                      final linkUrl = linkUrlController.text.trim();
                      if (linkUrl.isNotEmpty) {
                        final linkRes =
                            await PrePublishMediaValidator.checkLinkReachable(
                              linkUrl,
                            );
                        if (!linkRes.isValid) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(linkRes.messageAr),
                              backgroundColor: AppColors.error,
                            ),
                          );
                          return;
                        }
                      }
                    }

                    final parsedTagsEn = tagsEnController.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(growable: false);

                    final newContent = AppContent(
                      id: content?.id ?? '',
                      title: titleController.text.trim(),
                      titleEn: titleEnController.text.trim(),
                      category: categoryController.text.trim(),
                      categoryEn: categoryEnController.text.trim(),
                      tagsEn: parsedTagsEn,
                      type: type,
                      contentText: descriptionController.text.trim().isNotEmpty
                          ? descriptionController.text.trim()
                          : null,
                      contentTextEn:
                          descriptionEnController.text.trim().isNotEmpty
                          ? descriptionEnController.text.trim()
                          : null,
                      mediaUrl: mediaUrlController.text.trim().isNotEmpty
                          ? mediaUrlController.text.trim()
                          : null,
                      linkUrl: linkUrlController.text.trim().isNotEmpty
                          ? linkUrlController.text.trim()
                          : null,
                      isPublished: isPublished,
                      moodTags: selectedMoodTags.toList(),
                      createdAt: content?.createdAt ?? DateTime.now(),
                    );

                    final shouldNotify = isPublished && notifyUsers;
                    if (isEditing) {
                      await ref
                          .read(adminContentProvider.notifier)
                          .updateContent(newContent, notifyUsers: shouldNotify);
                    } else {
                      await ref
                          .read(adminContentProvider.notifier)
                          .addContent(newContent, notifyUsers: shouldNotify);
                    }
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                  child: Text(
                    !isPublished
                        ? (isAr ? 'حفظ كمسودة' : 'Save Draft')
                        : (isEditing
                              ? (isAr ? 'حفظ التعديلات' : 'Save')
                              : (isAr ? 'نشر المحتوى' : 'Publish')),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ).whenComplete(() {
      titleController.dispose();
      titleEnController.dispose();
      categoryController.dispose();
      categoryEnController.dispose();
      tagsEnController.dispose();
      descriptionFocusNode.dispose();
      descriptionController.dispose();
      descriptionEnController.dispose();
      mediaUrlController.dispose();
      linkUrlController.dispose();
    });
  }

  Future<void> _publishAllDrafts(List<AppContent> all) async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final draftIds = all
        .where((c) => !c.isPublished)
        .map((c) => c.id)
        .toList();
    if (draftIds.isEmpty) return;
    await ref
        .read(adminContentProvider.notifier)
        .bulkSetContentPublished(draftIds, true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم نشر ${draftIds.length} مسودة بنجاح'
              : '${draftIds.length} item(s) published',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _deleteContent(String id) async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final outerTheme = Theme.of(context);
    final isDark = outerTheme.brightness == Brightness.dark;
    final dialogBg = isDark ? AppColors.adminSurface : Colors.white;
    final primaryText = isDark ? Colors.white : AppColors.textPrimary;
    final secondaryText = isDark ? Colors.white70 : AppColors.textSecondary;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return Theme(
          data: outerTheme,
          child: AlertDialog(
            backgroundColor: dialogBg,
            title: Text(
              isAr ? 'تأكيد الحذف' : 'Confirm Delete',
              style: TextStyle(color: primaryText),
            ),
            content: Text(
              isAr
                  ? 'هل أنت متأكد من حذف هذا المحتوى نهائياً؟ لا يمكن التراجع عن هذا الإجراء.'
                  : 'Are you sure you want to delete this content item? This action cannot be undone.',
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
          ),
        );
      },
    );
    if (confirm == true) {
      await ref.read(adminContentProvider.notifier).deleteContent(id);
    }
  }
}

// ---------------------------------------------------------------------------
// Rich-text formatting toolbar
// ---------------------------------------------------------------------------
class _RichTextToolbar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final Color iconColor;

  const _RichTextToolbar({
    required this.controller,
    this.focusNode,
    required this.iconColor,
  });

  void _restoreFocus() {
    focusNode?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _HeadingButton(
            label: 'H1',
            controller: controller,
            focusNode: focusNode,
            level: 1,
            color: iconColor,
          ),
          _HeadingButton(
            label: 'H2',
            controller: controller,
            focusNode: focusNode,
            level: 2,
            color: iconColor,
          ),
          _HeadingButton(
            label: 'H3',
            controller: controller,
            focusNode: focusNode,
            level: 3,
            color: iconColor,
          ),
          IconButton(
            tooltip: 'Bold (**text**)',
            icon: Icon(Icons.format_bold, color: iconColor, size: 20),
            onPressed: () {
              wrapSelection(controller, '**', '**');
              _restoreFocus();
            },
          ),
          IconButton(
            tooltip: 'Italic (*text*)',
            icon: Icon(Icons.format_italic, color: iconColor, size: 20),
            onPressed: () {
              wrapSelection(controller, '*', '*');
              _restoreFocus();
            },
          ),
          IconButton(
            tooltip: 'Quote (> text)',
            icon: Icon(Icons.format_quote, color: iconColor, size: 20),
            onPressed: () {
              prefixLine(controller, '> ');
              _restoreFocus();
            },
          ),
          IconButton(
            tooltip: 'Numbered list',
            icon: Icon(Icons.format_list_numbered, color: iconColor, size: 20),
            onPressed: () {
              prefixLine(controller, '1. ');
              _restoreFocus();
            },
          ),
        ],
      ),
    );
  }
}

/// A compact text button that applies a heading level to the current line.
class _HeadingButton extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final int level;
  final Color color;

  const _HeadingButton({
    required this.label,
    required this.controller,
    this.focusNode,
    required this.level,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Heading $level (${'#' * level} text)',
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () {
          setHeadingLevel(controller, level);
          focusNode?.requestFocus();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageUploadField extends StatefulWidget {
  final TextEditingController controller;
  final Color primaryText;
  final Color secondaryText;
  final Color hintText;
  final Color borderColor;

  const _ImageUploadField({
    required this.controller,
    required this.primaryText,
    required this.secondaryText,
    required this.hintText,
    required this.borderColor,
  });

  @override
  State<_ImageUploadField> createState() => _ImageUploadFieldState();
}

class _ImageUploadFieldState extends State<_ImageUploadField> {
  bool _uploading = false;
  double _progress = 0;
  String? _error;
  bool _autoCrop = true;
  CmsImageAspectPreset _aspectPreset = CmsImageAspectPreset.articleBanner;

  Future<void> _pickAndUpload() async {
    setState(() {
      _error = null;
      _uploading = true;
      _progress = 0;
    });
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) {
        if (mounted) setState(() => _uploading = false);
        return;
      }
      final rawBytes = await picked.readAsBytes();
      final bytes = _autoCrop
          ? await PrePublishMediaValidator.autoCropImageBytes(
              rawBytes,
              preset: _aspectPreset,
            )
          : rawBytes;
      final ts = DateTime.now().millisecondsSinceEpoch;
      final ext = _autoCrop
          ? 'png'
          : (picked.name.contains('.')
                ? picked.name.split('.').last.toLowerCase()
                : 'jpg');
      final ref = FirebaseStorage.instance.ref('content_images/$ts.$ext');
      final task = ref.putData(
        bytes,
        SettableMetadata(contentType: _autoCrop ? 'image/png' : 'image/$ext'),
      );
      task.snapshotEvents.listen((s) {
        if (!mounted) return;
        if (s.totalBytes > 0) {
          setState(() => _progress = s.bytesTransferred / s.totalBytes);
        }
      });
      final snapshot = await task;
      final url = await snapshot.ref.getDownloadURL();
      if (!mounted) return;
      setState(() {
        widget.controller.text = url;
        _uploading = false;
        _progress = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'فشل رفع الصورة: $e';
        _uploading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.controller.text.trim();
    final hasImage =
        url.isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: widget.controller,
                style: TextStyle(color: widget.primaryText),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'رابط الصورة / الوسائط',
                  labelStyle: TextStyle(color: widget.secondaryText),
                  hintText: 'ارفع صورة أو الصق رابطاً مباشراً',
                  hintStyle: TextStyle(color: widget.hintText),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: widget.borderColor),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _uploading ? null : _pickAndUpload,
              icon: _uploading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_rounded, size: 18),
              label: Text(_uploading ? 'جارٍ الرفع...' : 'رفع صورة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: _autoCrop,
                  activeColor: AppColors.primary,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: _uploading
                      ? null
                      : (v) => setState(() => _autoCrop = v ?? true),
                ),
                Text(
                  'قص وتنسيق تلقائي للمقاس المطلوب',
                  style: TextStyle(color: widget.secondaryText, fontSize: 12),
                ),
              ],
            ),
            if (_autoCrop)
              DropdownButton<CmsImageAspectPreset>(
                value: _aspectPreset,
                isDense: true,
                style: TextStyle(color: widget.primaryText, fontSize: 12),
                items: CmsImageAspectPreset.values
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(p.labelAr),
                      ),
                    )
                    .toList(),
                onChanged: _uploading
                    ? null
                    : (v) {
                        if (v != null) setState(() => _aspectPreset = v);
                      },
              ),
          ],
        ),
        if (_uploading)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              backgroundColor: widget.borderColor,
              color: AppColors.primary,
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
        if (hasImage) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              url,
              height: 120,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 60,
                alignment: Alignment.center,
                color: widget.borderColor,
                child: Text(
                  'تعذّر عرض معاينة الصورة',
                  style: TextStyle(color: widget.secondaryText, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
