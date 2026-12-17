import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../core/theme/app_colors.dart';

/// Required aspect-ratio presets for CMS uploads.
enum CmsImageAspectPreset {
  articleBanner('مقال / تمرين (16:9)', 16 / 9, 1280, 720),
  officialPost('منشور رسمي (4:3)', 4 / 3, 1200, 900),
  squareCard('بطاقة مربعة (1:1)', 1.0, 1024, 1024);

  final String labelAr;
  final double aspectRatio;
  final int targetWidth;
  final int targetHeight;

  const CmsImageAspectPreset(
    this.labelAr,
    this.aspectRatio,
    this.targetWidth,
    this.targetHeight,
  );
}

class MediaCheckResult {
  final bool isValid;
  final bool isWarning;
  final String messageAr;
  final int? statusCode;

  const MediaCheckResult({
    required this.isValid,
    this.isWarning = false,
    required this.messageAr,
    this.statusCode,
  });
}

/// Pre-publish link & image validator + automatic aspect-ratio center-cropper.
class PrePublishMediaValidator {
  /// Validates URL syntax (must be http/https with valid host).
  static MediaCheckResult validateUrlSyntax(String? rawUrl) {
    final trimmed = (rawUrl ?? '').trim();
    if (trimmed.isEmpty) {
      return const MediaCheckResult(
        isValid: true,
        messageAr: 'لا يوجد رابط محدد (اختياري).',
      );
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty ||
        !uri.host.contains('.')) {
      return const MediaCheckResult(
        isValid: false,
        messageAr: 'صيغة الرابط غير صالحة — يجب أن يبدأ بـ https:// ويحتوي على نطاق صحيح.',
      );
    }
    return const MediaCheckResult(
      isValid: true,
      messageAr: 'صيغة الرابط صحيحة.',
    );
  }

