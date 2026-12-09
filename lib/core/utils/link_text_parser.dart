import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';

/// A single piece of parsed text — either plain prose or a tappable link.
class LinkSegment {
  final String text;
  final String? url;

  const LinkSegment({required this.text, this.url});

  bool get isLink => url != null && url!.isNotEmpty;
}

/// Allowed URL schemes for user-facing clickable links.
const Set<String> _kAllowedSchemes = {'http', 'https', 'mailto', 'tel'};

/// Normalizes and validates an admin-supplied URL.
///
/// Prepends `https://` if the admin typed a bare domain like `sanadtherapy.com`
/// or `www.sanadtherapy.com`. Returns `null` if empty or if the scheme is
/// unsafe (e.g. `javascript:`).
String? normalizeSafeUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  String candidate = trimmed;
  if (!candidate.contains('://') &&
      !candidate.startsWith('mailto:') &&
      !candidate.startsWith('tel:')) {
    // Only auto-prepend https:// when it looks like a hostname (no whitespace,
    // contains a dot, and does not have an arbitrary scheme colon).
    if (!candidate.contains(' ') &&
        candidate.contains('.') &&
        !candidate.contains(':')) {
      candidate = 'https://$candidate';
    } else {
      return null;
    }
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null) return null;
  final scheme = uri.scheme.toLowerCase();
  if (!_kAllowedSchemes.contains(scheme)) return null;
  if ((scheme == 'http' || scheme == 'https') && uri.host.isEmpty) return null;
  return uri.toString();
}

/// Formats a masked link as `[label](url)` for inline insertion into messages.
String formatMaskedLink(String label, String url) {
  final sanitized = label
      .trim()
      .replaceAll('[', '(')
      .replaceAll(']', ')');
  final cleanLabel = sanitized.isEmpty ? 'اضغط هنا' : sanitized;
  final safeUrl = normalizeSafeUrl(url) ?? url.trim();
  return '[$cleanLabel]($safeUrl)';
}

/// Regex matching either:
///  - Group 1 & 2: markdown masked link `[label](url)`
///  - Group 3: bare `http://` or `https://` URL
final RegExp _kLinkPattern = RegExp(
  r'\[([^\[\]]+)\]\((https?://[^\s\)]+|mailto:[^\s\)]+|tel:[^\s\)]+)\)|(https?://[^\s<>\[\]()]+)',
  caseSensitive: false,
);

/// Splits [input] into plain-text and link [LinkSegment]s.
List<LinkSegment> parseLinkSegments(String input) {
  if (input.isEmpty) return const [];
  final segments = <LinkSegment>[];
  int cursor = 0;

  for (final match in _kLinkPattern.allMatches(input)) {
    if (match.start > cursor) {
      segments.add(LinkSegment(text: input.substring(cursor, match.start)));
    }

    final maskedLabel = match.group(1);
    final maskedUrl = match.group(2);
    final bareUrl = match.group(3);

    if (maskedLabel != null && maskedUrl != null) {
      final safe = normalizeSafeUrl(maskedUrl);
      if (safe != null) {
        segments.add(LinkSegment(text: maskedLabel, url: safe));
      } else {
        segments.add(LinkSegment(text: match.group(0)!));
      }
    } else if (bareUrl != null) {
      // Trim trailing sentence punctuation commonly attached to bare URLs.
      var cleaned = bareUrl;
      var trailing = '';
      while (cleaned.isNotEmpty && '.,;:!?،؛'.contains(cleaned[cleaned.length - 1])) {
        trailing = cleaned[cleaned.length - 1] + trailing;
        cleaned = cleaned.substring(0, cleaned.length - 1);
      }
      final safe = normalizeSafeUrl(cleaned);
      if (safe != null) {
        segments.add(LinkSegment(text: cleaned, url: safe));
      } else {
        segments.add(LinkSegment(text: cleaned));
      }
      if (trailing.isNotEmpty) {
        segments.add(LinkSegment(text: trailing));
      }
    }

    cursor = match.end;
  }

  if (cursor < input.length) {
    segments.add(LinkSegment(text: input.substring(cursor)));
  }
  return segments;
}

/// Converts masked links `[اضغط هنا](https://...)` into plain readable labels
/// (`اضغط هنا`) for push previews and thread list snippets.
String stripMaskedLinksToLabels(String input) {
  if (input.isEmpty) return input;
  return input.replaceAllMapped(_kLinkPattern, (m) {
    if (m.group(1) != null) return m.group(1)!;
    return m.group(0)!;
  });
}

