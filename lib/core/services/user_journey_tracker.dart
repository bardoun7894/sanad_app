import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';

/// Maps an app route path (or synthetic tab route) to a canonical user-journey
/// section key tracked in `user_journey_events`.
///
/// Returns `null` for admin, therapist-portal, auth, splash, and system gates
/// so analytics strictly measure end-user app engagement.
String? mapRouteToJourneySection(String rawPath) {
  final path = rawPath.split('?').first.trim();
  if (path.isEmpty) return null;

  // Exclude non-patient / system routes.
  if (path.startsWith('/admin') ||
      path.startsWith('/therapist/') ||
      path.startsWith('/auth') ||
      path == '/splash' ||
      path == '/maintenance' ||
      path == '/force-update' ||
      path == '/otp-verification') {
    return null;
  }

  if (path == '/' || path == '/home') return 'home';
  if (path.startsWith('/mood-tracker')) return 'mood';
  if (path.startsWith('/badges') || path.startsWith('/wallet')) {
    return 'challenges';
  }
  if (path.startsWith('/psychological-tests')) return 'tests';
  if (path.startsWith('/chat/support')) return 'support';
  if (path.startsWith('/chat/therapist')) return 'therapistChat';
  if (path.startsWith('/chat')) return 'aiChat';
  if (path.startsWith('/bookings') || path.startsWith('/call-history')) {
    return 'bookings';
  }
  if (path.startsWith('/therapists') ||
      path.startsWith('/therapist-profile') ||
      path.startsWith('/therapy-selection')) {
    return 'therapists';
  }
  if (path.startsWith('/community')) return 'community';
  if (path.startsWith('/reels')) return 'reels';
  if (path.startsWith('/journal')) return 'journal';
  if (path.startsWith('/content') ||
      path.startsWith('/blog') ||
      path.startsWith('/podcast') ||
      path.startsWith('/sanad-tube') ||
      path.startsWith('/sanad-podcast') ||
      path.startsWith('/exercises') ||
      path.startsWith('/insights')) {
    return 'content';
  }
  if (path.startsWith('/subscription') ||
      path.startsWith('/payment') ||
      path.startsWith('/google-pay') ||
      path.startsWith('/paypal') ||
      path.startsWith('/card-payment') ||
      path.startsWith('/freemius') ||
      path.startsWith('/bank-transfer') ||
      path.startsWith('/receipt-upload')) {
    return 'subscription';
  }
  if (path.startsWith('/profile') ||
      path.startsWith('/notifications') ||
      path.startsWith('/more') ||
      path.startsWith('/faqs') ||
      path.startsWith('/about-sanad') ||
      path.startsWith('/privacy-policy') ||
      path.startsWith('/terms-of-service') ||
      path.startsWith('/know-your-rights')) {
    return 'profile';
  }

  return null;
}

/// Maps MainScaffold bottom-navigation tab index to a canonical section key.
String mapMainTabIndexToJourneySection(int index) {
  switch (index) {
    case 0:
      return 'home';
    case 1:
      return 'therapists';
    case 2:
      return 'aiChat';
    case 3:
      return 'community';
    case 4:
      return 'profile';
    default:
      return 'home';
  }
}

/// Tracks which section of the app an authenticated user visits and how long
/// they spend there, writing lightweight dwell-time documents to
/// `user_journey_events`.
///
/// Designed to be completely fail-silent: telemetry errors are swallowed so
/// user experience is never affected.
class UserJourneyTracker with WidgetsBindingObserver {
  UserJourneyTracker._();

  static final UserJourneyTracker instance = UserJourneyTracker._();

  static const int _minDwellSeconds = 2;
  static const int _maxDwellSeconds = 3600;
  static const Duration _riyadhOffset = Duration(hours: 3);

  bool _started = false;
  String? _currentSection;
  DateTime? _enteredAtUtc;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void stop() {
    if (!_started) return;
    _flushCurrentSection();
    WidgetsBinding.instance.removeObserver(this);
    _started = false;
  }

  /// Called whenever the router location changes.
  void onRouteChanged(String path) {
    final section = mapRouteToJourneySection(path);
    _transitionTo(section);
  }

  /// Called when the user switches bottom tabs inside [MainScaffold].
  void onMainTabChanged(int index) {
    _transitionTo(mapMainTabIndexToJourneySection(index));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _flushCurrentSection();
    } else if (state == AppLifecycleState.resumed) {
      if (_currentSection != null && _enteredAtUtc == null) {
        _enteredAtUtc = DateTime.now().toUtc();
      }
    }
  }

  void _transitionTo(String? nextSection) {
    if (nextSection == _currentSection) {
      // Ensure timer is running if resumed.
      if (_currentSection != null && _enteredAtUtc == null) {
        _enteredAtUtc = DateTime.now().toUtc();
      }
      return;
    }

    _flushCurrentSection();
    _currentSection = nextSection;
    _enteredAtUtc = nextSection != null ? DateTime.now().toUtc() : null;
  }

  void _flushCurrentSection() {
    final section = _currentSection;
    final enteredAt = _enteredAtUtc;
    _enteredAtUtc = null;

    if (section == null || enteredAt == null) return;

    final nowUtc = DateTime.now().toUtc();
    final elapsedSeconds = nowUtc.difference(enteredAt).inSeconds;
    if (elapsedSeconds < _minDwellSeconds) return;

    final clampedSeconds = elapsedSeconds.clamp(
      _minDwellSeconds,
      _maxDwellSeconds,
    );

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final riyadhTime = enteredAt.add(_riyadhOffset);
    // DateTime.weekday is 1=Mon..7=Sun; convert to JS getUTCDay() 0=Sun..6=Sat.
    final weekdayRiyadh = riyadhTime.weekday % 7;

    final payload = <String, dynamic>{
      'uid': user.uid,
      'section': section,
      'duration_seconds': clampedSeconds,
      'entered_at': Timestamp.fromDate(enteredAt),
      'hour_riyadh': riyadhTime.hour,
      'weekday_riyadh': weekdayRiyadh,
      'platform': _currentPlatformKey(),
    };

    // Fire-and-forget; never block UI or surface errors to users.
    FirebaseFirestore.instance
        .collection('user_journey_events')
        .add(payload)
        .catchError((Object _) => null as dynamic);
  }

  String _currentPlatformKey() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      default:
        return 'other';
    }
  }
}
