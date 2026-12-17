import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/language_provider.dart';
import '../models/signup_failure.dart';
import '../providers/admin_users_provider.dart';
import '../providers/signup_failures_provider.dart';

/// Admin view: who is stuck during signup and why.
///
/// Two sections:
///   1. Hard failures — writes to users/{uid} that errored out client-side.
///      Captured in the `signup_failures` Firestore collection by
///      [_writeUserDocSafe] in auth_provider.dart.
///   2. Incomplete profiles — users who got past auth but never finished the
///      profile completion screen (has_complete_profile == false).
class AdminSignupHealthScreen extends ConsumerStatefulWidget {
  const AdminSignupHealthScreen({super.key});

  @override
  ConsumerState<AdminSignupHealthScreen> createState() =>
      _AdminSignupHealthScreenState();
}

class _AdminSignupHealthScreenState
    extends ConsumerState<AdminSignupHealthScreen> {
  bool _sendingReminders = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(signupFailuresProvider.notifier).load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(signupFailuresProvider);
    final isAr = ref.watch(languageProvider).language == AppLanguage.arabic;
    final theme = Theme.of(context);
    final unresponsiveCount =
        state.incompleteProfiles.where((f) => f.hasNoResponseAlert).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'صحة التسجيل والملفات غير المكتملة' : 'Signup Health'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: isAr ? 'تحديث' : 'Reload',
            onPressed: state.isLoading
                ? null
                : () => ref.read(signupFailuresProvider.notifier).load(),
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
              ? _ErrorView(error: state.error!, onRetry: () {
                  ref.read(signupFailuresProvider.notifier).load();
                })
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.read(signupFailuresProvider.notifier).load(),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _SummaryRow(
                        failureCount: state.failures.length,
                        incompleteCount: state.incompleteProfiles.length,
                      ),
                      const SizedBox(height: 16),
                      _BackfillCard(
                        onDryRun: () => _runBackfill(context, dryRun: true),
                        onApply: () => _runBackfill(context, dryRun: false),
                      ),
                      const SizedBox(height: 16),
                      _RecheckCard(
                        onDryRun: () => _runRecheck(context, dryRun: true),
                        onApply: () => _runRecheck(context, dryRun: false),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Hard failures (${state.failures.length})',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Users whose profile write errored out. The reason is captured below.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (state.failures.isEmpty)
                        const _EmptyHint(
                            text: 'No active failures. New ones will appear here automatically.'),
                      ...state.failures.map((f) => _FailureTile(
                            failure: f,
                            onResolve: () => ref
                                .read(signupFailuresProvider.notifier)
                                .markResolved(f.uid),
                            onDismiss: () => ref
                                .read(signupFailuresProvider.notifier)
                                .dismiss(f.uid),
                          )),
                      const SizedBox(height: 32),
                      Text(
                        isAr
                            ? 'الملفات غير المكتملة (${state.incompleteProfiles.length})'
                            : 'Incomplete profiles (${state.incompleteProfiles.length})',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'المستخدمون الذين سجّلوا حساباً ولم يستكملوا بيانات الملف الشخصي.'
                            : 'Users authenticated but never finished profile completion.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (unresponsiveCount > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.colorScheme.error.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: theme.colorScheme.error,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isAr
                                      ? 'تنبيه: يوجد $unresponsiveCount مستخدم(ين) تم إرسال التذكير لهم ٤ مرات أو أكثر دون استجابة — يُفضّل التواصل الهاتفي المباشر أو مراجعة ملفهم.'
                                      : 'Alert: $unresponsiveCount user(s) received 4+ reminders with no response — follow up directly.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton.icon(
                          icon: _sendingReminders
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.notifications_active_outlined,
                                  size: 18),
                          label: Text(
                            isAr
                                ? 'إرسال تذكير إكمال الملف الآن'
                                : 'Send profile reminder now',
                          ),
                          onPressed: _sendingReminders
                              ? null
                              : () => _sendIncompleteReminders(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'يرسل تذكيراً فورياً للملفات الناقصة وفق ضوابط النظام، ويتم تتبّع عدد مرات الإرسال لكل مستخدم وتنبيهك عند بلوغ ٤ مرات دون استجابة.'
                            : 'On-demand push to incomplete-profile users. Reminder attempts are tracked per user with an alert after 4 reminders without response.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (state.incompleteProfiles.isEmpty)
                        _EmptyHint(
                          text: isAr
                              ? 'لا توجد ملفات غير مكتملة حالياً.'
                              : 'No incomplete profiles right now.',
                        )
                      else
                        _IncompleteProfilesTable(
                          profiles: state.incompleteProfiles,
                          isAr: isAr,
                          onOpenProfile: (uid) =>
                              context.push('/admin/users/$uid'),
                        ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
    );
  }

  Future<void> _runBackfill(BuildContext context,
      {required bool dryRun}) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
      content: Text(dryRun ? 'Running dry-run...' : 'Applying backfill...'),
      duration: const Duration(seconds: 30),
    ));
    try {
      final stats = await ref
          .read(signupFailuresProvider.notifier)
          .runBackfill(dryRun: dryRun);
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(dryRun ? 'Backfill dry-run result' : 'Backfill complete'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: stats.entries
                .map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${e.key}: ${e.value}'),
                    ))
                .toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text('Backfill failed: $e'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ));
    }
  }

  Future<void> _runRecheck(BuildContext context,
      {required bool dryRun}) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(
      content: Text(dryRun
          ? 'Rechecking profile flags (dry-run)...'
          : 'Applying profile flag recheck...'),
      duration: const Duration(seconds: 30),
    ));
    try {
      final stats = await ref
          .read(signupFailuresProvider.notifier)
          .recheckProfiles(dryRun: dryRun);
      messenger.hideCurrentSnackBar();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(dryRun
              ? 'Profile flag recheck (dry-run)'
              : 'Profile flag recheck complete'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: stats.entries
                .where((e) => e.key != 'changesList')
                .map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${e.key}: ${e.value}'),
                    ))
                .toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text('Recheck failed: $e'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ));
    }
  }

  Future<void> _sendIncompleteReminders(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sendingReminders = true);
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('sendIncompleteProfileRemindersNow');
      final result = await callable.call();
      final data = Map<String, dynamic>.from(result.data as Map);
      final nudged = data['nudged'] ?? 0;
      final scanned = data['scanned'] ?? 0;
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text(
          nudged == 0
              ? 'No eligible users to nudge (all recently reminded or outside the window). Scanned $scanned.'
              : 'Sent reminder to $nudged user(s) — scanned $scanned.',
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
      ));
    } on FirebaseFunctionsException catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text('Failed: ${e.message ?? e.code}'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ));
    } catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text('Failed: $e'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ));
    } finally {
      if (mounted) setState(() => _sendingReminders = false);
    }
  }
}

