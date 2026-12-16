import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/language_provider.dart';
import '../../../core/providers/system_settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../routes/app_routes.dart';
import '../../profile/providers/profile_provider.dart';
import '../models/musaid_models.dart';
import '../providers/musaid_provider.dart';

/// Stage 1 Home Card («مساعد سند») placed directly beneath MoodSelector.
///
/// Signature Deep Sanad Teal Sanctuary design (Mohaned 2026-12-16):
/// - Unmistakable deep oceanic Sanad teal surface (`#0B6375` → `#084958`)
///   so the eye immediately distinguishes Musaid Sanad from the warm
///   champagne-gold Daily Challenge card below.
/// - NO mascot on the Home card (mascot appears inside Musaid Sanad only).
/// - Elevated high-contrast white prompt composer bar with directional CTA.
/// - Up to 4 admin-configurable quick-tap suggestions arranged in a balanced
///   2×2 tactile frosted-glass grid (0 AI token cost).
/// - Quiet, legible privacy footer.
class MusaidSanadHomeCard extends ConsumerWidget {
  const MusaidSanadHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final systemSettings =
        ref.watch(systemSettingsProvider).valueOrNull ?? const SystemSettings();
    if (!systemSettings.showMusaidHomeCard) return const SizedBox.shrink();

    final config =
        ref.watch(musaidConfigProvider).valueOrNull ?? MusaidConfig.defaults();
    final now = DateTime.now();
    if (!config.isVisibleAt(now)) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final gender = ref.watch(profileProvider).user?.gender;
    String t(String text) =>
        isAr ? MusaidGenderText.adapt(text, gender: gender) : text;

    final quickPills = config.resolveHomeSuggestions(now: now, limit: 4);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: MusaidSanadCardSurface(
        isDark: isDark,
        isArabic: isAr,
        title: config.title(isAr),
        question: t(config.question(isAr)),
        placeholder: t(config.placeholder(isAr)),
        privacyLine: t(config.privacyLine(isAr)),
        suggestions: quickPills,
        labelAdapter: t,
        onInputTap: () => context.push(AppRoutes.musaidSanad),
        onSuggestionTap: (suggestion) => context.push(
          AppRoutes.musaidSanad,
          extra: {'suggestionId': suggestion.id},
        ),
      ),
    );
  }
}

/// Pure visual surface for «مساعد سند», shared between the Home screen and the
/// Admin Live Mobile Preview so both render the exact same signature design.
class MusaidSanadCardSurface extends StatelessWidget {
  const MusaidSanadCardSurface({
    super.key,
    required this.isDark,
    required this.isArabic,
    required this.title,
    required this.question,
    required this.placeholder,
    required this.privacyLine,
    required this.suggestions,
    this.labelAdapter,
    this.onInputTap,
    this.onSuggestionTap,
  });

  final bool isDark;
  final bool isArabic;
  final String title;
  final String question;
  final String placeholder;
  final String privacyLine;
  final List<MusaidSuggestion> suggestions;
  final String Function(String text)? labelAdapter;
  final VoidCallback? onInputTap;
  final ValueChanged<MusaidSuggestion>? onSuggestionTap;

  @override
  Widget build(BuildContext context) {
    final adapt = labelAdapter ?? (String s) => s;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final surfaceColors = isDark
        ? const [Color(0xFF092A34), Color(0xFF0C4150), Color(0xFF061E26)]
        : const [Color(0xFF0B7E93), Color(0xFF085B6E), Color(0xFF053B48)];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: surfaceColors,
          stops: const [0.0, 0.54, 1.0],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark
              ? const Color(0xFF5EEAD4).withValues(alpha: 0.26)
              : Colors.white.withValues(alpha: 0.28),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF053B48)
                .withValues(alpha: isDark ? 0.50 : 0.30),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            // Quiet architectural breathing arcs + top specular shimmer line.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _SanctuaryArcsPainter(isRtl: isRtl, isDark: isDark),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: Frosted Sanctuary Emblem + Title/Presence Pill + Headline
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.20),
                              Colors.white.withValues(alpha: 0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.30),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFC8F7F2),
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 7,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  title,
                                  style: AppTypography.labelLarge.copyWith(
                                    color: const Color(0xFFA7F3EE),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                    height: 1.2,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.18),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 5.5,
                                        height: 5.5,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF7BF2E0),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4.5),
                                      Text(
                                        isArabic ? 'متاح لك الآن' : 'Here for you',
                                        style: const TextStyle(
                                          color: Color(0xFFE6FFFA),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          height: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              question,
                              style: AppTypography.headingSmall.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 17.5,
                                height: 1.28,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Elevated tactile capsule prompt composer
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF081B22) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF285B67)
                            : Colors.white.withValues(alpha: 0.95),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.30 : 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        key: const ValueKey('musaid_home_input_trigger'),
                        borderRadius: BorderRadius.circular(20),
                        onTap: onInputTap,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF123640)
                                      : const Color(0xFFEAF7F8),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.edit_note_rounded,
                                  size: 17,
                                  color: isDark
                                      ? const Color(0xFF5EEAD4)
                                      : const Color(0xFF0A6D80),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  placeholder,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: isDark
                                        ? const Color(0xFF9EB5BD)
                                        : const Color(0xFF4F6973),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  12,
                                  6,
                                  6,
                                  6,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: AlignmentDirectional.topStart,
                                    end: AlignmentDirectional.bottomEnd,
                                    colors: [
                                      Color(0xFF0D889D),
                                      Color(0xFF075666),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isArabic ? 'ابدأ' : 'Start',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.22),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isRtl
                                            ? Icons.arrow_back_rounded
                                            : Icons.arrow_forward_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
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

                  // 4 Quick-Tap Suggestions in a balanced 2×2 tactile frosted grid
                  if (suggestions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _SuggestionTileGrid(
                      suggestions: suggestions,
                      isArabic: isArabic,
                      isRtl: isRtl,
                      adapt: adapt,
                      onTap: onSuggestionTap,
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Quiet hairline divider + reassuring privacy bar
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.13),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 14,
                        color: Color(0xFF99F6E4),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          privacyLine,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.84),
                            height: 1.3,
                          ),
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
    );
  }
}

