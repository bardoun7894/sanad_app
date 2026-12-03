import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/l10n/language_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../reels/models/reel_item.dart';
import '../../../reels/providers/reels_provider.dart';
import '../../../reels/repositories/reels_repository.dart';

/// Admin CMS screen for managing Sanad Reels (YouTube Shorts primary, MP4
/// optional) with bilingual AR/EN metadata (Spec 010).
class ReelsManagementScreen extends ConsumerWidget {
  const ReelsManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final reelsAsync = ref.watch(adminReelsProvider);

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
                        isAr ? 'إدارة سند ريلز' : 'Sanad Reels Management',
                        style: AppTypography.headingMedium.copyWith(
                          color: isDark ? Colors.white : AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'أضف روابط YouTube Shorts أو مقاطع MP4 عمودية قصيرة (حتى 30MB)'
                            : 'Paste YouTube Shorts links or upload short vertical MP4 videos (<= 30MB).',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const _ReelEditorDialog(),
                  ),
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
                  icon: const Icon(Icons.video_call_rounded, size: 20),
                  label: Text(isAr ? 'إضافة ريل جديد' : 'Add Reel'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            reelsAsync.maybeWhen(
              data: (reels) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _ReelsKpiStrip(
                  reels: reels,
                  isDark: isDark,
                  isAr: isAr,
                ),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
            Expanded(
              child: reelsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (err, _) => Center(
                  child: Text(
                    err.toString(),
                    style: const TextStyle(color: AppColors.statusDanger),
                  ),
                ),
                data: (reels) {
                  if (reels.isEmpty) {
                    return Center(
                      child: Text(
                        isAr ? 'لا توجد مقاطع ريلز بعد' : 'No reels created yet',
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: reels.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => _AdminReelTile(
                      reel: reels[index],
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
}

class _ReelsKpiStrip extends StatelessWidget {
  final List<ReelItem> reels;
  final bool isDark;
  final bool isAr;

  const _ReelsKpiStrip({
    required this.reels,
    required this.isDark,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    final published = reels.where((r) => r.isPublished).length;
    final totalViews = reels.fold<int>(0, (sum, r) => sum + r.viewsCount);
    final totalLikes = reels.fold<int>(0, (sum, r) => sum + r.likesCount);

    Widget tile(String label, String value, IconData icon) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.adminSurface : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? Colors.white12 : AppColors.borderLight,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: AppTypography.labelLarge.copyWith(
                      color: isDark ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        tile(isAr ? 'إجمالي الريلز' : 'Total Reels', '${reels.length}',
            Icons.video_library_outlined),
        const SizedBox(width: 12),
        tile(isAr ? 'منشور' : 'Published', '$published',
            Icons.visibility_outlined),
        const SizedBox(width: 12),
        tile(isAr ? 'المشاهدات' : 'Total Views', '$totalViews',
            Icons.play_arrow_rounded),
        const SizedBox(width: 12),
        tile(isAr ? 'الإعجابات' : 'Total Likes', '$totalLikes',
            Icons.favorite_outline_rounded),
      ],
    );
  }
}

class _AdminReelTile extends ConsumerWidget {
  final ReelItem reel;
  final bool isDark;
  final bool isAr;

  const _AdminReelTile({
    required this.reel,
    required this.isDark,
    required this.isAr,
  });

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'حذف الريل' : 'Delete Reel'),
        content: Text(
          isAr
              ? 'هل أنت متأكد من حذف "${reel.title}"؟'
              : 'Are you sure you want to delete "${reel.title}"?',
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
    if (confirmed == true) {
      await ref.read(reelsRepositoryProvider).deleteReel(reel.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb = reel.effectiveThumbnailUrl;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.adminSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white12 : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 58,
              height: 92,
              child: thumb.isNotEmpty
                  ? CachedNetworkImage(imageUrl: thumb, fit: BoxFit.cover)
                  : Container(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.play_circle_outline_rounded,
                        color: AppColors.primary,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reel.title,
                  style: AppTypography.labelLarge.copyWith(
                    color: isDark ? Colors.white : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (reel.titleEn.isNotEmpty)
                  Text(
                    reel.titleEn,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _TagChip(
                      label: reel.isYouTubeShort ? 'YouTube Short' : 'MP4',
                    ),
                    _TagChip(label: reel.formattedDuration),
                    _TagChip(label: '#${reel.order}'),
                    _TagChip(label: '${reel.viewsCount} views'),
                    _TagChip(label: '${reel.likesCount} likes'),
                  ],
                ),
              ],
            ),
          ),
          Switch(
            value: reel.isPublished,
            activeTrackColor: AppColors.primary,
            onChanged: (v) =>
                ref.read(reelsRepositoryProvider).setPublished(reel.id, v),
          ),
          IconButton(
            tooltip: isAr ? 'تعديل' : 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => _ReelEditorDialog(existing: reel),
            ),
          ),
          IconButton(
            tooltip: isAr ? 'حذف' : 'Delete',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.statusDanger,
            ),
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  const _TagChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ReelEditorDialog extends ConsumerStatefulWidget {
  final ReelItem? existing;

  const _ReelEditorDialog({this.existing});

  @override
  ConsumerState<_ReelEditorDialog> createState() => _ReelEditorDialogState();
}

class _ReelEditorDialogState extends ConsumerState<_ReelEditorDialog> {
  static const int _maxVideoBytes = 30 * 1024 * 1024; // 30MB soft cap

  late final TextEditingController _titleAr;
  late final TextEditingController _titleEn;
  late final TextEditingController _captionAr;
  late final TextEditingController _captionEn;
  late final TextEditingController _categoryAr;
  late final TextEditingController _categoryEn;
  late final TextEditingController _videoUrl;
  late final TextEditingController _thumbUrl;
  late final TextEditingController _durationSec;
  late final TextEditingController _order;

  late ReelSourceType _sourceType;
  late bool _isPublished;
  double? _uploadProgress;
  bool _saving = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleAr = TextEditingController(text: e?.title ?? '');
    _titleEn = TextEditingController(text: e?.titleEn ?? '');
    _captionAr = TextEditingController(text: e?.caption ?? '');
    _captionEn = TextEditingController(text: e?.captionEn ?? '');
    _categoryAr = TextEditingController(text: e?.category ?? 'العافية النفسية');
    _categoryEn = TextEditingController(
      text: e?.categoryEn ?? 'Mental Wellness',
    );
    _videoUrl = TextEditingController(text: e?.videoUrl ?? '');
    _thumbUrl = TextEditingController(text: e?.thumbnailUrl ?? '');
    _durationSec = TextEditingController(
      text: '${e?.durationSeconds ?? 30}',
    );
    _order = TextEditingController(text: '${e?.order ?? 0}');
    // Default to YouTube Shorts per Dec 2026 client direction.
    _sourceType = e?.sourceType ?? ReelSourceType.youtubeShort;
    _isPublished = e?.isPublished ?? true;
    _videoUrl.addListener(_onVideoUrlChanged);
  }

  void _onVideoUrlChanged() {
    final raw = _videoUrl.text.trim();
    if (_sourceType != ReelSourceType.youtubeShort &&
        ReelItem.extractYouTubeShortId(raw) != null) {
      setState(() {
        _sourceType = ReelSourceType.youtubeShort;
        _validationError = null;
      });
      return;
    }
    setState(() {
      if (_validationError != null) _validationError = null;
    });
  }

  @override
  void dispose() {
    _videoUrl.removeListener(_onVideoUrlChanged);
    _titleAr.dispose();
    _titleEn.dispose();
    _captionAr.dispose();
    _captionEn.dispose();
    _categoryAr.dispose();
    _categoryEn.dispose();
    _videoUrl.dispose();
    _thumbUrl.dispose();
    _durationSec.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _uploadMp4() async {
    final picker = ImagePicker();
    final picked = await picker.pickVideo(source: ImageSource.gallery);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > _maxVideoBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video exceeds 30MB limit.')),
        );
      }
      return;
    }

    setState(() => _uploadProgress = 0.01);
    try {
      final name = 'reel_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final task = FirebaseStorage.instance
          .ref()
          .child('reels/videos/$name')
          .putData(bytes, SettableMetadata(contentType: 'video/mp4'));
      task.snapshotEvents.listen((snap) {
        if (mounted && snap.totalBytes > 0) {
          setState(
            () => _uploadProgress = snap.bytesTransferred / snap.totalBytes,
          );
        }
      });
      await task;
      final url = await task.snapshot.ref.getDownloadURL();
      if (mounted) {
        _videoUrl.text = url;
        _sourceType = ReelSourceType.storageMp4;
        setState(() => _uploadProgress = null);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploadProgress = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      }
    }
  }

  Future<void> _uploadThumbnail() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 84,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final name = 'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final refStorage = FirebaseStorage.instance.ref().child(
      'reels/thumbnails/$name',
    );
    await refStorage.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
    final url = await refStorage.getDownloadURL();
    if (mounted) setState(() => _thumbUrl.text = url);
  }

  Future<void> _save() async {
    final isAr = ref.read(languageProvider).language == AppLanguage.arabic;
    if (_titleAr.text.trim().isEmpty || _videoUrl.text.trim().isEmpty) {
      setState(() {
        _validationError = isAr
            ? 'يرجى إدخال العنوان بالعربية ورابط الفيديو.'
            : 'Please provide an Arabic title and video URL.';
      });
      return;
    }
    final ytId = _sourceType == ReelSourceType.youtubeShort
        ? ReelItem.extractYouTubeShortId(_videoUrl.text)
        : null;
    if (_sourceType == ReelSourceType.youtubeShort && ytId == null) {
      setState(() {
        _validationError = isAr
            ? 'يرجى لصق رابط YouTube Shorts صالح.'
            : 'Please paste a valid YouTube Shorts or YouTube URL.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
    });
    try {
      final effectiveThumb = _thumbUrl.text.trim().isNotEmpty
          ? _thumbUrl.text.trim()
          : (ytId != null ? ReelItem.defaultYouTubeThumbnail(ytId) : '');

      final item = ReelItem(
        id: widget.existing?.id ?? '',
        title: _titleAr.text.trim(),
        titleEn: _titleEn.text.trim(),
        caption: _captionAr.text.trim(),
        captionEn: _captionEn.text.trim(),
        category: _categoryAr.text.trim(),
        categoryEn: _categoryEn.text.trim(),
        videoUrl: _videoUrl.text.trim(),
        sourceType: _sourceType,
        thumbnailUrl: effectiveThumb,
        durationSeconds: int.tryParse(_durationSec.text.trim()) ?? 30,
        order: int.tryParse(_order.text.trim()) ?? 0,
        isPublished: _isPublished,
        viewsCount: widget.existing?.viewsCount ?? 0,
        likesCount: widget.existing?.likesCount ?? 0,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
      );

      final repo = ref.read(reelsRepositoryProvider);
      if (widget.existing == null) {
        await repo.createReel(item);
      } else {
        await repo.updateReel(item);
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final extractedYtId = _sourceType == ReelSourceType.youtubeShort
        ? ReelItem.extractYouTubeShortId(_videoUrl.text)
        : null;

    return AlertDialog(
      title: Text(
        widget.existing == null
            ? (isAr ? 'إضافة ريل جديد' : 'Add New Reel')
            : (isAr ? 'تعديل الريل' : 'Edit Reel'),
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<ReelSourceType>(
                initialValue: _sourceType,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Source Type',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: ReelSourceType.youtubeShort,
                    child: Text('YouTube Shorts URL (Recommended)'),
                  ),
                  DropdownMenuItem(
                    value: ReelSourceType.storageMp4,
                    child: Text('Direct MP4 (Firebase Storage <= 30MB)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _sourceType = v;
                      _validationError = null;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _videoUrl,
                      decoration: InputDecoration(
                        labelText: _sourceType == ReelSourceType.youtubeShort
                            ? 'YouTube Shorts URL'
                            : 'MP4 Video URL',
                        hintText: _sourceType == ReelSourceType.youtubeShort
                            ? 'https://youtube.com/shorts/...'
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  if (_sourceType == ReelSourceType.storageMp4) ...[
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _uploadProgress != null ? null : _uploadMp4,
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: const Text('MP4'),
                    ),
                  ],
                ],
              ),
              if (_sourceType == ReelSourceType.youtubeShort &&
                  _videoUrl.text.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _YouTubePreviewBanner(
                  videoId: extractedYtId,
                  isAr: isAr,
                ),
              ],
              if (_uploadProgress != null) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _uploadProgress),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _thumbUrl,
                      decoration: const InputDecoration(
                        labelText: 'Poster Thumbnail URL (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _uploadThumbnail,
                    child: const Text('Upload Poster'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleAr,
                decoration: const InputDecoration(
                  labelText: 'Title (Arabic)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleEn,
                decoration: const InputDecoration(
                  labelText: 'Title (English)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _captionAr,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Caption (Arabic)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _captionEn,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Caption (English)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _categoryAr,
                      decoration: const InputDecoration(
                        labelText: 'Category (AR)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _categoryEn,
                      decoration: const InputDecoration(
                        labelText: 'Category (EN)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _durationSec,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duration (sec)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _order,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Order',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isPublished,
                onChanged: (v) => setState(() => _isPublished = v),
                title: Text(isAr ? 'منشور للمستخدمين' : 'Published'),
              ),
              if (_validationError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _validationError!,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.statusDanger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(isAr ? 'إلغاء' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: Text(isAr ? 'حفظ' : 'Save'),
        ),
      ],
    );
  }
}

class _YouTubePreviewBanner extends StatelessWidget {
  final String? videoId;
  final bool isAr;

  const _YouTubePreviewBanner({required this.videoId, required this.isAr});

  @override
  Widget build(BuildContext context) {
    if (videoId == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.statusDanger.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 16,
              color: AppColors.statusDanger,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isAr
                    ? 'لم يتم التعرف على رابط YouTube Shorts'
                    : 'Unrecognized YouTube Shorts URL',
                style: AppTypography.caption.copyWith(
                  color: AppColors.statusDanger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final thumbUrl = ReelItem.defaultYouTubeThumbnail(videoId!);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.statusSuccess.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.statusSuccess.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: CachedNetworkImage(
              imageUrl: thumbUrl,
              width: 44,
              height: 60,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => const SizedBox(
                width: 44,
                height: 60,
                child: Icon(Icons.play_circle_outline_rounded),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'رابط YouTube Shorts صالح' : 'Valid YouTube Short',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ID: $videoId',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
