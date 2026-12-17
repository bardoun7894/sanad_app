import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'user_journey_navigation_models.dart';
export 'user_journey_navigation_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0.0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

List<Map<String, dynamic>> _asListOfMaps(dynamic v) => (v as List? ?? const [])
    .whereType<Map>()
    .map((e) => Map<String, dynamic>.from(e))
    .toList();

class JourneyTotals {
  final int users;
  final int active1d;
  final int active7d;
  final int activeWindow;
  final int newUsers;

  const JourneyTotals({
    required this.users,
    required this.active1d,
    required this.active7d,
    required this.activeWindow,
    required this.newUsers,
  });

  factory JourneyTotals.fromMap(Map<String, dynamic> map) => JourneyTotals(
        users: _asInt(map['users']),
        active1d: _asInt(map['active1d']),
        active7d: _asInt(map['active7d']),
        activeWindow: _asInt(map['active30d']),
        newUsers: _asInt(map['newUsers']),
      );
}

class JourneyEngagementSummary {
  final int totalTrackedSeconds;
  final double totalTrackedMinutes;
  final int totalVisits;
  final int trackedUsers;
  final int avgSecondsPerActiveUser;
  final String? topTimeSectionKey;
  final String? topTimeSectionAr;
  final String? topTimeSectionEn;
  final bool hasScreenTelemetry;

  const JourneyEngagementSummary({
    required this.totalTrackedSeconds,
    required this.totalTrackedMinutes,
    required this.totalVisits,
    required this.trackedUsers,
    required this.avgSecondsPerActiveUser,
    this.topTimeSectionKey,
    this.topTimeSectionAr,
    this.topTimeSectionEn,
    required this.hasScreenTelemetry,
  });

  factory JourneyEngagementSummary.fromMap(Map<String, dynamic> map) =>
      JourneyEngagementSummary(
        totalTrackedSeconds: _asInt(map['totalTrackedSeconds']),
        totalTrackedMinutes: _asDouble(map['totalTrackedMinutes']),
        totalVisits: _asInt(map['totalVisits']),
        trackedUsers: _asInt(map['trackedUsers']),
        avgSecondsPerActiveUser: _asInt(map['avgSecondsPerActiveUser']),
        topTimeSectionKey: map['topTimeSectionKey']?.toString(),
        topTimeSectionAr: map['topTimeSectionAr']?.toString(),
        topTimeSectionEn: map['topTimeSectionEn']?.toString(),
        hasScreenTelemetry: map['hasScreenTelemetry'] == true,
      );
}

class JourneySectionStat {
  final String key;
  final String labelAr;
  final String labelEn;
  final int events;
  final int uniqueUsers;
  final int eventsAllTime;
  final int uniqueUsersAllTime;
  final int visits;
  final int totalDurationSeconds;
  final int avgDurationSeconds;