class _BackfillCard extends StatelessWidget {
  final VoidCallback onDryRun;
  final VoidCallback onApply;
  const _BackfillCard({required this.onDryRun, required this.onApply});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud_sync, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Reconcile Auth ↔ Firestore',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Finds Firebase Auth users without a Firestore profile and seeds '
              'the missing docs from Auth metadata. Safe to re-run.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.search),
                  label: const Text('Dry run'),
                  onPressed: onDryRun,
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run backfill'),
                  onPressed: onApply,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Card for recheckProfiles — strict re-evaluation of has_complete_profile
/// against the full mandatory field set. Flips wrong true flags (legacy
/// name+phone rule) back to false so those users are gated into the wizard.
class _RecheckCard extends StatelessWidget {
  final VoidCallback onDryRun;
  final VoidCallback onApply;
  const _RecheckCard({required this.onDryRun, required this.onApply});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.rule, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Recheck profile completeness flags',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Re-evaluates has_complete_profile for every user against the '
              'full mandatory set (name, phone/WhatsApp, gender, DOB, avatar, '
              'goals, relationship status, preferred therapist gender). Users '
              'flagged complete under the old name+phone rule are flipped back '
              'and will be routed to the completion wizard on next open.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.search),
                  label: const Text('Dry run'),
                  onPressed: onDryRun,
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Apply recheck'),
                  onPressed: onApply,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final int failureCount;
  final int incompleteCount;
  const _SummaryRow({
    required this.failureCount,
    required this.incompleteCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: _SummaryCard(
            label: 'Hard failures',
            value: failureCount.toString(),
            color: failureCount > 0
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
            icon: Icons.error_outline,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SummaryCard(
            label: 'Incomplete profiles',
            value: incompleteCount.toString(),
            color: theme.colorScheme.tertiary,
            icon: Icons.hourglass_empty,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _FailureTile extends StatelessWidget {
  final SignupFailure failure;
  final VoidCallback? onResolve;
  final VoidCallback? onDismiss;

  const _FailureTile({
    required this.failure,
    this.onResolve,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final whenText = failure.attemptedAt != null
        ? DateFormat('MMM d, HH:mm').format(failure.attemptedAt!)
        : '—';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    failure.uid,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  whenText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _Pill(text: failure.stageLabel, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                if (failure.errorCode != null)
                  _Pill(
                    text: failure.errorCode!,
                    color: theme.colorScheme.error,
                  ),
                if (failure.platform != null) ...[
                  const SizedBox(width: 6),
                  _Pill(
                    text: failure.platform!,
                    color: theme.colorScheme.tertiary,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              failure.error,
              style: theme.textTheme.bodySmall,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
            if (failure.attemptedFields.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Fields attempted: ${failure.attemptedFields.join(', ')}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            // Partial profile captured by autosave (incomplete-profile rows).
            if (failure.displayName != null ||
                failure.email != null ||
                failure.phone != null ||
                failure.completionPercent != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      failure.displayName ?? '(no name yet)',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (failure.completionPercent != null)
                    _Pill(
                      text: '${failure.completionPercent}% complete',
                      color: failure.completionPercent! >= 70
                          ? Colors.green
                          : (failure.completionPercent! >= 30
                              ? Colors.orange
                              : theme.colorScheme.error),
                    ),
                ],
              ),
              if (failure.email != null)
                _InfoLine(icon: Icons.email_outlined, text: failure.email!),
              if (failure.phone != null)
                _InfoLine(icon: Icons.phone_outlined, text: failure.phone!),
              if (failure.gender != null)
                _InfoLine(icon: Icons.wc_outlined, text: failure.gender!),
              if (failure.missingFields.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Missing: ${failure.missingFields.join(', ')}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
            if (onResolve != null || onDismiss != null) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: onDismiss,
                    child: const Text('Dismiss'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: onResolve,
                    child: const Text('Mark resolved'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;
  const _EmptyHint({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(error, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

/// Structured table for Incomplete Profiles exposing explicit Phone Number,
/// Reminder Send Count, and a prominent 4+ no-response alert per user.
class _IncompleteProfilesTable extends StatelessWidget {
  final List<SignupFailure> profiles;
  final bool isAr;
  final ValueChanged<String> onOpenProfile;

  const _IncompleteProfilesTable({
    required this.profiles,
    required this.isAr,
    required this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20,
          columns: [
            DataColumn(
              label: Text(
                isAr ? 'المستخدم' : 'User',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            DataColumn(
              label: Text(
                isAr ? 'رقم الهاتف' : 'Phone Number',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            DataColumn(
              label: Text(
                isAr ? 'عدد مرات الإرسال' : 'Reminders Sent',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            DataColumn(
              label: Text(
                isAr ? 'نسبة الإكمال' : 'Completion',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            DataColumn(
              label: Text(
                isAr ? 'التنبيه / الحالة' : 'Alert / Status',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            DataColumn(
              label: Text(
                isAr ? 'إجراء' : 'Action',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
          rows: profiles.map((f) {
            final phoneText =
                (f.phone != null && f.phone!.trim().isNotEmpty) ? f.phone! : '—';
            final lastSent = f.lastReminderSentAt != null
                ? DateFormat('MM/dd HH:mm').format(f.lastReminderSentAt!)
                : null;
            final pct = f.completionPercent ?? 0;

            return DataRow(
              color: f.hasNoResponseAlert
                  ? WidgetStatePropertyAll(
                      theme.colorScheme.error.withValues(alpha: 0.06),
                    )
                  : null,
              cells: [
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        f.displayName ??
                            (isAr ? 'مستخدم بدون اسم' : '(No name yet)'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (f.email != null)
                        Text(
                          f.email!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        phoneText,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                      if (phoneText != '—')
                        IconButton(
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          tooltip: isAr ? 'نسخ الرقم' : 'Copy phone',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: phoneText));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAr ? 'تم نسخ رقم الهاتف' : 'Phone copied',
                                ),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Pill(
                        text: isAr
                            ? '${f.reminderCount} مرات'
                            : '${f.reminderCount}x',
                        color: f.hasNoResponseAlert
                            ? theme.colorScheme.error
                            : (f.reminderCount > 0
                                ? Colors.orange
                                : theme.colorScheme.primary),
                      ),
                      if (lastSent != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            lastSent,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  _Pill(
                    text: '$pct%',
                    color: pct >= 70
                        ? Colors.green
                        : (pct >= 30 ? Colors.orange : theme.colorScheme.error),
                  ),
                ),
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        f.missingFields.isEmpty
                            ? (isAr ? 'ناقص' : 'Incomplete')
                            : (isAr
                                ? 'ناقص: ${f.missingFields.map((k) => localizedMissingProfileField(k, true)).join('، ')}'
                                : 'Missing: ${f.missingFields.map((k) => localizedMissingProfileField(k, false)).join(', ')}'),
                        style: theme.textTheme.bodySmall,
                      ),
                      if (f.hasNoResponseAlert)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: _Pill(
                            text: isAr
                                ? 'تنبيه: ٤+ مرات دون استجابة'
                                : 'Alert: 4+ no response',
                            color: theme.colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  TextButton.icon(
                    onPressed: () => onOpenProfile(f.uid),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(isAr ? 'فتح الملف' : 'Open'),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
