import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/signup_failure.dart';
import 'admin_provider.dart';

/// Canonical incomplete-profile filter matching `AdminUsersProvider` and
/// Cloud Functions (`isIncompleteProfileUser`): real registered user accounts
/// (non-demo, non-guest, non-admin, non-therapist) missing any of:
/// real name, phone number, or valid email address.
Future<List<SignupFailure>> fetchCanonicalIncompleteProfiles(
  FirebaseFirestore firestore,
) async {
  final snap = await firestore.collection('users').get();
  final list = <SignupFailure>[];
  for (final doc in snap.docs) {
    final data = doc.data();
    if (data['is_deleted'] == true || data['account_deleted'] == true) {
      continue;
    }
    if (isDemoUser(data) || isGuestUserData(data)) continue;
    final role = (data['role'] as String? ?? 'user').toLowerCase();
    if (role == 'admin' || role == 'therapist') continue;
    final row = SignupFailure.fromIncompleteUser(doc);
    if (row.missingFields.isNotEmpty) {
      list.add(row);
    }
  }
  list.sort((a, b) {
    final ta = a.attemptedAt;
    final tb = b.attemptedAt;
    if (ta == null && tb == null) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return tb.compareTo(ta);
  });
  return list;
}

class SignupFailuresState {
  final bool isLoading;
  final List<SignupFailure> failures;
  final List<SignupFailure> incompleteProfiles;
  final String? error;

  const SignupFailuresState({
    this.isLoading = false,
    this.failures = const [],
    this.incompleteProfiles = const [],
    this.error,
  });

  SignupFailuresState copyWith({
    bool? isLoading,
    List<SignupFailure>? failures,
    List<SignupFailure>? incompleteProfiles,
    String? error,
  }) =>
      SignupFailuresState(
        isLoading: isLoading ?? this.isLoading,
        failures: failures ?? this.failures,
        incompleteProfiles: incompleteProfiles ?? this.incompleteProfiles,
        error: error,
      );
}

class SignupFailuresNotifier extends StateNotifier<SignupFailuresState> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  SignupFailuresNotifier() : super(const SignupFailuresState());

  /// Load both: hard failures (signup_failures collection) and "stuck"
  /// users (have an auth doc but never finished profile completion).
  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final failuresSnap = await _firestore
          .collection('signup_failures')
          .where('resolved', isEqualTo: false)
          .orderBy('attempted_at', descending: true)
          .limit(100)
          .get();

      final failures =
          failuresSnap.docs.map(SignupFailure.fromFirestore).toList();

      final incomplete = await fetchCanonicalIncompleteProfiles(_firestore);

      state = state.copyWith(
        isLoading: false,
        failures: failures,
        incompleteProfiles: incomplete,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load signup health: $e',
      );
    }
  }

  Future<void> markResolved(String uid) async {
    try {
      await _firestore
          .collection('signup_failures')
          .doc(uid)
          .update({'resolved': true, 'resolved_at': FieldValue.serverTimestamp()});
      await load();
    } catch (e) {
      state = state.copyWith(error: 'Could not mark resolved: $e');
    }
  }

  Future<void> dismiss(String uid) async {
    try {
      await _firestore.collection('signup_failures').doc(uid).delete();
      await load();
    } catch (e) {
      state = state.copyWith(error: 'Could not dismiss: $e');
    }
  }

  /// Invoke the `backfillOrphanUsers` Cloud Function. Reconciles any Firebase
  /// Auth user without a Firestore users/{uid} doc — seeds the missing doc
  /// from Auth metadata. Returns a stats map so the UI can show the result.
  Future<Map<String, dynamic>> runBackfill({required bool dryRun}) async {
    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('backfillOrphanUsers');
      final result = await callable.call({'dryRun': dryRun});
      if (!dryRun) {
        // Reload the dashboard so newly seeded users show up
        await load();
      }
      final data = Map<String, dynamic>.from(result.data as Map);
      return data;
    } on FirebaseFunctionsException catch (e) {
      throw Exception('${e.code}: ${e.message}');
    }
  }

  /// Invoke the `recheckProfiles` Cloud Function. Strictly re-evaluates
  /// has_complete_profile on every role==user doc against the full mandatory
  /// field set (name, phone/WhatsApp, gender, DOB, avatar, goals,
  /// relationship status, preferred therapist gender) — flipping wrong
  /// true flags back to false so those users get routed through the
  /// profile-completion wizard. Returns a stats map for the UI.
  Future<Map<String, dynamic>> recheckProfiles({required bool dryRun}) async {
    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('recheckProfiles');
      final result = await callable.call({'dryRun': dryRun});
      if (!dryRun) {
        // Flags changed — the incomplete list is now different.
        await load();
      }
      final data = Map<String, dynamic>.from(result.data as Map);
      return data;
    } on FirebaseFunctionsException catch (e) {
      throw Exception('${e.code}: ${e.message}');
    }
  }
}

final signupFailuresProvider =
    StateNotifierProvider<SignupFailuresNotifier, SignupFailuresState>(
        (ref) => SignupFailuresNotifier());

/// Auto-loading list of users who signed up but never completed their profile.
/// Used by the admin dashboard to surface them inline (no manual load() needed).
/// Relies on every signup writing `has_complete_profile` so the equality query
/// can match abandoned users, and the (has_complete_profile, created_at) index.
final incompleteProfilesProvider =
    FutureProvider.autoDispose<List<SignupFailure>>((ref) async {
  return fetchCanonicalIncompleteProfiles(FirebaseFirestore.instance);
});