/// Opens [rawUrl] externally if it passes scheme validation.
Future<bool> launchSafeUrl(String rawUrl) async {
  final safe = normalizeSafeUrl(rawUrl);
  if (safe == null) return false;
  final uri = Uri.tryParse(safe);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('launchSafeUrl failed for $safe: $e');
    return false;
  }
}

/// Renders text with tappable masked links (`[اضغط هنا](https://...)`) and
/// auto-detected URLs while cleanly managing [TapGestureRecognizer] lifecycles.
class LinkifiedText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final Color? linkColor;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final void Function(String url)? onLinkTap;

  const LinkifiedText(
    this.text, {
    super.key,
    this.style,
    this.linkColor,
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.onLinkTap,
  });

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final segments = parseLinkSegments(widget.text);
    final baseStyle = widget.style ?? DefaultTextStyle.of(context).style;
    final resolvedLinkColor = widget.linkColor ?? AppColors.primary;

    final spans = <InlineSpan>[];
    for (final seg in segments) {
      if (seg.isLink) {
        final url = seg.url!;
        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            if (widget.onLinkTap != null) {
              widget.onLinkTap!(url);
            } else {
              launchSafeUrl(url);
            }
          };
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: seg.text,
            style: baseStyle.copyWith(
              color: resolvedLinkColor,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline,
              decorationColor: resolvedLinkColor,
            ),
            recognizer: recognizer,
          ),
        );
      } else {
        spans.add(TextSpan(text: seg.text, style: baseStyle));
      }
    }

    return Text.rich(
      TextSpan(children: spans, style: baseStyle),
      maxLines: widget.maxLines,
      overflow: widget.overflow ??
          (widget.maxLines != null ? TextOverflow.ellipsis : TextOverflow.clip),
      textAlign: widget.textAlign,
    );
  }
}

/// Bilingual admin dialog to compose a masked link with a cover label
/// (e.g. "اضغط هنا") and target URL.
Future<({String label, String url})?> showAdminInsertLinkDialog(
  BuildContext context, {
  required bool isAr,
  String initialLabel = '',
  String initialUrl = '',
}) async {
  final labelCtrl = TextEditingController(
    text: initialLabel.isNotEmpty
        ? initialLabel
        : (isAr ? 'اضغط هنا' : 'Click here'),
  );
  final urlCtrl = TextEditingController(text: initialUrl);
  String? error;

  final result = await showDialog<({String label, String url})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.link_rounded, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isAr ? 'إدراج رابط بغلاف مخصص' : 'Insert Masked Link',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr
                    ? 'يظهر للعميل اسم الغلاف فقط (مثلاً: اضغط هنا) وعند الضغط عليه ينتقل مباشرة إلى الرابط.'
                    : 'Users see only the cover label (e.g. Click here) and tapping opens the URL.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(ctx).textTheme.bodySmall?.color,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: labelCtrl,
                decoration: InputDecoration(
                  labelText: isAr
                      ? 'اسم غلاف الرابط (مثل: اضغط هنا)'
                      : 'Link cover label (e.g. Click here)',
                  prefixIcon: const Icon(Icons.label_outline_rounded, size: 19),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: isAr ? 'الرابط (URL)' : 'Destination URL',
                  hintText: 'https://sanadtherapy.com/...',
                  prefixIcon: const Icon(Icons.public_rounded, size: 19),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final safeUrl = normalizeSafeUrl(urlCtrl.text);
              if (safeUrl == null) {
                setLocal(
                  () => error = isAr
                      ? 'الرجاء إدخال رابط صحيح يبدأ بـ https://'
                      : 'Please enter a valid URL starting with https://',
                );
                return;
              }
              final label = labelCtrl.text.trim().isNotEmpty
                  ? labelCtrl.text.trim()
                  : (isAr ? 'اضغط هنا' : 'Click here');
              Navigator.of(ctx).pop((label: label, url: safeUrl));
            },
            icon: const Icon(Icons.add_link_rounded, size: 18),
            label: Text(isAr ? 'إدراج الرابط' : 'Insert Link'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    ),
  );

  labelCtrl.dispose();
  urlCtrl.dispose();
  return result;
}
