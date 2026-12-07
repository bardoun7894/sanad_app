import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/content_share_utils.dart';
import '../../../content/models/content_models.dart';
import '../home_card_motion.dart';

/// Visual recipe for an [EditorialContentCard] (article, exercise, ...).
class EditorialStyle {
  const EditorialStyle({
    required this.kindIcon,
    required this.kindAr,
    required this.kindEn,
    required this.accent,
    required this.ctaAr,
    required this.ctaEn,
    required this.ctaIcon,
    required this.ctaBg,
    required this.ctaFg,
    required this.fallbackAsset,
  });

  final IconData kindIcon;
  final String kindAr;
  final String kindEn;
  final Color accent;
  final String ctaAr;
  final String ctaEn;
  final IconData? ctaIcon;
  final Color ctaBg;
  final Color ctaFg;
  final String fallbackAsset;
}

/// Editorial recommendation card: cover image with scrim, kind chip and
/// duration on the image, title + summary, tinted CTA and share actions.
class EditorialContentCard extends StatelessWidget {
  const EditorialContentCard({
    super.key,
    required this.content,
    required this.onTap,
    required this.style,
  });

  final ContentItem content;
  final VoidCallback onTap;
  final EditorialStyle style;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final en = Localizations.maybeLocaleOf(context)?.languageCode == 'en';
    final radius = BorderRadius.circular(22);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingXl,
        vertical: AppTheme.spacingXs,
      ),
      child: HomeEntrance(
        delay: const Duration(milliseconds: 90),
        child: HomePressScale(
          scale: 0.98,
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF16232D) : Colors.white,
                borderRadius: radius,
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : const Color(0xFFE4EDF0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.4)
                        : const Color(0xFF0C5A67).withValues(alpha: 0.08),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _cover(context, en),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          content.localizedTitle(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.headingSmall.copyWith(
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0C222D),
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          content.localizedDescription(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium.copyWith(
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF5D7685),
                            fontSize: 13,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(child: _cta(en, isDark)),
                            const SizedBox(width: 10),
                            _ShareIcon(
                              isDark: isDark,
                              onTap: () =>
                                  ContentShareUtils.shareContent(content),
                              child: Icon(
                                Icons.ios_share_rounded,
                                size: 17,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF5D7685),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _ShareIcon(
                              isDark: isDark,
                              onTap: () =>
                                  ContentShareUtils.shareViaWhatsApp(content),
                              child: const FaIcon(
                                FontAwesomeIcons.whatsapp,
                                size: 17,
                                color: Color(0xFF25D366),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cover(BuildContext context, bool en) {
    final url = content.thumbnailUrl;
    final fallback = Image.asset(style.fallbackAsset, fit: BoxFit.cover);
    final duration = content.localizedDuration(context);
    return SizedBox(
      height: 150,
      child: Stack(
        fit: StackFit.expand,
        children: [
          KenBurnsImage(
            child: url == null || url.isEmpty
                ? fallback
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback,
                    frameBuilder: (_, child, frame, sync) => sync
                        ? child
                        : AnimatedOpacity(
                            opacity: frame == null ? 0 : 1,
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOut,
                            child: child,
                          ),
                  ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.35, 1],
                colors: [Color(0x00000000), Color(0x8C06232B)],
              ),
            ),
          ),
          PositionedDirectional(
            top: 12,
            start: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(style.kindIcon, size: 13, color: style.accent),
                  const SizedBox(width: 4),
                  Text(
                    content.localizedCategory(
                      context,
                      fallback: en ? style.kindEn : style.kindAr,
                    ),
                    style: AppTypography.caption.copyWith(
                      color: style.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (duration.isNotEmpty)
            PositionedDirectional(
              bottom: 10,
              start: 14,
              child: Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    duration,
                    style: AppTypography.caption.copyWith(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cta(bool en, bool isDark) {
    final lightTint = style.ctaBg.computeLuminance() > 0.5;
    final bg = isDark && lightTint
        ? const Color(0xFF7AD7E6).withValues(alpha: 0.14)
        : style.ctaBg;
    final fg = isDark && lightTint ? const Color(0xFF7AD7E6) : style.ctaFg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (style.ctaIcon != null) ...[
            Icon(style.ctaIcon, size: 17, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            en ? style.ctaEn : style.ctaAr,
            style: AppTypography.labelLarge.copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
          if (style.ctaIcon == null) ...[
            const SizedBox(width: 6),
            HomeArrowNudge(color: fg, size: 15),
          ],
        ],
      ),
    );
  }
}

class _ShareIcon extends StatelessWidget {
  const _ShareIcon({
    required this.child,
    required this.onTap,
    required this.isDark,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : const Color(0xFFF3F7F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFFE4EDF0),
          ),
        ),
        child: Center(child: child),
      ),
    );
  }
}
