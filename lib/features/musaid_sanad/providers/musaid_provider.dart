import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../mood/models/mood_enums.dart';
import '../models/musaid_models.dart';
import '../services/musaid_service.dart';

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
