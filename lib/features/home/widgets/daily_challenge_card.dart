import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import '../../gamification/widgets/coin_reward_dialog.dart';

const String _kGoldCoinAsset = 'assets/icons/soft_glass/sanad_gold_coin.svg';
const String _kJournalIconAsset = 'assets/icons/soft_glass/header_journal.svg';

/// Soft-Glass Daily Challenge Card with server-verified 10-hour completion lock,
/// optional My Journal deep-link verification, honest self-confirmation, and
/// Sanad Gold Coin reward celebration.
class DailyChallengeCard extends ConsumerStatefulWidget {
  final VoidCallback? onComplete;

  const DailyChallengeCard({super.key, this.onComplete});

  @override
  ConsumerState<DailyChallengeCard> createState() => _DailyChallengeCardState();
}

class _DailyChallengeCardState extends ConsumerState<DailyChallengeCard> {
  Timer? _countdownTimer;
  bool _playedUnlockCue = false;
  bool _selfConfirmed = false;
  String? _confirmedForChallengeId;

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
    final user = ref.watch(currentUserProvider);
    final challengeState = ref.watch(dailyChallengeProvider);
    final gamification = ref.watch(monthlyGamificationProvider);

    if (challengeState.challenge == null) {
      return const SizedBox.shrink();
    }

