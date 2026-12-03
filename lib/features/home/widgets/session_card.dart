import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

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
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    if (isLoading) {
      return _buildLoadingState(isDark);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: isDark
                    ? const [Color(0xFF172934), Color(0xFF101D26)]
                    : const [Color(0xFFFFFFFF), Color(0xFFF3FAFC)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (isEmpty ? AppColors.borderLight : AppColors.primary)
                    .withValues(alpha: isDark ? 0.28 : (isEmpty ? 0.9 : 0.2)),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.32)
                      : const Color(0xFF0C5A67).withValues(alpha: 0.07),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: isEmpty
                        ? null
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF1594AC), Color(0xFF0E768A)],
                          ),
                    color: isEmpty
                        ? (isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFFEFF5F7))
                        : null,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isEmpty ? Icons.event_available_rounded : _sessionIcon,
                    size: 21,
                    color: isEmpty
                        ? (isDark
                            ? const Color(0xFFA6BCC8)
                            : const Color(0xFF5D7685))
                        : Colors.white,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF0C222D),
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (therapistName != null && !isEmpty) ...[
                        Text(
                          therapistName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: isDark
                                ? const Color(0xFF7AD7E6)
                                : const Color(0xFF0E768A),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        dateTime,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: isDark
                              ? const Color(0xFFA6BCC8)
                              : const Color(0xFF5D7685),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: isEmpty ? onTap : (onCalendarTap ?? onTap),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(
                        alpha: isDark ? 0.2 : 0.11,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isEmpty
                          ? (isRtl
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_forward_rounded)
                          : Icons.calendar_today_rounded,
                      size: 18,
                      color: isDark
                          ? const Color(0xFF7AD7E6)
                          : const Color(0xFF0E768A),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState(bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF172934) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark ? Colors.white12 : const Color(0xFFE7F2F5),
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 120,
                  height: 13,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white12 : const Color(0xFFE7F2F5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 84,
                  height: 11,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : const Color(0xFFF0F6F8),
                    borderRadius: BorderRadius.circular(6),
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
