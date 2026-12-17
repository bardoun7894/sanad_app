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
import '../../widgets/cms_mobile_preview.dart';
import '../../widgets/pre_publish_media_validator.dart';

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
  bool _isPublished = true;
  bool _notifyUsers = true;
  bool _autoCropEnabled = true;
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
    _isPublished = existing?.isPublished ?? true;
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
      maxWidth: 1800,
      imageQuality: 88,
    );
    if (picked == null) return;

    setState(() => _isUploading = true);
    try {
      final rawBytes = await picked.readAsBytes();
      final uploadBytes = _autoCropEnabled
          ? await PrePublishMediaValidator.autoCropImageBytes(
              rawBytes,
              preset: CmsImageAspectPreset.officialPost,
            )
          : rawBytes;
      final ext = _autoCropEnabled
          ? 'png'
          : picked.name.split('.').last.toLowerCase();
      final safeExt = (ext == 'png' || ext == 'webp') ? ext : 'jpg';
      final fileName =
          'official_${DateTime.now().millisecondsSinceEpoch}.$safeExt';
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('community_official_images')
          .child(fileName);
      await storageRef.putData(
        uploadBytes,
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
          SnackBar(content: Text('فشل رفع الصورة: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _submit({required bool publish}) async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'يرجى كتابة محتوى المنشور أولاً' : 'Post content is required',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final imageUrl = _imageUrlController.text.trim();
    if (publish && imageUrl.isNotEmpty) {
      final check = await PrePublishMediaValidator.checkImageUrl(imageUrl);
      if (!check.isValid) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(check.messageAr),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(communityRepositoryProvider);
      if (_isEditing) {
        await repo.updateOfficialPost(
          postId: widget.existingPost!.id,
          content: content,
          category: _category,
          imageUrl: imageUrl.isEmpty ? null : imageUrl,
          isPublished: publish,
        );
      } else {
        final adminUid = ref.read(authProvider).user?.uid ?? 'sanad_official';
        await repo.addOfficialPost(
          content: content,
          category: _category,
          adminUid: adminUid,
          imageUrl: imageUrl.isEmpty ? null : imageUrl,
          notifyUsers: publish && _notifyUsers,
          isPublished: publish,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'فشل الحفظ: $e' : 'Failed to save: $e',
            ),
            backgroundColor: AppColors.error,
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
      title: Row(
        children: [
          Expanded(
            child: Text(
              _isEditing
                  ? (isAr ? 'تعديل المنشور الرسمي' : 'Edit Official Post')
                  : (isAr ? 'إنشاء منشور رسمي' : 'Create Official Post'),
            ),
          ),
          TextButton.icon(
            onPressed: () => showCmsMobilePreviewDialog(
              context,
              kind: CmsPreviewKind.officialPost,
              title: isAr ? 'سند ثيرابي' : 'Sanad Therapy',
              body: _contentController.text.trim(),
              category: PostCategoryData.getLabel(_category, strings: strings),
              imageUrl: previewUrl.isEmpty ? null : previewUrl,
              author: 'سند ثيرابي',
              isDraft: !_isPublished,
            ),
            icon: const Icon(Icons.phone_iphone_rounded, size: 17),
            label: Text(isAr ? 'معاينة الهاتف' : 'Mobile Preview'),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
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
                onChanged: (_) => setState(() {}),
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
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: _autoCropEnabled,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => _autoCropEnabled = v ?? true),
                title: Text(
                  isAr
                      ? 'قص وتعديل أبعاد الصورة تلقائياً (${CmsImageAspectPreset.officialPost.labelAr})'
                      : 'Auto-crop uploaded image (4:3 — 1200×900)',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              if (previewUrl.isNotEmpty) ...[
                const SizedBox(height: 6),
                PrePublishValidationBar(
                  imageUrlController: _imageUrlController,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: previewUrl,
                        width: 84,
                        height: 63,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          width: 84,
                          height: 63,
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
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isPublished,
                activeThumbColor: AppColors.primary,
                onChanged: (v) => setState(() {
                  _isPublished = v;
                  if (!v) _notifyUsers = false;
                }),
                title: Text(
                  isAr ? 'نشر المنشور للمستخدمين' : 'Published in app',
                ),
                subtitle: Text(
                  _isPublished
                      ? (isAr
                            ? 'يظهر مباشرة في تبويب «من سند ثيرابي»'
                            : 'Visible in Official feed')
                      : (isAr
                            ? 'محفوظ كمسودة — غير مرئي للمستخدمين ولا يرسل إشعارات'
                            : 'Saved as draft — hidden from users'),
                  style: TextStyle(
                    fontSize: 12,
                    color: _isPublished
                        ? AppColors.statusSuccess
                        : AppColors.statusWarning,
                  ),
                ),
              ),
              if (!_isEditing) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isPublished && _notifyUsers,
                  onChanged: _isPublished
                      ? (v) => setState(() => _notifyUsers = v)
                      : null,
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
        OutlinedButton.icon(
          onPressed: _isSaving ? null : () => _submit(publish: false),
          icon: const Icon(Icons.edit_note_rounded, size: 17),
          label: Text(isAr ? 'حفظ كمسودة' : 'Save Draft'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : () => _submit(publish: _isPublished),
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
                  !_isPublished
                      ? (isAr ? 'حفظ كمسودة' : 'Save Draft')
                      : (_isEditing
                            ? (isAr ? 'حفظ التعديلات' : 'Save Changes')
                            : (isAr ? 'نشر الآن' : 'Publish')),
                ),
        ),
      ],
    );
  }
}