  const JourneySectionStat({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.events,
    required this.uniqueUsers,
    required this.eventsAllTime,
    required this.uniqueUsersAllTime,
    required this.visits,
    required this.totalDurationSeconds,
    required this.avgDurationSeconds,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory JourneySectionStat.fromMap(Map<String, dynamic> map) =>
      JourneySectionStat(
        key: map['key']?.toString() ?? '',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        events: _asInt(map['events']),
        uniqueUsers: _asInt(map['uniqueUsers']),
        eventsAllTime: _asInt(map['eventsAllTime']),
        uniqueUsersAllTime: _asInt(map['uniqueUsersAllTime']),
        visits: _asInt(map['visits']),
        totalDurationSeconds: _asInt(map['totalDurationSeconds']),
        avgDurationSeconds: _asInt(map['avgDurationSeconds']),
      );
}

class HourlyStat {
  final int hour;
  final int count;
  final int durationSeconds;

  const HourlyStat({
    required this.hour,
    required this.count,
    required this.durationSeconds,
  });

  factory HourlyStat.fromMap(Map<String, dynamic> map) => HourlyStat(
        hour: _asInt(map['hour']),
        count: _asInt(map['count']),
        durationSeconds: _asInt(map['durationSeconds']),
      );
}

class WeekdayStat {
  final int day;
  final String labelAr;
  final String labelEn;
  final int count;
  final int durationSeconds;

  const WeekdayStat({
    required this.day,
    required this.labelAr,
    required this.labelEn,
    required this.count,
    required this.durationSeconds,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory WeekdayStat.fromMap(Map<String, dynamic> map) => WeekdayStat(
        day: _asInt(map['day']),
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        count: _asInt(map['count']),
        durationSeconds: _asInt(map['durationSeconds']),
      );
}

class FirstFeatureStat {
  final String key;
  final String labelAr;
  final String labelEn;
  final int users;

  const FirstFeatureStat({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.users,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory FirstFeatureStat.fromMap(Map<String, dynamic> map) =>
      FirstFeatureStat(
        key: map['key']?.toString() ?? '',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        users: _asInt(map['users']),
      );
}

class FunnelStage {
  final String key;
  final String labelAr;
  final String labelEn;
  final int count;
  final double rateFromTotal;
  final double rateFromPrev;

  const FunnelStage({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.count,
    required this.rateFromTotal,
    required this.rateFromPrev,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory FunnelStage.fromMap(Map<String, dynamic> map) => FunnelStage(
        key: map['key']?.toString() ?? '',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        count: _asInt(map['count']),
        rateFromTotal: _asDouble(map['rateFromTotal']),
        rateFromPrev: _asDouble(map['rateFromPrev']),
      );
}

class SegmentTopSection {
  final String key;
  final String labelAr;
  final String labelEn;

  const SegmentTopSection({
    required this.key,
    required this.labelAr,
    required this.labelEn,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory SegmentTopSection.fromMap(Map<String, dynamic> map) =>
      SegmentTopSection(
        key: map['key']?.toString() ?? '',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
      );
}

class TargetingSegment {
  final String key;
  final String labelAr;
  final String labelEn;
  final String descriptionAr;
  final String descriptionEn;
  final int count;
  final double shareOfUsers;
  final List<SegmentTopSection> topSections;

  const TargetingSegment({
    required this.key,
    required this.labelAr,
    required this.labelEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.count,
    required this.shareOfUsers,
    required this.topSections,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;
  String description(bool isAr) => isAr ? descriptionAr : descriptionEn;

  factory TargetingSegment.fromMap(Map<String, dynamic> map) =>
      TargetingSegment(
        key: map['key']?.toString() ?? '',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        descriptionAr: map['descriptionAr']?.toString() ?? '',
        descriptionEn: map['descriptionEn']?.toString() ?? '',
        count: _asInt(map['count']),
        shareOfUsers: _asDouble(map['shareOfUsers']),
        topSections: _asListOfMaps(map['topSections'])
            .map(SegmentTopSection.fromMap)
            .toList(),
      );
}

class PlatformStat {
  final String platform;
  final String labelAr;
  final String labelEn;
  final int visits;
  final int uniqueUsers;
  final int durationSeconds;

  const PlatformStat({
    required this.platform,
    required this.labelAr,
    required this.labelEn,
    required this.visits,
    required this.uniqueUsers,
    required this.durationSeconds,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory PlatformStat.fromMap(Map<String, dynamic> map) => PlatformStat(
        platform: map['platform']?.toString() ?? 'other',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        visits: _asInt(map['visits']),
        uniqueUsers: _asInt(map['uniqueUsers']),
        durationSeconds: _asInt(map['durationSeconds']),
      );
}

class TopActiveUser {
  final String uid;
  final String name;
  final int activeDays;
  final int events;
  final int totalDurationSeconds;
  final String? topSectionKey;
  final bool isPremium;
  final bool hasBooked;
  final Map<String, int> bySection;
  final String? lastSeen;
  final bool aiConsent;

  const TopActiveUser({
    required this.uid,
    required this.name,
    required this.activeDays,
    required this.events,
    required this.totalDurationSeconds,
    this.topSectionKey,
    required this.isPremium,
    required this.hasBooked,
    required this.bySection,
    this.lastSeen,
    required this.aiConsent,
  });

  factory TopActiveUser.fromMap(Map<String, dynamic> map) {
    final rawBySection = _asMap(map['bySection']);
    final bySection = <String, int>{
      for (final e in rawBySection.entries) e.key: _asInt(e.value),
    };
    return TopActiveUser(
      uid: map['uid']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      activeDays: _asInt(map['activeDays']),
      events: _asInt(map['events']),
      totalDurationSeconds: _asInt(map['totalDurationSeconds']),
      topSectionKey: map['topSectionKey']?.toString(),
      isPremium: map['isPremium'] == true,
      hasBooked: map['hasBooked'] == true,
      bySection: bySection,
      lastSeen: map['lastSeen']?.toString(),
      aiConsent: map['aiConsent'] == true,
    );
  }
}

class UserJourneyInsights {
  final String generatedAt;
  final bool cached;
  final int windowDays;
  final String timezone;
  final JourneyTotals totals;
  final JourneyEngagementSummary engagementSummary;
  final List<JourneySectionStat> sections;
  final List<HourlyStat> hourlyDistribution;
  final List<WeekdayStat> weekdayDistribution;
  final List<FirstFeatureStat> firstFeature;
  final List<FunnelStage> funnel;
  final List<TargetingSegment> segments;
  final List<PlatformStat> platforms;
  final List<TopActiveUser> topUsers;
  final JourneyNavigationFlow navigationFlow;

  const UserJourneyInsights({
    required this.generatedAt,
    this.cached = false,
    required this.windowDays,
    required this.timezone,
    required this.totals,
    required this.engagementSummary,
    required this.sections,
    required this.hourlyDistribution,
    required this.weekdayDistribution,
    required this.firstFeature,
    required this.funnel,
    required this.segments,
    required this.platforms,
    required this.topUsers,
    this.navigationFlow = const JourneyNavigationFlow(),
  });

  bool get isEmptyDataset =>
      totals.users == 0 && engagementSummary.totalVisits == 0;

  factory UserJourneyInsights.fromMap(Map<String, dynamic> map) =>
      UserJourneyInsights(
        generatedAt: map['generatedAt']?.toString() ?? '',
        cached: map['cached'] == true,
        windowDays: _asInt(map['windowDays'], 30),
        timezone: map['timezone']?.toString() ?? 'Asia/Riyadh',
        totals: JourneyTotals.fromMap(_asMap(map['totals'])),
        engagementSummary:
            JourneyEngagementSummary.fromMap(_asMap(map['engagementSummary'])),
        sections: _asListOfMaps(map['sections'])
            .map(JourneySectionStat.fromMap)
            .toList(),
        hourlyDistribution: _asListOfMaps(map['hourlyDistribution'])
            .map(HourlyStat.fromMap)
            .toList(),
        weekdayDistribution: _asListOfMaps(map['weekdayDistribution'])
            .map(WeekdayStat.fromMap)
            .toList(),
        firstFeature: _asListOfMaps(map['firstFeature'])
            .map(FirstFeatureStat.fromMap)
            .toList(),
        funnel:
            _asListOfMaps(map['funnel']).map(FunnelStage.fromMap).toList(),
        segments: _asListOfMaps(map['segments'])
            .map(TargetingSegment.fromMap)
            .toList(),
        platforms: _asListOfMaps(map['platforms'])
            .map(PlatformStat.fromMap)
            .toList(),
        topUsers: _asListOfMaps(map['topUsers'])
            .map(TopActiveUser.fromMap)
            .toList(),
        navigationFlow:
            JourneyNavigationFlow.fromMap(_asMap(map['navigationFlow'])),
      );

  /// Section label lookup by canonical section key.
  String sectionLabel(String? key, bool isAr) {
    if (key == null || key.isEmpty) return isAr ? 'غير محدد' : 'N/A';
    for (final s in sections) {
      if (s.key == key) return s.label(isAr);
    }
    return key;
  }
}

class UserJourneyAiReport {
  final String markdown;
  final String model;
  final bool aiUsed;
  final String generatedAt;
  final int windowDays;
  final String locale;

  const UserJourneyAiReport({
    required this.markdown,
    required this.model,
    required this.aiUsed,
    required this.generatedAt,
    required this.windowDays,
    required this.locale,
  });

  factory UserJourneyAiReport.fromMap(Map<String, dynamic> map) =>
      UserJourneyAiReport(
        markdown: map['markdown']?.toString() ?? '',
        model: map['model']?.toString() ?? '',
        aiUsed: map['aiUsed'] == true,
        generatedAt: map['generatedAt']?.toString() ?? '',
        windowDays: _asInt(map['windowDays'], 30),
        locale: map['locale']?.toString() ?? 'ar',
      );
}

typedef UserJourneyFetcher = Future<Map<String, dynamic>> Function(
  int windowDays,
  bool forceRefresh,
);

/// Optional override for deterministic unit/widget tests.
final userJourneyFetcherProvider = Provider<UserJourneyFetcher?>((ref) => null);

final _pendingForceRefreshWindows = <int>{};

/// Triggers a force-refreshed fetch (`forceRefresh: true`) for [windowDays].
void requestUserJourneyForceRefresh(WidgetRef ref, int windowDays) {
  _pendingForceRefreshWindows.add(windowDays);
  ref.invalidate(userJourneyProvider(windowDays));
}

/// Fetches full User Journey analytics from `getAdminUsageInsights` for the
/// selected window (7 / 30 / 90 / 365 days), backed by 15m Firestore cache.
final userJourneyProvider =
    FutureProvider.family<UserJourneyInsights, int>((ref, windowDays) async {
  final forceRefresh = _pendingForceRefreshWindows.remove(windowDays);
  final overrideFetcher = ref.watch(userJourneyFetcherProvider);
  if (overrideFetcher != null) {
    final data = await overrideFetcher(
      windowDays,
      forceRefresh,
    ).timeout(const Duration(seconds: 20));
    return UserJourneyInsights.fromMap(data);
  }
  final result = await FirebaseFunctions.instanceFor(region: 'us-central1')
      .httpsCallable(
        'getAdminUsageInsights',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 18)),
      )
      .call({
        'windowDays': windowDays,
        'topN': 30,
        'forceRefresh': forceRefresh,
      })
      .timeout(const Duration(seconds: 20));
  return UserJourneyInsights.fromMap(_asMap(result.data));
});

class UserJourneyAiReportNotifier
    extends StateNotifier<AsyncValue<UserJourneyAiReport?>> {
  UserJourneyAiReportNotifier() : super(const AsyncValue.data(null));

  Future<void> generate({
    required int windowDays,
    required String locale,
  }) async {
    state = const AsyncValue.loading();
    try {
      final result = await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable(
            'analyzeUserJourneyWithAi',
            options: HttpsCallableOptions(
              timeout: const Duration(seconds: 180),
            ),
          )
          .call({'windowDays': windowDays, 'locale': locale});
      state = AsyncValue.data(UserJourneyAiReport.fromMap(_asMap(result.data)));
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  void reset() {
    state = const AsyncValue.data(null);
  }
}

final userJourneyAiReportProvider = StateNotifierProvider<
    UserJourneyAiReportNotifier, AsyncValue<UserJourneyAiReport?>>(
  (ref) => UserJourneyAiReportNotifier(),
);

/// Formats duration in seconds into a concise Arabic or English string.
String formatJourneyDuration(int seconds, {required bool isAr}) {
  if (seconds <= 0) return isAr ? '0 ث' : '0s';
  if (seconds < 60) return isAr ? '$seconds ث' : '${seconds}s';
  final mins = seconds ~/ 60;
  final remSec = seconds % 60;
  if (mins < 60) {
    if (remSec == 0) return isAr ? '$mins د' : '${mins}m';
    return isAr ? '$mins د $remSec ث' : '${mins}m ${remSec}s';
  }
  final hrs = mins ~/ 60;
  final remMin = mins % 60;
  return isAr ? '$hrs س $remMin د' : '${hrs}h ${remMin}m';
}

/// Formats cache freshness timestamp into a readable Arabic/English label.
String formatJourneyCacheFreshness(
  String generatedAtIso, {
  required bool isAr,
  DateTime? now,
}) {
  final parsed = DateTime.tryParse(generatedAtIso);
  if (parsed == null) {
    return isAr ? 'آخر تحديث: غير معروف' : 'Last updated: unknown';
  }
  final diff = (now ?? DateTime.now().toUtc()).difference(parsed.toUtc());
  if (diff.inSeconds < 60) {
    return isAr ? 'آخر تحديث: الآن' : 'Updated just now';
  }
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return isAr ? 'آخر تحديث: قبل $m دقيقة' : 'Updated ${m}m ago';
  }
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return isAr ? 'آخر تحديث: قبل $h ساعة' : 'Updated ${h}h ago';
  }
  final d = diff.inDays;
  return isAr ? 'آخر تحديث: قبل $d يوم' : 'Updated ${d}d ago';
}