/// Balanced 2-column grid of frosted-glass suggestion tiles (eliminates ragged
/// orphan chips while supporting 1–4 admin-configured suggestions cleanly).
class _SuggestionTileGrid extends StatelessWidget {
  const _SuggestionTileGrid({
    required this.suggestions,
    required this.isArabic,
    required this.isRtl,
    required this.adapt,
    required this.onTap,
  });

  final List<MusaidSuggestion> suggestions;
  final bool isArabic;
  final bool isRtl;
  final String Function(String text) adapt;
  final ValueChanged<MusaidSuggestion>? onTap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < suggestions.length; i += 2) {
      final first = suggestions[i];
      final second = i + 1 < suggestions.length ? suggestions[i + 1] : null;
      if (i > 0) rows.add(const SizedBox(height: 8));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _SuggestionTile(
                  suggestion: first,
                  label: adapt(first.title(isArabic)),
                  isRtl: isRtl,
                  onTap: onTap == null ? null : () => onTap!(first),
                ),
              ),
              if (second != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _SuggestionTile(
                    suggestion: second,
                    label: adapt(second.title(isArabic)),
                    isRtl: isRtl,
                    onTap: onTap == null ? null : () => onTap!(second),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.suggestion,
    required this.label,
    required this.isRtl,
    required this.onTap,
  });

  final MusaidSuggestion suggestion;
  final String label;
  final bool isRtl;
  final VoidCallback? onTap;

  static Color _medallionTint(String id, String iconName) {
    final key = '${id.toLowerCase()} ${iconName.toLowerCase()}';
    if (key.contains('sleep') || key.contains('night') || key.contains('moon')) {
      return const Color(0xFFA5C8FF);
    }
    if (key.contains('relation') || key.contains('heart') || key.contains('people')) {
      return const Color(0xFFFDA4AF);
    }
    if (key.contains('lone') || key.contains('sad') || key.contains('stress')) {
      return const Color(0xFFFCD34D);
    }
    return const Color(0xFF7BF2E0);
  }

  @override
  Widget build(BuildContext context) {
    final tint = _medallionTint(suggestion.id, suggestion.iconName);

    return Material(
      color: Colors.white.withValues(alpha: 0.11),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        key: ValueKey('musaid_home_chip_${suggestion.id}'),
        borderRadius: BorderRadius.circular(15),
        splashColor: Colors.white.withValues(alpha: 0.18),
        highlightColor: Colors.white.withValues(alpha: 0.10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(9, 10, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.08),
                Colors.white.withValues(alpha: 0.01),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.21),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: tint.withValues(alpha: 0.36),
                    width: 0.9,
                  ),
                ),
                child: Icon(
                  MusaidStepLibrary.iconFor(suggestion.iconName),
                  size: 14.5,
                  color: tint,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                isRtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 15,
                color: Colors.white.withValues(alpha: 0.48),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle concentric sanctuary ripples + quiet top specular highlight.
class _SanctuaryArcsPainter extends CustomPainter {
  const _SanctuaryArcsPainter({required this.isRtl, required this.isDark});

  final bool isRtl;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(isRtl ? size.width * 0.90 : size.width * 0.10, -14);

    // Calm radial sanctuary aura behind emblem
    final fillPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF7BF2E0).withValues(alpha: isDark ? 0.14 : 0.18),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: origin, radius: size.width * 0.68));
    canvas.drawCircle(origin, size.width * 0.68, fillPaint);

    // Secondary soft opposite-corner luminance for depth balance
    final bottomOrigin = Offset(
      isRtl ? size.width * 0.12 : size.width * 0.88,
      size.height + 24,
    );
    final bottomGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF2DD4BF).withValues(alpha: isDark ? 0.08 : 0.10),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: bottomOrigin, radius: size.width * 0.45),
      );
    canvas.drawCircle(bottomOrigin, size.width * 0.45, bottomGlow);

    // Concentric silk-thin breathing ripples
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: isDark ? 0.07 : 0.09);
    canvas.drawCircle(origin, size.width * 0.30, ringPaint);
    canvas.drawCircle(origin, size.width * 0.50, ringPaint);
    canvas.drawCircle(origin, size.width * 0.72, ringPaint..color = Colors.white.withValues(alpha: 0.04));

    // Specular top-edge hairline
    final topShimmer = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: isDark ? 0.18 : 0.28),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 2))
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(24, 0.8), Offset(size.width - 24, 0.8), topShimmer);
  }

  @override
  bool shouldRepaint(covariant _SanctuaryArcsPainter oldDelegate) =>
      oldDelegate.isRtl != isRtl || oldDelegate.isDark != isDark;
}
