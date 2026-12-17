import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../community/models/post.dart';
import '../../../community/repositories/community_repository.dart';
import '../../widgets/cms_mobile_preview.dart';
import 'official_post_form_dialog.dart';

final officialPostsAdminStreamProvider = StreamProvider.autoDispose<List<Post>>(
  (ref) {
    return ref
        .watch(communityRepositoryProvider)
        .getOfficialPostsStream(limit: 100, includeDrafts: true)
        .map((r) => r.posts);
  },
);

enum _OfficialPostFilter { all, published, drafts }

/// Admin CMS screen for publishing and managing official Sanad Therapy
/// community posts (supports drafts, bulk actions, and mobile preview).
class OfficialPostsManagementScreen extends ConsumerStatefulWidget {
  const OfficialPostsManagementScreen({super.key});

  @override
  ConsumerState<OfficialPostsManagementScreen> createState() =>
      _OfficialPostsManagementScreenState();
}

class _OfficialPostsManagementScreenState
    extends ConsumerState<OfficialPostsManagementScreen> {
  final Set<String> _selectedIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  _OfficialPostFilter _filter = _OfficialPostFilter.all;
  bool _bulkWorking = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _bulkPublish(bool publish, bool isAr) async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    setState(() => _bulkWorking = true);
    try {
      await ref
          .read(communityRepositoryProvider)
          .bulkSetOfficialPostsPublished(ids, publish);
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            publish
                ? (isAr
                      ? 'تم نشر ${ids.length} منشور رسمي'
                      : 'Published ${ids.length} posts')
                : (isAr
                      ? 'تم تحويل ${ids.length} منشور إلى مسودة'
                      : 'Moved ${ids.length} posts to draft'),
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'تأكيد الحذف الجماعي' : 'Confirm Bulk Delete'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف ${ids.length} منشور رسمي نهائياً؟ لا يمكن التراجع عن هذا الإجراء.'
              : 'Permanently delete ${ids.length} selected official posts?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isAr ? 'حذف الكل' : 'Delete All'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _bulkWorking = true);
    try {
      await ref.read(communityRepositoryProvider).bulkDeleteOfficialPosts(ids);
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم حذف ${ids.length} منشور بنجاح'
                : 'Deleted ${ids.length} posts',
          ),
          backgroundColor: AppColors.statusSuccess,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final postsAsync = ref.watch(officialPostsAdminStreamProvider);
    final query = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'منشورات سند ثيرابي الرسمية'
                            : 'Official Sanad Posts',
                        style: AppTypography.headingMedium.copyWith(
                          color: isDark ? Colors.white : AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'انشر أو احفظ كمسودة مع المعاينة والتحكم الجماعي في تبويب «من سند ثيرابي»'
                            : 'Publish, draft, preview and bulk-manage verified official community posts.',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openCreateDialog(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(isAr ? 'منشور رسمي جديد' : 'New Official Post'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Filter + Search bar
            Wrap(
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
                          ? 'بحث في المنشورات...'
                          : 'Search posts...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                ChoiceChip(
                  label: Text(isAr ? 'الكل' : 'All'),
                  selected: _filter == _OfficialPostFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _OfficialPostFilter.all),
                ),
                ChoiceChip(
                  label: Text(isAr ? 'منشور' : 'Published'),
                  selected: _filter == _OfficialPostFilter.published,
                  onSelected: (_) =>
                      setState(() => _filter = _OfficialPostFilter.published),
                ),
                ChoiceChip(
                  label: Text(isAr ? 'مسودة' : 'Drafts'),
                  selected: _filter == _OfficialPostFilter.drafts,
                  onSelected: (_) =>
                      setState(() => _filter = _OfficialPostFilter.drafts),
                ),
              ],
            ),
            if (_selectedIds.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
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
                          ? 'تم تحديد ${_selectedIds.length} منشور'
                          : '${_selectedIds.length} selected',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed:
                          _bulkWorking ? null : () => _bulkPublish(true, isAr),
                      icon: const Icon(Icons.publish_rounded, size: 16),
                      label: Text(isAr ? 'نشر المحدد' : 'Publish'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          _bulkWorking ? null : () => _bulkPublish(false, isAr),
                      icon: const Icon(Icons.edit_note_rounded, size: 16),
                      label: Text(isAr ? 'تحويل لمسودة' : 'Move to Draft'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _bulkWorking ? null : () => _bulkDelete(isAr),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.statusDanger,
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
            ],
            const SizedBox(height: 16),
            Expanded(
              child: postsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (err, _) => Center(
                  child: Text(
                    err.toString(),
                    style: const TextStyle(color: AppColors.statusDanger),
                  ),
                ),
                data: (posts) {
                  final filtered = posts.where((p) {
                    if (_filter == _OfficialPostFilter.published &&
                        !p.isPublished) {
                      return false;
                    }
                    if (_filter == _OfficialPostFilter.drafts &&
                        p.isPublished) {
                      return false;
                    }
                    if (query.isNotEmpty &&
                        !p.content.toLowerCase().contains(query)) {
                      return false;
                    }
                    return true;
                  }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 48,
                            color: AppColors.textMuted.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isAr
                                ? 'لا توجد منشورات مطابقة'
                                : 'No matching official posts',
                            style: AppTypography.bodyMedium.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  final allVisibleSelected = filtered.every(
                    (p) => _selectedIds.contains(p.id),
                  );
                  return Column(
                    children: [
                      Align(
                        alignment: isAr
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              if (allVisibleSelected) {
                                for (final p in filtered) {
                                  _selectedIds.remove(p.id);
                                }
                              } else {
                                for (final p in filtered) {
                                  _selectedIds.add(p.id);
                                }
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
                      ),
                      Expanded(
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final post = filtered[index];
                            return _OfficialPostAdminTile(
                              post: post,
                              isDark: isDark,
                              isAr: isAr,
                              selected: _selectedIds.contains(post.id),
                              onToggleSelect: (checked) {
                                setState(() {
                                  if (checked) {
                                    _selectedIds.add(post.id);
                                  } else {
                                    _selectedIds.remove(post.id);
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreateDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const OfficialPostFormDialog(),
    );
  }
}

class _OfficialPostAdminTile extends ConsumerWidget {
  final Post post;
  final bool isDark;
  final bool isAr;
  final bool selected;
  final ValueChanged<bool> onToggleSelect;

  const _OfficialPostAdminTile({
    required this.post,
    required this.isDark,
    required this.isAr,
    required this.selected,
    required this.onToggleSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected
              ? AppColors.primary
              : (isDark ? Colors.white12 : AppColors.borderLight),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: selected,
            activeColor: AppColors.primary,
            onChanged: (v) => onToggleSelect(v ?? false),
          ),
          if (post.imageUrl != null && post.imageUrl!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: post.imageUrl!,
                width: 88,
                height: 88,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    Text(
                      post.author.name,
                      style: AppTypography.labelLarge.copyWith(
                        color: isDark ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PostCategoryData.getColor(
                          post.category,
                        ).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        PostCategoryData.getLabel(
                          post.category,
                          strings: strings,
                        ),
                        style: AppTypography.caption.copyWith(
                          color: PostCategoryData.getIconColor(post.category),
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
                        color: (post.isPublished
                                ? AppColors.statusSuccess
                                : AppColors.statusWarning)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        post.isPublished
                            ? (isAr ? 'منشور' : 'Published')
                            : (isAr ? 'مسودة' : 'Draft'),
                        style: AppTypography.caption.copyWith(
                          color: post.isPublished
                              ? AppColors.statusSuccess
                              : AppColors.statusWarning,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  post.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    color: isDark ? Colors.white70 : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.thumb_up_alt_outlined,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.totalReactions}',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Icon(
                      Icons.mode_comment_outlined,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.commentCount}',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: isAr ? 'معاينة على الهاتف' : 'Mobile Preview',
                icon: const Icon(
                  Icons.phone_iphone_rounded,
                  color: AppColors.textMuted,
                ),
                onPressed: () => showCmsMobilePreviewDialog(
                  context,
                  kind: CmsPreviewKind.officialPost,
                  title: post.author.name,
                  body: post.content,
                  category: PostCategoryData.getLabel(
                    post.category,
                    strings: strings,
                  ),
                  imageUrl: post.imageUrl,
                  author: post.author.name,
                  isDraft: !post.isPublished,
                ),
              ),
              IconButton(
                tooltip: isAr ? 'تعديل المنشور' : 'Edit Post',
                icon: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.primary,
                ),
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => OfficialPostFormDialog(existingPost: post),
                  );
                },
              ),
              IconButton(
                tooltip: isAr ? 'حذف' : 'Delete',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.statusDanger,
                ),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(isAr ? 'حذف المنشور الرسمي' : 'Delete Post'),
                      content: Text(
                        isAr
                            ? 'هل تريد حذف هذا المنشور نهائياً؟'
                            : 'Delete this official post permanently?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(isAr ? 'إلغاء' : 'Cancel'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.statusDanger,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(isAr ? 'حذف' : 'Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await ref
                        .read(communityRepositoryProvider)
                        .deletePost(post.id);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