    final challenge = challengeState.challenge!;
    if (_confirmedForChallengeId != challenge.id) {
      _confirmedForChallengeId = challenge.id;
      _selfConfirmed = false;
    }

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
        goldCoins: gamification.summary.goldCoins,
        onOpenCabinet: () => context.push(AppRoutes.badges),
        onOpenWallet: () => context.push(AppRoutes.wallet),
      );
    }

    final isStarted = todayLog?.isStarted ?? false;
    final isExpired = todayLog?.isExpiredAt(now) ?? false;
    final isActive = isStarted && !isExpired;
    final isReady = todayLog?.isReadyToCompleteAt(now) ?? false;
    final progress = todayLog?.unlockProgress(now) ?? 0.0;
    final remaining = todayLog?.remainingToUnlock(now) ?? Duration.zero;
    final requiresJournal = challenge.requiresJournalVisit;
    final hasVisitedJournal = gamification.hasVisitedJournalFor(challenge.id);
    final journalGateSatisfied = !requiresJournal || hasVisitedJournal;
    final friendlyError = gamification.localizedError(isArabic: isArabic);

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
                  progress: isActive ? progress : 0.0,
                  accentColor: isReady ? tokens.tealPrimary : challenge.color,
                  icon: challenge.icon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            s.dailyChallenge,
                            style: AppTypography.caption.copyWith(
                              color: tokens.tealPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SvgPicture.asset(
                                  _kGoldCoinAsset,
                                  width: 13,
                                  height: 13,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '+1',
                                  style: AppTypography.caption.copyWith(
                                    color: const Color(0xFFB45309),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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

            // Journal deep-link step when this challenge involves writing in My Journal
            if (isActive && requiresJournal) ...[
              const SizedBox(height: 12),
              _JournalChallengeGate(
                isArabic: isArabic,
                isDark: isDark,
                hasVisited: hasVisitedJournal,
                onOpenJournal: () {
                  ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                  ref
                      .read(monthlyGamificationProvider.notifier)
                      .recordJournalVisit(challenge.id);
                  context.push(AppRoutes.journal);
                },
              ),
            ],

            if (isActive && !isReady) ...[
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

            // Honest self-confirmation checkbox once timer & journal gate are satisfied
            if (isActive && isReady && journalGateSatisfied) ...[
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                  setState(() => _selfConfirmed = !_selfConfirmed);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _selfConfirmed
                        ? AppColors.success.withValues(alpha: 0.11)
                        : tokens.tealPrimary.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _selfConfirmed
                          ? AppColors.success.withValues(alpha: 0.45)
                          : tokens.glassBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _selfConfirmed,
                        activeColor: AppColors.success,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) {
                          ref
                              .read(sanadSoundServiceProvider)
                              .play(SanadSoundCue.tap);
                          setState(() => _selfConfirmed = v ?? false);
                        },
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isArabic
                              ? 'أؤكد أنني أتممت تحدي اليوم بصدق'
                              : 'I confirm I truly completed today\'s challenge',
                          style: AppTypography.caption.copyWith(
                            color: primaryText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            if (friendlyError != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: Color(0xFFB45309),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        friendlyError,
                        style: AppTypography.caption.copyWith(
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFF92400E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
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
                    isGuest: user == null || user.isGuest,
                    isStarted: isActive,
                    isReady: isReady,
                    journalGateSatisfied: journalGateSatisfied,
                    hasVisitedJournal: hasVisitedJournal,
                    isBusy: gamification.isBusy || challengeState.isLoading,
                    accentColor: tokens.tealPrimary,
                    challengeId: challenge.id,
                    todayDateId: todayLog?.dateId,
                    currentCoins: gamification.summary.goldCoins,
                    completedThisMonth:
                        gamification.summary.currentMonthCompleted,
                    totalMonthDays: gamification.summary.currentMonthTotalDays,
                  ),
                ),
                if (!isActive) ...[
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
    required bool journalGateSatisfied,
    required bool hasVisitedJournal,
    required bool isBusy,
    required Color accentColor,
    required String challengeId,
    required String? todayDateId,
    required int currentCoins,
    required int completedThisMonth,
    required int totalMonthDays,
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

    final canComplete =
        isReady && journalGateSatisfied && _selfConfirmed && !isBusy;

    final String buttonLabel;
    if (!isReady) {
      buttonLabel = isArabic
          ? 'بانتظار مرور 10 ساعات'
          : 'Unlocks After 10 Hours';
    } else if (!journalGateSatisfied) {
      buttonLabel = isArabic
          ? 'افتح مذكرتي أولاً للإنجاز'
          : 'Visit My Journal First';
    } else if (!_selfConfirmed) {
      buttonLabel = isArabic
          ? 'أكّد الإنجاز أعلاه أولاً'
          : 'Confirm Above to Complete';
    } else {
      buttonLabel = isArabic
          ? 'تم الإنجاز (+1 عملة ذهبية)'
          : 'Mark Completed (+1 Coin)';
    }

    return FilledButton.icon(
      onPressed: !canComplete
          ? null
          : () async {
              final ok = await ref
                  .read(monthlyGamificationProvider.notifier)
                  .completeTodayChallenge(
                    dateId: todayDateId,
                    selfConfirmed: _selfConfirmed,
                    journalVisited: hasVisitedJournal,
                  );
              if (!ok || !context.mounted) return;

              ref
                  .read(sanadSoundServiceProvider)
                  .play(SanadSoundCue.complete);
              // Keep legacy provider in sync for local session state.
              await ref
                  .read(dailyChallengeProvider.notifier)
                  .completeChallenge();
              widget.onComplete?.call();

              if (!context.mounted) return;
              final latestSummary =
                  ref.read(monthlyGamificationProvider).summary;
              final totalCoins = latestSummary.goldCoins > currentCoins
                  ? latestSummary.goldCoins
                  : currentCoins + 1;
              final nextCompleted =
                  latestSummary.currentMonthCompleted > completedThisMonth
                  ? latestSummary.currentMonthCompleted
                  : completedThisMonth + 1;

              await showCoinRewardDialog(
                context: context,
                isArabic: isArabic,
                coinsAwarded: 1,
                totalCoins: totalCoins,
                completedThisMonth: nextCompleted,
                totalMonthDays: totalMonthDays,
                onOpenWallet: () {
                  if (context.mounted) {
                    context.push(AppRoutes.wallet);
                  }
                },
              );
            },
      style: FilledButton.styleFrom(
        backgroundColor: canComplete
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
              canComplete
                  ? Icons.check_circle_rounded
                  : Icons.lock_clock_rounded,
              size: 19,
            ),
      label: Text(
        buttonLabel,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _JournalChallengeGate extends StatelessWidget {
  final bool isArabic;
  final bool isDark;
  final bool hasVisited;
  final VoidCallback onOpenJournal;

  const _JournalChallengeGate({
    required this.isArabic,
    required this.isDark,
    required this.hasVisited,
    required this.onOpenJournal,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SoftGlassTokens.of(context);
    final primaryText = isDark ? Colors.white : const Color(0xFF0F2933);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: hasVisited
            ? AppColors.success.withValues(alpha: 0.10)
            : tokens.tealPrimary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasVisited
              ? AppColors.success.withValues(alpha: 0.4)
              : tokens.tealPrimary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          SvgPicture.asset(_kJournalIconAsset, width: 26, height: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasVisited
                  ? (isArabic
                        ? 'تمت زيارة مذكرتي اليوم بنجاح'
                        : 'Visited My Journal today')
                  : (isArabic
                        ? 'هذا التحدي مرتبط بمذكرتي — افتحها للتدوين أولاً'
                        : 'Linked to My Journal — open it to write first'),
              style: AppTypography.caption.copyWith(
                color: primaryText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onOpenJournal,
            style: TextButton.styleFrom(
              foregroundColor: tokens.tealPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              hasVisited
                  ? (isArabic ? 'فتح' : 'Open')
                  : (isArabic ? 'افتح مذكرتي' : 'Open Journal'),
              style: AppTypography.caption.copyWith(
                color: tokens.tealPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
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
  final int goldCoins;
  final VoidCallback onOpenCabinet;
  final VoidCallback onOpenWallet;

  const _CompletedChallengeCard({
    required this.isDark,
    required this.isArabic,
    required this.completedThisMonth,
    required this.totalMonthDays,
    required this.goldCoins,
    required this.onOpenCabinet,
    required this.onOpenWallet,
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
                        ? 'تم إنجاز تحدي اليوم بنجاح (+1 عملة ذهبية)'
                        : 'Today\'s Challenge Completed (+1 Gold Coin)',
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
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onOpenWallet,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(_kGoldCoinAsset, width: 16, height: 16),
                    const SizedBox(width: 4),
                    Text(
                      '$goldCoins',
                      style: AppTypography.caption.copyWith(
                        color: const Color(0xFFB45309),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: tokens.tealPrimary),
          ],
        ),
      ),
    );
  }
}
