import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/services/sanad_sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/sanad_motion.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../routes/app_routes.dart';
import '../../auth/providers/auth_provider.dart';
import '../../engagement/models/challenge.dart';
import '../../engagement/providers/challenge_provider.dart';
import '../../gamification/models/challenge_lock.dart';
import '../../gamification/providers/monthly_gamification_provider.dart';
import '../../gamification/widgets/coin_reward_dialog.dart';
import '../../gamification/widgets/flying_coin_overlay.dart';
import 'daily_challenge_polish.dart';
import 'daily_challenge_subwidgets.dart';
import 'home_card_motion.dart';

/// Soft-Glass Daily Challenge Card with server-verified 10-hour completion lock,
/// optional My Journal deep-link verification, honest self-confirmation, and
/// Sanad Gold Coin flight-to-wallet reward celebration.
class DailyChallengeCard extends ConsumerStatefulWidget {
  final VoidCallback? onComplete;
  final GlobalKey? walletTargetKey;

  const DailyChallengeCard({super.key, this.onComplete, this.walletTargetKey});

  @override
  ConsumerState<DailyChallengeCard> createState() => _DailyChallengeCardState();
}

class _DailyChallengeCardState extends ConsumerState<DailyChallengeCard> {
  final GlobalKey _completeButtonKey = GlobalKey();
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

    // Demo fallbacks have no dashboard doc, so the server keeps 10h for them.
    final lock = ChallengeLock.fromMinutes(
      challenge.id.startsWith('demo_') ? null : challenge.durationMinutes,
    );
    final lockAr = ChallengeLock.label(lock, isArabic: true);
    final lockEn = ChallengeLock.label(lock, isArabic: false);
    final todayLog = gamification.todayLog?.withLock(lock);
    final now = DateTime.now();

    final isCompleted =
        (todayLog?.isCompleted ?? false) || challenge.isCompleted;
    final reduceMotion = SanadMotion.reduceMotion(context);

