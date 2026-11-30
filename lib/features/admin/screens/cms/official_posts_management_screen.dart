import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../community/models/post.dart';
import '../../../community/repositories/community_repository.dart';

final officialPostsAdminStreamProvider = StreamProvider.autoDispose<List<Post>>(
  (ref) {
    return ref
        .watch(communityRepositoryProvider)
        .getOfficialPostsStream(limit: 50)
        .map((r) => r.posts);
  },
);

/// Admin CMS screen for publishing and managing official Sanad Therapy
/// community posts (the only post type permitted to attach images).
class OfficialPostsManagementScreen extends ConsumerWidget {
  const OfficialPostsManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final postsAsync = ref.watch(officialPostsAdminStreamProvider);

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
                            ? 'انشر إرشادات موثّقة بالصور في تبويب «من سند ثيرابي»'
                            : 'Publish verified guides with images to the official community tab.',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openCreateDialog(context, ref),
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
            const SizedBox(height: 20),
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
                  if (posts.isEmpty) {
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
                                ? 'لا توجد منشورات رسمية بعد'
                                : 'No official posts yet',
                            style: AppTypography.bodyMedium.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: posts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => _OfficialPostAdminTile(
                      post: posts[index],
                      isDark: isDark,
                      isAr: isAr,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCreateDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _CreateOfficialPostDialog(),
    );
  }
}

class _OfficialPostAdminTile extends ConsumerWidget {
  final Post post;
  final bool isDark;
  final bool isAr;

  const _OfficialPostAdminTile({
    required this.post,
    required this.isDark,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white12 : AppColors.borderLight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                Row(
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      post.author.name,
                      style: AppTypography.labelLarge.copyWith(
                        color: isDark ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PostCategoryData.getColor(
                          post.category,
                        ).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        PostCategoryData.getLabel(post.category),
                        style: AppTypography.caption.copyWith(
                          color: PostCategoryData.getIconColor(post.category),
                          fontWeight: FontWeight.w600,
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
                await ref.read(communityRepositoryProvider).deletePost(post.id);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _CreateOfficialPostDialog extends ConsumerStatefulWidget {
  const _CreateOfficialPostDialog();

  @override
  ConsumerState<_CreateOfficialPostDialog> createState() =>
      _CreateOfficialPostDialogState();
}

class _CreateOfficialPostDialogState
    extends ConsumerState<_CreateOfficialPostDialog> {
  final _contentController = TextEditingController();
  final _imageUrlController = TextEditingController();
  PostCategory _category = PostCategory.general;
  bool _notifyUsers = true;
  bool _isUploading = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _contentController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 84,
    );
    if (picked == null) return;

    setState(() => _isUploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      final safeExt = (ext == 'png' || ext == 'webp') ? ext : 'jpg';
      final fileName =
          'official_${DateTime.now().millisecondsSinceEpoch}.$safeExt';
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('community_official_images')
          .child(fileName);
      await storageRef.putData(
        bytes,
        SettableMetadata(contentType: 'image/$safeExt'),
      );
      final url = await storageRef.getDownloadURL();
      if (mounted) {
        _imageUrlController.text = url;
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image upload failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _publish() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      final adminUid = ref.read(authProvider).user?.uid ?? 'sanad_official';
      await ref.read(communityRepositoryProvider).addOfficialPost(
        content: content,
        category: _category,
        adminUid: adminUid,
        imageUrl: _imageUrlController.text.trim().isEmpty
            ? null
            : _imageUrlController.text.trim(),
        notifyUsers: _notifyUsers,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to publish: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    return AlertDialog(
      title: Text(isAr ? 'نشر منشور رسمي' : 'Publish Official Post'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<PostCategory>(
                initialValue: _category,
                decoration: InputDecoration(
                  labelText: isAr ? 'التصنيف' : 'Category',
                  border: const OutlineInputBorder(),
                ),
                items: PostCategory.values
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(PostCategoryData.getLabel(c)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _contentController,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: isAr ? 'محتوى المنشور' : 'Post Content',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _imageUrlController,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'رابط الصورة (اختياري)'
                            : 'Image URL (optional)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _isUploading ? null : _pickAndUploadImage,
                    icon: _isUploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_rounded, size: 18),
                    label: Text(isAr ? 'رفع' : 'Upload'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _notifyUsers,
                onChanged: (v) => setState(() => _notifyUsers = v),
                title: Text(
                  isAr
                      ? 'إرسال إشعار لجميع المستخدمين'
                      : 'Notify all users via push',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: Text(isAr ? 'إلغاء' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _publish,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(isAr ? 'نشر الآن' : 'Publish'),
        ),
      ],
    );
  }
}