  /// Performs syntax + live reachability check (HTTP HEAD with GET fallback).
  static Future<MediaCheckResult> checkLinkReachable(
    String rawUrl, {
    http.Client? client,
  }) async {
    final syntax = validateUrlSyntax(rawUrl);
    if (!syntax.isValid) return syntax;
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return syntax;

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final uri = Uri.parse(trimmed);
      http.Response res;
      try {
        res = await httpClient
            .head(uri)
            .timeout(const Duration(seconds: 6));
      } catch (_) {
        res = await httpClient
            .get(uri)
            .timeout(const Duration(seconds: 6));
      }
      if (res.statusCode >= 200 && res.statusCode < 400) {
        return MediaCheckResult(
          isValid: true,
          statusCode: res.statusCode,
          messageAr: 'الرابط يعمل بشكل سليم (HTTP ${res.statusCode}).',
        );
      }
      return MediaCheckResult(
        isValid: false,
        statusCode: res.statusCode,
        messageAr: 'الرابط أعاد خطأ (HTTP ${res.statusCode}) — يرجى التحقق منه قبل النشر.',
      );
    } on http.ClientException {
      // On Flutter Web, cross-origin servers without CORS headers throw ClientException
      // even when the link is valid. Warn clearly without falsely blocking valid URLs.
      return const MediaCheckResult(
        isValid: true,
        isWarning: true,
        messageAr: 'صيغة الرابط صحيحة، لكن الخادم الخارجي يمنع الفحص التلقائي (CORS) — يُنصح بفتحه للتأكد.',
      );
    } catch (_) {
      return const MediaCheckResult(
        isValid: false,
        messageAr: 'تعذر الوصول إلى الرابط (تحقق من الاتصال أو صلاحية الرابط).',
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  /// Checks whether an image URL is valid and reachable (and image content-type).
  static Future<MediaCheckResult> checkImageUrl(
    String rawUrl, {
    http.Client? client,
  }) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return const MediaCheckResult(
        isValid: true,
        messageAr: 'لا توجد صورة محددة.',
      );
    }
    final syntax = validateUrlSyntax(trimmed);
    if (!syntax.isValid) return syntax;

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final uri = Uri.parse(trimmed);
      final res = await httpClient.head(uri).timeout(const Duration(seconds: 6));
      final ct = (res.headers['content-type'] ?? '').toLowerCase();
      if (res.statusCode >= 200 && res.statusCode < 400) {
        if (ct.isNotEmpty && !ct.startsWith('image/')) {
          return MediaCheckResult(
            isValid: false,
            statusCode: res.statusCode,
            messageAr: 'الرابط لا يشير إلى ملف صورة (النوع: $ct).',
          );
        }
        return MediaCheckResult(
          isValid: true,
          statusCode: res.statusCode,
          messageAr: 'رابط الصورة سليم وجاهز للنشر.',
        );
      }
      return MediaCheckResult(
        isValid: false,
        statusCode: res.statusCode,
        messageAr: 'الصورة غير متاحة (HTTP ${res.statusCode}).',
      );
    } on http.ClientException {
      return const MediaCheckResult(
        isValid: true,
        isWarning: true,
        messageAr: 'صيغة رابط الصورة صحيحة، لكن الخادم يمنع الفحص المباشر (CORS) — تحقق من المعاينة.',
      );
    } catch (_) {
      return const MediaCheckResult(
        isValid: false,
        messageAr: 'تعذر فحص رابط الصورة — تأكد أنه رابط عام مباشر.',
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  /// Pure math helper: computes the centered source crop rectangle inside a
  /// [sourceWidth] x [sourceHeight] image for a desired [targetAspectRatio].
  static Rect computeCenterCropRect({
    required double sourceWidth,
    required double sourceHeight,
    required double targetAspectRatio,
  }) {
    final sourceRatio = sourceWidth / sourceHeight;
    if ((sourceRatio - targetAspectRatio).abs() < 0.01) {
      return Rect.fromLTWH(0, 0, sourceWidth, sourceHeight);
    }
    if (sourceRatio > targetAspectRatio) {
      // Source is wider -> crop width symmetrically.
      final newWidth = sourceHeight * targetAspectRatio;
      final left = (sourceWidth - newWidth) / 2.0;
      return Rect.fromLTWH(left, 0, newWidth, sourceHeight);
    } else {
      // Source is taller -> crop height symmetrically.
      final newHeight = sourceWidth / targetAspectRatio;
      final top = (sourceHeight - newHeight) / 2.0;
      return Rect.fromLTWH(0, top, sourceWidth, newHeight);
    }
  }

  /// Automatically center-crops and scales [sourceBytes] to the exact required
  /// aspect ratio & dimensions of [preset], outputting PNG bytes ready for upload.
  static Future<Uint8List> autoCropImageBytes(
    Uint8List sourceBytes, {
    CmsImageAspectPreset preset = CmsImageAspectPreset.articleBanner,
  }) async {
    final codec = await ui.instantiateImageCodec(sourceBytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    final srcRect = computeCenterCropRect(
      sourceWidth: image.width.toDouble(),
      sourceHeight: image.height.toDouble(),
      targetAspectRatio: preset.aspectRatio,
    );

    final outW = preset.targetWidth.toDouble();
    final outH = preset.targetHeight.toDouble();
    final dstRect = Rect.fromLTWH(0, 0, outW, outH);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, dstRect);
    final paint = Paint()..filterQuality = FilterQuality.high;
    canvas.drawImageRect(image, srcRect, dstRect, paint);

    final picture = recorder.endRecording();
    final croppedImage =
        await picture.toImage(preset.targetWidth, preset.targetHeight);
    final byteData =
        await croppedImage.toByteData(format: ui.ImageByteFormat.png);

    image.dispose();
    croppedImage.dispose();

    if (byteData == null) {
      return sourceBytes;
    }
    return byteData.buffer.asUint8List();
  }
}

/// Drop-in pre-publish validation bar for CMS editor dialogs.
class PrePublishValidationBar extends StatefulWidget {
  final TextEditingController? linkController;
  final TextEditingController? imageUrlController;

  const PrePublishValidationBar({
    super.key,
    this.linkController,
    this.imageUrlController,
  });

  @override
  State<PrePublishValidationBar> createState() =>
      _PrePublishValidationBarState();
}

class _PrePublishValidationBarState extends State<PrePublishValidationBar> {
  bool _checking = false;
  MediaCheckResult? _linkResult;
  MediaCheckResult? _imageResult;

  Future<void> _runCheck() async {
    setState(() => _checking = true);
    MediaCheckResult? linkRes;
    MediaCheckResult? imgRes;

    final link = widget.linkController?.text.trim() ?? '';
    final img = widget.imageUrlController?.text.trim() ?? '';

    if (link.isNotEmpty) {
      linkRes = await PrePublishMediaValidator.checkLinkReachable(link);
    }
    if (img.isNotEmpty) {
      imgRes = await PrePublishMediaValidator.checkImageUrl(img);
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _linkResult = linkRes;
      _imageResult = imgRes;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: _checking ? null : _runCheck,
          icon: _checking
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.verified_outlined, size: 16),
          label: Text(
            _checking
                ? 'جارٍ فحص الروابط والصور...'
                : 'فحص الروابط والصور قبل النشر',
          ),
        ),
        if (_linkResult != null) ...[
          const SizedBox(height: 6),
          _ResultBadge(prefix: 'الرابط: ', result: _linkResult!),
        ],
        if (_imageResult != null) ...[
          const SizedBox(height: 6),
          _ResultBadge(prefix: 'الصورة: ', result: _imageResult!),
        ],
      ],
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final String prefix;
  final MediaCheckResult result;

  const _ResultBadge({required this.prefix, required this.result});

  @override
  Widget build(BuildContext context) {
    final color = result.isValid ? AppColors.statusSuccess : AppColors.statusDanger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            result.isValid
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$prefix${result.messageAr}',
              style: TextStyle(fontSize: 12, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