    Widget cardBody;
    if (isCompleted) {
      cardBody = CompletedDailyChallengeCard(
        key: const ValueKey('challenge_completed'),
        isDark: isDark,
        isArabic: isArabic,
        completedThisMonth: gamification.summary.currentMonthCompleted,
        totalMonthDays: gamification.summary.currentMonthTotalDays,
        goldCoins: gamification.summary.goldCoins,
        onOpenCabinet: () => context.push(AppRoutes.badges),
        onOpenWallet: () => context.push(AppRoutes.wallet),
      );
      return AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : SanadMotion.standard,
        switchInCurve: SanadMotion.calmOut,
        child: cardBody,
      );
    }

    if (challengeState.isSkipped) {
      cardBody = SkippedDailyChallengeCard(
        key: const ValueKey('challenge_skipped'),
        isDark: isDark,
        isArabic: isArabic,
        onRestore: () {
          ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
          ref.read(dailyChallengeProvider.notifier).restoreSkippedChallenge();
        },
      );
      return AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : SanadMotion.standard,
        switchInCurve: SanadMotion.calmOut,
        child: cardBody,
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
    final description = ChallengeDescription.parse(
      challenge.localizedDescription(context),
    );

    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : SanadMotion.standard,
      switchInCurve: SanadMotion.calmOut,
      child: Padding(
        key: ValueKey('challenge_active_${challenge.id}_$isActive'),
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingXl),
        child: HomeEntrance(
          delay: const Duration(milliseconds: 120),
          child: ChallengeWarmSurface(
            isDark: isDark,
            highlight: isReady,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChallengeHero(
                  progress: isActive ? progress : 0.0,
                  accentColor: isReady ? tokens.tealPrimary : challenge.color,
                  icon: challenge.icon,
                  eyebrow: s.dailyChallenge,
                  title: challenge.localizedTitle(context),
                  subtitle: description.dayLine,
                  completed: gamification.summary.currentMonthCompleted,
                  total: gamification.summary.currentMonthTotalDays,
                  isDark: isDark,
                  isArabic: isArabic,
                  onOpenBadges: () {
                    ref.read(sanadSoundServiceProvider).play(SanadSoundCue.tap);
                    context.push(AppRoutes.badges);
                  },
                ),

                const SizedBox(height: 14),
                ChallengeDescriptionView(
                  description: description,
                  isDark: isDark,
                ),

                // Journal deep-link step when this challenge involves writing in My Journal
                if (isActive && requiresJournal) ...[
                  const SizedBox(height: 12),
                  DailyChallengeJournalGate(
                    isArabic: isArabic,
                    isDark: isDark,
                    hasVisited: hasVisitedJournal,
                    onOpenJournal: () {
                      ref
                          .read(sanadSoundServiceProvider)
                          .play(SanadSoundCue.tap);
                      ref
                          .read(monthlyGamificationProvider.notifier)
                          .recordJournalVisit(challenge.id);
                      context.push(AppRoutes.journal);
                    },
                  ),
                ],

                if (isActive && !isReady) ...[
                  const SizedBox(height: 12),
                  DailyChallengeLockBanner(
                    text: isArabic
                        ? 'يُفعّل زر "تم الإنجاز" بعد مرور $lockAr من بدء التحدي (${_formatRemaining(remaining, isArabic: true)})'
                        : 'Completion unlocks $lockEn after starting (${_formatRemaining(remaining, isArabic: false)})',
                    primaryText: primaryText,
                  ),
                ],

                // Honest self-confirmation checkbox once timer & journal gate are satisfied
                if (isActive && isReady && journalGateSatisfied) ...[
                  const SizedBox(height: 12),
                  DailyChallengeConfirmTile(
                    value: _selfConfirmed,
                    isArabic: isArabic,
                    primaryText: primaryText,
                    onChanged: (v) {
                      ref
                          .read(sanadSoundServiceProvider)
                          .play(SanadSoundCue.tap);
                      setState(() => _selfConfirmed = v);
                    },
                  ),
                ],

                if (friendlyError != null) ...[
                  const SizedBox(height: 10),
                  DailyChallengeNoticeBanner(
                    message: friendlyError,
                    isDark: isDark,
                  ),
                ],

                const SizedBox(height: 14),

                // Primary Action Row (Plainthing Dayree / freud v2 Espresso Pill CTA)
                Row(
                  children: [
                    Expanded(
                      child: _buildPrimaryButton(
                        context: context,
                        isDark: isDark,
                        isArabic: isArabic,
                        isGuest: user == null || user.isGuest,
                        isStarted: isActive,
                        isReady: isReady,
                        journalGateSatisfied: journalGateSatisfied,
                        hasVisitedJournal: hasVisitedJournal,
                        isBusy: gamification.isBusy || challengeState.isLoading,
                        accentColor: isDark
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF1E1914),
                        challengeId: challenge.id,
                        todayDateId: todayLog?.dateId,
                        lockLabel: isArabic ? lockAr : lockEn,
                        currentCoins: gamification.summary.goldCoins,
                        completedThisMonth:
                            gamification.summary.currentMonthCompleted,
                        totalMonthDays:
                            gamification.summary.currentMonthTotalDays,
                      ),
                    ),
                    if (!isActive) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () {
                          ref
                              .read(sanadSoundServiceProvider)
                              .play(SanadSoundCue.tap);
                          ref
                              .read(dailyChallengeProvider.notifier)
                              .skipChallenge();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFFD6C7AE)
                              : const Color(0xFF5D4930),
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.white.withValues(alpha: 0.72),
                          side: BorderSide(
                            color: isDark
                                ? Colors.white24
                                : const Color(0xFFDEC495),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          s.skipChallenge,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required BuildContext context,
    required bool isDark,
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
    required String lockLabel,
    required int currentCoins,
    required int completedThisMonth,
    required int totalMonthDays,
  }) {
    if (!isStarted) {
      final fg = isDark ? const Color(0xFF1A140C) : const Color(0xFFFFFDF9);
      final badgeBg = isDark
          ? const Color(0xFF1E1914)
          : const Color(0xFFE59A24);
      final badgeIcon = isDark
          ? const Color(0xFFFCD34D)
          : const Color(0xFF1E1914);

      return FilledButton(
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
          foregroundColor: fg,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isBusy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fg,
                ),
              )
            else
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: badgeBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 17,
                  color: badgeIcon,
                ),
              ),
            const SizedBox(width: 9),
            Text(
              isArabic ? 'بدء التحدي' : 'Start Challenge',
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    final canComplete =
        isReady && journalGateSatisfied && _selfConfirmed && !isBusy;

    final String buttonLabel;
    if (!isReady) {
      buttonLabel = isArabic
          ? 'بانتظار مرور $lockLabel'
          : 'Unlocks after $lockLabel';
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
      key: _completeButtonKey,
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

              ref.read(sanadSoundServiceProvider).play(SanadSoundCue.complete);
              // Keep legacy provider in sync for local session state.
              await ref
                  .read(dailyChallengeProvider.notifier)
                  .completeChallenge();
              widget.onComplete?.call();

              if (!context.mounted) return;

              // Fly 3D metallic gold coins from the challenge button into the
              // header Wallet icon, triggering its catch bounce & chime.
              await launchFlyingGoldCoin(
                context: context,
                sourceKey: _completeButtonKey,
                targetKey: widget.walletTargetKey,
                coinCount: 3,
                onLand: () {
                  if (!mounted) return;
                  ref.read(walletCoinLandSignalProvider.notifier).state++;
                  ref
                      .read(sanadSoundServiceProvider)
                      .play(SanadSoundCue.celebrate);
                },
              );

              if (!context.mounted) return;
              await Future<void>.delayed(const Duration(milliseconds: 220));
              if (!context.mounted) return;

              final latestSummary = ref
                  .read(monthlyGamificationProvider)
                  .summary;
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
