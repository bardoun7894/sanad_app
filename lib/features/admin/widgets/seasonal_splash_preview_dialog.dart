import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Displays a mobile-aspect preview of how the seasonal pre-splash screen will
/// appear to users before the standard Sanad splash screen.
void showSeasonalSplashPreviewDialog(
  BuildContext context, {
  required String imageUrl,
  required String title,
  required int durationSeconds,
  required bool isAr,
}) {
  if (imageUrl.isEmpty) return;
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 310,
            height: 620,
            decoration: BoxDecoration(
              color: AppColors.primaryDark,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 24,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white54,
                      size: 48,
                    ),
                  ),
                ),
                if (title.isNotEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 36,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 14,
                  right: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isAr ? '$durationSeconds ث' : '${durationSeconds}s',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isAr ? 'إغلاق المعاينة' : 'Close Preview'),
          ),
        ],
      ),
    ),
  );
}

/// Compact date-picker chip with optional clear button used in seasonal splash settings.
class SeasonalSplashDateChip extends StatelessWidget {
  final String label;
  final String? value;
  final Color textColor;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  const SeasonalSplashDateChip({
    super.key,
    required this.label,
    required this.value,
    required this.textColor,
    required this.onPick,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: textColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: textColor.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.calendar_today_rounded, size: 15),
            label: Text(
              value != null ? '$label: $value' : '$label (—)',
              style: TextStyle(color: textColor, fontSize: 12.5),
            ),
          ),
          if (onClear != null)
            IconButton(
              icon: Icon(
                Icons.close_rounded,
                size: 16,
                color: textColor.withValues(alpha: 0.6),
              ),
              onPressed: onClear,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }
}

/// Image thumbnail, upload/preview/remove controls, and greeting text field.
class SeasonalSplashImageSection extends StatelessWidget {
  final String imageUrl;
  final bool hasImage;
  final bool uploading;
  final double uploadProgress;
  final bool saving;
  final bool isAr;
  final Color textColor;
  final TextEditingController titleController;
  final VoidCallback onPickAndUpload;
  final VoidCallback onPreview;
  final VoidCallback onRemove;

  const SeasonalSplashImageSection({
    super.key,
    required this.imageUrl,
    required this.hasImage,
    required this.uploading,
    required this.uploadProgress,
    required this.saving,
    required this.isAr,
    required this.textColor,
    required this.titleController,
    required this.onPickAndUpload,
    required this.onPreview,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 90,
          height: 150,
          decoration: BoxDecoration(
            color: textColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: textColor.withValues(alpha: 0.12)),
          ),
          clipBehavior: Clip.antiAlias,
          child: hasImage
              ? Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined),
                )
              : Center(
                  child: Icon(
                    Icons.celebration_rounded,
                    color: textColor.withValues(alpha: 0.3),
                    size: 30,
                  ),
                ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr
                    ? 'صورة المناسبة (يفضل مقاس عمودي 9:16 مثل 1080×1920)'
                    : 'Seasonal Image (Portrait 9:16 recommended, e.g. 1080×1920)',
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: uploading ? null : onPickAndUpload,
                    icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text(
                      hasImage
                          ? (isAr ? 'تغيير الصورة' : 'Change Image')
                          : (isAr ? 'رفع صورة' : 'Upload Image'),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  if (hasImage)
                    OutlinedButton.icon(
                      onPressed: onPreview,
                      icon: const Icon(Icons.visibility_rounded, size: 18),
                      label: Text(isAr ? 'معاينة' : 'Preview'),
                    ),
                  if (hasImage)
                    TextButton.icon(
                      onPressed: saving ? null : onRemove,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Colors.redAccent,
                      ),
                      label: Text(
                        isAr ? 'حذف الصورة' : 'Remove',
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                ],
              ),
              if (uploading) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: uploadProgress > 0 ? uploadProgress : null,
                  color: AppColors.primary,
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                style: TextStyle(color: textColor, fontSize: 13),
                decoration: InputDecoration(
                  labelText: isAr
                      ? 'نص ترحيبي اختياري (مثلاً: رمضان كريم)'
                      : 'Optional greeting caption (e.g. Ramadan Kareem)',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

