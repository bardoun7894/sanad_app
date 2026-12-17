import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

enum CmsPreviewKind { content, officialPost, dailyQuote }

/// Opens a realistic 375px mobile preview modal so admins can inspect how an
/// article, exercise, official post, or daily quote renders on a user's phone
/// in Arabic/English and Light/Dark mode before publishing.
Future<void> showCmsMobilePreviewDialog(
  BuildContext context, {
  required CmsPreviewKind kind,
  required String title,
  required String body,
  String? category,
  String? imageUrl,
  String? author,
  String? mediaLink,
  bool isDraft = false,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _CmsMobilePreviewDialog(
      kind: kind,
      title: title,
      body: body,
      category: category,
      imageUrl: imageUrl,
      author: author,
      mediaLink: mediaLink,
      isDraft: isDraft,
    ),
  );
}

class _CmsMobilePreviewDialog extends StatefulWidget {
  final CmsPreviewKind kind;
  final String title;
  final String body;
  final String? category;
  final String? imageUrl;
  final String? author;
  final String? mediaLink;
  final bool isDraft;

  const _CmsMobilePreviewDialog({
    required this.kind,
    required this.title,
    required this.body,
    this.category,
    this.imageUrl,
    this.author,
    this.mediaLink,
    this.isDraft = false,
  });

  @override
  State<_CmsMobilePreviewDialog> createState() =>
      _CmsMobilePreviewDialogState();
}

class _CmsMobilePreviewDialogState extends State<_CmsMobilePreviewDialog> {
  bool _previewDark = false;
  bool _previewRtl = true;

  @override
  Widget build(BuildContext context) {
    final bg = _previewDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardBg = _previewDark ? const Color(0xFF1E293B) : Colors.white;
    final primaryText = _previewDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        _previewDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 780),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.phone_iphone_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'معاينة العرض على الهاتف (375px)',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    tooltip: _previewDark ? 'الوضع النهاري' : 'الوضع الليلي',
                    icon: Icon(
                      _previewDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _previewDark = !_previewDark),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _previewRtl = !_previewRtl),
                    child: Text(_previewRtl ? 'RTL (عربي)' : 'LTR (EN)'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Center(
                  child: Container(
                    width: 375,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: _previewDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFCBD5E1),
                        width: 6,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: Directionality(
                        textDirection: _previewRtl
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        child: Column(
                          children: [
                            // Simulated status bar
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 8,
                              ),
                              color: cardBg,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '9:41',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: primaryText,
                                    ),
                                  ),
                                  if (widget.isDraft)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: const Text(
                                        'مسودة غير منشورة',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.orange,
                                        ),
                                      ),
                                    ),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.wifi_rounded,
                                        size: 14,
                                        color: primaryText,
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.battery_full_rounded,
                                        size: 14,
                                        color: primaryText,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(16),
                                child: _buildPreviewBody(
                                  cardBg: cardBg,
                                  primaryText: primaryText,
                                  secondaryText: secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewBody({
    required Color cardBg,
    required Color primaryText,
    required Color secondaryText,
  }) {
    final hasImage =
        widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty;

    if (widget.kind == CmsPreviewKind.dailyQuote) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.16),
              AppColors.primary.withValues(alpha: 0.05),
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  _previewRtl ? 'نصيحة اليوم' : 'Daily Tip',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              widget.body.trim().isEmpty
                  ? '— نص النصيحة اليومية —'
                  : widget.body.trim(),
              style: TextStyle(
                fontSize: 16,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: primaryText,
              ),
            ),
            if ((widget.author ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '— ${widget.author!.trim()}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: secondaryText,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (widget.kind == CmsPreviewKind.officialPost) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.author?.trim().isNotEmpty == true
                            ? widget.author!.trim()
                            : 'فريق سند الرسمي',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: primaryText,
                        ),
                      ),
                      Text(
                        widget.category ?? 'عام',
                        style: TextStyle(fontSize: 11, color: secondaryText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              widget.body.trim().isEmpty
                  ? '— محتوى المنشور الرسمي —'
                  : widget.body.trim(),
              style: TextStyle(
                fontSize: 14,
                height: 1.55,
                color: primaryText,
              ),
            ),
            if (hasImage) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Image.network(
                    widget.imageUrl!.trim(),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.red.withValues(alpha: 0.1),
                      alignment: Alignment.center,
                      child: const Text(
                        'تعذر تحميل صورة المعاينة',
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Default: Article / Exercise / Video detail preview
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                widget.imageUrl!.trim(),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.red.withValues(alpha: 0.1),
                  alignment: Alignment.center,
                  child: const Text(
                    'تعذر تحميل صورة الغلاف',
                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((widget.category ?? '').trim().isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      widget.category!,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  widget.title.trim().isEmpty
                      ? '— عنوان المحتوى —'
                      : widget.title.trim(),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.body.trim().isEmpty
                      ? '— نص المقال أو التمرين —'
                      : widget.body.trim(),
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.7,
                    color: secondaryText,
                  ),
                ),
                if ((widget.mediaLink ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.link_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.mediaLink!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
