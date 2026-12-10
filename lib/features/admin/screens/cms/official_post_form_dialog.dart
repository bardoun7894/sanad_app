import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../community/models/post.dart';
import '../../../community/repositories/community_repository.dart';

/// Admin CMS dialog for creating or editing an official Sanad Therapy post.
class OfficialPostFormDialog extends ConsumerStatefulWidget {
  final Post? existingPost;

  const OfficialPostFormDialog({super.key, this.existingPost});

  @override
  ConsumerState<OfficialPostFormDialog> createState() =>
      _OfficialPostFormDialogState();
}

class _OfficialPostFormDialogState
    extends ConsumerState<OfficialPostFormDialog> {
  late final TextEditingController _contentController;
  late final TextEditingController _imageUrlController;
  late PostCategory _category;
  bool _notifyUsers = true;
  bool _isUploading = false;
  bool _isSaving = false;

  bool get _isEditing => widget.existingPost != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPost;
    _contentController = TextEditingController(text: existing?.content ?? '');
    _imageUrlController = TextEditingController(text: existing?.imageUrl ?? '');
    _category = existing?.category ?? PostCategory.general;
    _notifyUsers = existing == null;
  }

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

  Future<void> _submit() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      final imageUrl = _imageUrlController.text.trim();
      final repo = ref.read(communityRepositoryProvider);
      if (_isEditing) {
        await repo.updateOfficialPost(
          postId: widget.existingPost!.id,
          content: content,
          category: _category,
          imageUrl: imageUrl.isEmpty ? null : imageUrl,
        );
      } else {
        final adminUid = ref.read(authProvider).user?.uid ?? 'sanad_official';
        await repo.addOfficialPost(
          content: content,
          category: _category,
          adminUid: adminUid,
          imageUrl: imageUrl.isEmpty ? null : imageUrl,
          notifyUsers: _notifyUsers,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing ? 'Failed to update: $e' : 'Failed to publish: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final strings = ref.watch(stringsProvider);
    final previewUrl = _imageUrlController.text.trim();

    return AlertDialog(
      title: Text(
        _isEditing
            ? (isAr ? 'تعديل المنشور الرسمي' : 'Edit Official Post')
            : (isAr ? 'نشر منشور رسمي' : 'Publish Official Post'),
      ),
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
                        child: Text(
                          PostCategoryData.getLabel(c, strings: strings),
                        ),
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
                      onChanged: (_) => setState(() {}),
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
              if (previewUrl.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: previewUrl,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          width: 64,
                          height: 64,
                          color: Colors.black12,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton.icon(
                      onPressed: () {
                        _imageUrlController.clear();
                        setState(() {});
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: AppColors.statusDanger,
                      ),
                      label: Text(
                        isAr ? 'إزالة الصورة' : 'Remove image',
                        style: const TextStyle(color: AppColors.statusDanger),
                      ),
                    ),
                  ],
                ),
              ],
              if (!_isEditing) ...[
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
          onPressed: _isSaving ? null : _submit,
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
              : Text(
                  _isEditing
                      ? (isAr ? 'حفظ التعديلات' : 'Save Changes')
                      : (isAr ? 'نشر الآن' : 'Publish'),
                ),
        ),
      ],
    );
  }
}
