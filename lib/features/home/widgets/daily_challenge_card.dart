import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../routes/app_routes.dart';
import '../../auth/providers/auth_provider.dart';
import '../../engagement/models/challenge.dart';
import '../../engagement/providers/challenge_provider.dart';
import '../../gamification/providers/monthly_gamification_provider.dart';

/// Soft-Glass Daily Challenge Card with server-verified 10-hour completion lock.
class DailyChallengeCard extends ConsumerStatefulWidget {
  final VoidCallback? onComplete;

  const DailyChallengeCard({super.key, this.onComplete});

  @override
  ConsumerState<DailyChallengeCard> createState() => _DailyChallengeCardState();
}

class _DailyChallengeCardState extends ConsumerState<DailyChallengeCard> {
  Timer? _countdownTimer;
  bool _playedUnlockCue = false;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String _formatRemaining(Duration d, {required bool isArabic}) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    if (isArabic) {
      if (hours > 0 && mins > 0) return 'متبقي $hours س $mins د';
      if (hours > 0) return 'متبقي $hours ساعات';
      return 'متبقي $mins دقيقة';
    }
    if (hours > 0 && mins > 0) return '${hours}h ${mins}m left';
    if (hours > 0) return '${hours}h left';
    return '${mins}m left';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);
    final isArabic = ref.watch(languageProvider).language == AppLanguage.arabic;
    final s = ref.watch(stringsProvider);
    final auth = ref.watch(authProvider);
    final challengeState = ref.watch(dailyChallengeProvider);
    final gamification = ref.watch(monthlyGamificationProvider);

    if (challengeState.challenge == null) {
      return const SizedBox.shrink();
    }

    final challenge = challengeState.challenge!;
    final todayLog = gamification.todayLog;
    final now = DateTime.now();

    final isCompleted =
        (todayLog?.isCompleted ?? false) || challenge.isCompleted;
    if (isCompleted) {
      return _CompletedChallengeCard(
        isDark: isDark,
        isArabic: isArabic,
        completedThisMonth: gamification.summary.currentMonthCompleted,
        totalMonthDays: gamification.summary.currentMonthTotalDays,
        onOpenCabinet: () => context.push(AppRoutes.badges),
      );
    }

    final isStarted = todayLog?.isStarted ?? false;
    final isExpired = todayLog?.isExpiredAt(now) ?? false;
    final isReady = todayLog?.isReadyToCompleteAt(now) ?? false;
    final progress = todayLog?.unlockProgress(now) ?? 0.0;
    final remaining = todayLog?.remainingToUnlock(now) ?? Duration.zero;

    if (isReady && !_playedUnlockCue) {
      _playedUnlockCue = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(sanadSoundServiceProvider).play(SanadSoundCue.unlock);
        }
      });
    }

    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderColor: isReady
            ? tokens.tealPrimary.withValues(alpha: 0.7)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                _ProgressIconRing(
                  progress: isStarted ? progress : 0.0,
                  accentColor: isReady ? tokens.tealPrimary : challenge.color,
                  icon: challenge.icon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.dailyChallenge,
                        style: AppTypography.caption.copyWith(
                          color: tokens.tealPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        challenge.localizedTitle(context),
                        style: AppTypography.labelLarge.copyWith(
                          color: primaryText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                // Badge cabinet shortcut pill
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                    context.push(AppRoutes.badges);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.tealPrimary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${gamification.summary.currentMonthCompleted}/${gamification.summary.currentMonthTotalDays}',
                      style: AppTypography.caption.copyWith(
                        color: tokens.tealDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            Text(
              challenge.localizedDescription(context),
              style: AppTypography.bodySmall.copyWith(
                color: secondaryText,
                height: 1.45,
              ),
            ),

            if (isStarted && !isReady && !isExpired) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: tokens.tealPrimary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.hourglass_bottom_rounded,
                      size: 18,
                      color: tokens.tealPrimary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'يُفعّل زر "تم الإنجاز" بعد مرور 10 ساعات من بدء التحدي (${_formatRemaining(remaining, isArabic: true)})'
                            : 'Completion unlocks 10 hours after starting (${_formatRemaining(remaining, isArabic: false)})',
                        style: AppTypography.caption.copyWith(
                          color: primaryText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (gamification.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                gamification.errorMessage!,
                style: AppTypography.caption.copyWith(color: AppColors.error),
              ),
            ],

            const SizedBox(height: 14),

            // Primary Action Row
            Row(
              children: [
                Expanded(
                  child: _buildPrimaryButton(
                    context: context,
                    isArabic: isArabic,
                    isGuest: auth.user == null || auth.user!.isGuest,
                    isStarted: isStarted && !isExpired,
                    isReady: isReady,
                    isBusy: gamification.isBusy || challengeState.isLoading,
                    accentColor: tokens.tealPrimary,
                    challengeId: challenge.id,
                    todayDateId: todayLog?.dateId,
                  ),
                ),
                if (!isStarted || isExpired) ...[
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: () {
                      ref
                          .read(sanadSoundServiceProvider)
                          .play(SanadSoundCue.tap);
                      ref.read(dailyChallengeProvider.notifier).skipChallenge();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: secondaryText,
                      side: BorderSide(color: tokens.glassBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(s.skipChallenge),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required BuildContext context,
    required bool isArabic,
    required bool isGuest,
    required bool isStarted,
    required bool isReady,
    required bool isBusy,
    required Color accentColor,
    required String challengeId,
    required String? todayDateId,
  }) {
    if (!isStarted) {
      return FilledButton.icon(
        onPressed: isBusy
            ? null
            : () async {
                ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                if (isGuest) {
                  context.push(AppRoutes.login);
                  return;
                }
                await ref
                    .read(monthlyGamificationProvider.notifier)
                    .startTodayChallenge(challengeId);
              },
        style: FilledButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: isBusy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.play_arrow_rounded, size: 20),
        label: Text(
          isArabic ? 'بدء التحدي' : 'Start Challenge',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }

    // Started: locked until 10h elapses
    return FilledButton.icon(
      onPressed: (!isReady || isBusy)
          ? null
          : () async {
              final ok = await ref
                  .read(monthlyGamificationProvider.notifier)
                  .completeTodayChallenge(dateId: todayDateId);
              if (ok) {
                ref
                    .read(sanadSoundServiceProvider)
                    .play(SanadSoundCue.complete);
                // Keep legacy provider in sync for local session state.
                await ref
                    .read(dailyChallengeProvider.notifier)
                    .completeChallenge();
                widget.onComplete?.call();
              }
            },
      style: FilledButton.styleFrom(
        backgroundColor: isReady
            ? AppColors.success
            : accentColor.withValues(alpha: 0.35),
        foregroundColor: Colors.white,
        disabledBackgroundColor: accentColor.withValues(alpha: 0.22),
        disabledForegroundColor: Colors.white70,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: isBusy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Icon(
              isReady ? Icons.check_circle_rounded : Icons.lock_clock_rounded,
              size: 19,
            ),
      label: Text(
        isReady
            ? (isArabic ? 'تم الإنجاز' : 'Mark Completed')
            : (isArabic ? 'بانتظار مرور 10 ساعات' : 'Unlocks After 10 Hours'),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ProgressIconRing extends StatelessWidget {
  final double progress;
  final Color accentColor;
  final IconData icon;

  const _ProgressIconRing({
    required this.progress,
    required this.accentColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            strokeWidth: 3,
            backgroundColor: accentColor.withValues(alpha: 0.16),
            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
          ),
          Icon(icon, color: accentColor, size: 20),
        ],
      ),
    );
  }
}

class _CompletedChallengeCard extends StatelessWidget {
  final bool isDark;
  final bool isArabic;
  final int completedThisMonth;
  final int totalMonthDays;
  final VoidCallback onOpenCabinet;

  const _CompletedChallengeCard({
    required this.isDark,
    required this.isArabic,
    required this.completedThisMonth,
    required this.totalMonthDays,
    required this.onOpenCabinet,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);
    final secondaryText = isDark ? Colors.white70 : const Color(0xFF4F6B75);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderColor: AppColors.success.withValues(alpha: 0.45),
        onTap: onOpenCabinet,
        child: Row(
          children: [
            const SanadAnimatedCheckmark(
              size: 40,
              color: AppColors.success,
              completed: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic
                        ? 'تم إنجاز تحدي اليوم بنجاح'
                        : 'Today\'s Challenge Completed',
                    style: AppTypography.labelLarge.copyWith(
                      color: primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isArabic
                        ? 'إنجاز الشهر: $completedThisMonth من $totalMonthDays — اضغط لعرض خزينة الأوسمة'
                        : 'Monthly progress: $completedThisMonth/$totalMonthDays — Tap for Badge Cabinet',
                    style: AppTypography.caption.copyWith(color: secondaryText),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: tokens.tealPrimary),
          ],
        ),
      ),
    );
  }
}
