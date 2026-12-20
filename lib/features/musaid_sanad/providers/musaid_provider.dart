import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../admin/widgets/settings/admin_ai_model_types.dart';
import '../../mood/models/mood_enums.dart';
import '../models/musaid_models.dart';
import '../services/musaid_service.dart';

final _allowedGeminiModelIds =
    kAllowedGeminiModels.map((option) => option.id).toSet();

/// Live primary Gemini model from `system_settings/ai_config` (Spec 022),
/// sanitized against [kAllowedGeminiModels] with fallback to
/// [kDefaultPrimaryGeminiModel].
final musaidActiveAiModelProvider = StreamProvider<String>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(kDefaultPrimaryGeminiModel);
  }
  return FirebaseFirestore.instance
      .collection('system_settings')
      .doc('ai_config')
      .snapshots()
      .map((snap) {
        final data = snap.data();
        final raw = (data?['primary_model'] ?? data?['primaryModel']) as String?;
        final trimmed = raw?.trim() ?? '';
        return _allowedGeminiModelIds.contains(trimmed)
            ? trimmed
            : kDefaultPrimaryGeminiModel;
      });
});

final musaidServiceProvider = Provider<MusaidService>((ref) {
  return MusaidService();
});

final musaidConfigProvider = StreamProvider<MusaidConfig>((ref) {
  return ref.watch(musaidServiceProvider).watchConfig();
});

final musaidRiskAlertsProvider = StreamProvider<List<MusaidRiskAlert>>((ref) {
  return ref.watch(musaidServiceProvider).watchRiskAlerts();
});

final musaidOpenRiskAlertCountProvider = Provider<int>((ref) {
  final alerts = ref.watch(musaidRiskAlertsProvider).valueOrNull ?? const [];
  return alerts.where((a) => a.status == 'new').length;
});

final musaidDashboardStatsProvider = FutureProvider<MusaidDashboardStats>((
  ref,
) {
  return ref.watch(musaidServiceProvider).fetchDashboardStats();
});

final musaidSuggestionStatsProvider =
    StreamProvider<Map<String, MusaidSuggestionStat>>((ref) {
  return ref.watch(musaidServiceProvider).watchSuggestionStats();
});

/// Tracks the most recently logged mood on Home so the dismissible post-mood
/// Musaid card can appear once per day for that specific mood.
final musaidPostMoodPromptProvider = StateProvider<MoodType?>((ref) => null);
