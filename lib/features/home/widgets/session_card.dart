import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import 'home_card_motion.dart';

/// Next-session card. Empty state invites the first booking with an
/// illustration; booked state highlights therapist + time on a teal accent.
class SessionCard extends StatelessWidget {
  final String title;
  final String dateTime;
  final String? therapistName;
  final String? sessionType;
  final VoidCallback? onCalendarTap;
  final VoidCallback? onTap;
  final bool isEmpty;
  final bool isLoading;

  const SessionCard({
    super.key,
    required this.title,
    required this.dateTime,
    this.therapistName,
    this.sessionType,
    this.onCalendarTap,
    this.onTap,
    this.isEmpty = false,
    this.isLoading = false,
  });

  static const _teal = Color(0xFF0E768A);
  static const _ink = Color(0xFF0C222D);
  static const _muted = Color(0xFF5D7685);

  IconData get _sessionIcon {
    switch (sessionType) {
      case 'audio':
        return Icons.phone_in_talk_rounded;
      case 'chat':
        return Icons.chat_bubble_outline_rounded;
      case 'video':
      default:
        return Icons.videocam_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isLoading) return _buildLoadingState(isDark);

    final radius = BorderRadius.circular(22);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: HomeEntrance(
        child: HomePressScale(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onTap!();
                    },
              borderRadius: radius,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: isDark
                        ? const [Color(0xFF172934), Color(0xFF101D26)]
                        : isEmpty
                        ? const [Color(0xFFFFFFFF), Color(0xFFF4FAFB)]
                        : const [Color(0xFFEAF6F8), Color(0xFFFFFFFF)],
                  ),
                  border: Border.all(
                    color: _teal.withValues(alpha: isDark ? 0.3 : 0.16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.32)
                          : const Color(0xFF0C5A67).withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      isEmpty ? const _Thumb() : _iconTile(),
                      const SizedBox(width: 14),
                      Expanded(child: _copy(context, isDark)),
                      const SizedBox(width: 10),
                      isEmpty ? _bookPill(context) : _calendarButton(isDark),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _copy(BuildContext context, bool isDark) {
    final ar = Localizations.maybeLocaleOf(context)?.languageCode != 'en';
    final strong = isDark ? Colors.white : _ink;
    final soft = isDark ? const Color(0xFFA6BCC8) : _muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(
            color: isDark ? const Color(0xFF7AD7E6) : _teal,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        if (isEmpty) ...[
          Text(
            dateTime,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelLarge.copyWith(
              color: strong,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            ar ? 'ابدأ أول جلسة لك مع أخصائي' : 'Start your first session',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(color: soft),
          ),
        ] else ...[
          if (therapistName != null) ...[
            Text(
              therapistName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelLarge.copyWith(
                color: strong,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _teal.withValues(alpha: isDark ? 0.22 : 0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_rounded, size: 13, color: soft),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    dateTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: isDark ? Colors.white : _ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _iconTile() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1594AC), Color(0xFF0C5A67)],
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: _teal.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(_sessionIcon, size: 24, color: Colors.white),
    );
  }

  Widget _bookPill(BuildContext context) {
    final ar = Localizations.maybeLocaleOf(context)?.languageCode != 'en';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0C5A67),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ar ? 'احجز' : 'Book',
            style: AppTypography.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 4),
          const HomeArrowNudge(color: Colors.white, size: 14),
        ],
      ),
    );
  }

  Widget _calendarButton(bool isDark) {
    return InkWell(
      onTap: onCalendarTap ?? onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: _teal.withValues(alpha: 0.18)),
        ),
        child: Icon(
          Icons.calendar_today_rounded,
          size: 17,
          color: isDark ? const Color(0xFF7AD7E6) : _teal,
        ),
      ),
    );
  }

  Widget _buildLoadingState(bool isDark) {
    final block = isDark ? Colors.white12 : const Color(0xFFE7F2F5);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF172934) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _teal.withValues(alpha: isDark ? 0.22 : 0.12),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: block,
              borderRadius: BorderRadius.circular(17),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 120, height: 13, color: block),
                const SizedBox(height: 8),
                Container(width: 84, height: 11, color: block),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(17),
      child: SizedBox(
        width: 64,
        height: 64,
        child: KenBurnsImage(
          child: Image.asset(
            'assets/images/home_session.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFFE7F2F5),
              child: Icon(
                Icons.event_available_rounded,
                color: Color(0xFF0E768A),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
