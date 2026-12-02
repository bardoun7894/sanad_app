import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/journal_lock_provider.dart';
import 'journal_home_screen.dart';
import 'journal_lock_screen.dart';

/// Entry point for /journal. Shows the lock screen when a PIN is set and the
/// session is locked; otherwise the journal home.
///
/// Observes app lifecycle so an unlocked journal re-locks immediately whenever
/// the app is backgrounded (`paused` or `hidden`), while leaving `inactive`
/// untouched so system biometric sheets don't interrupt unlocking.
class JournalGate extends ConsumerStatefulWidget {
  const JournalGate({super.key});

  @override
  ConsumerState<JournalGate> createState() => _JournalGateState();
}

class _JournalGateState extends ConsumerState<JournalGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(journalLockProvider.notifier).lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(journalLockProvider);
    if (lock.isLocked) {
      return const JournalLockScreen();
    }
    return const JournalHomeScreen();
  }
}
