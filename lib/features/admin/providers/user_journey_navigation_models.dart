int _navInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _navDouble(dynamic v, [double fallback = 0.0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _navMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

List<Map<String, dynamic>> _navList(dynamic v) => (v as List? ?? const [])
    .whereType<Map>()
    .map((e) => Map<String, dynamic>.from(e))
    .toList();

List<String> _navStrings(dynamic v) =>
    (v as List? ?? const []).map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList();

class JourneySessionStats {
  final int totalSessions;
  final int avgSessionDurationSeconds;
  final double avgScreensPerSession;

  const JourneySessionStats({
    this.totalSessions = 0,
    this.avgSessionDurationSeconds = 0,
    this.avgScreensPerSession = 0.0,
  });

  factory JourneySessionStats.fromMap(Map<String, dynamic> map) =>
      JourneySessionStats(
        totalSessions: _navInt(map['totalSessions']),
        avgSessionDurationSeconds: _navInt(map['avgSessionDurationSeconds']),
        avgScreensPerSession: _navDouble(map['avgScreensPerSession']),
      );
}

class JourneyFirstDestination {
  final String section;
  final String labelAr;
  final String labelEn;
  final int sessions;
  final int uniqueUsers;
  final double sharePct;

  const JourneyFirstDestination({
    required this.section,
    required this.labelAr,
    required this.labelEn,
    required this.sessions,
    required this.uniqueUsers,
    required this.sharePct,
  });

  String label(bool isAr) => isAr ? labelAr : labelEn;

  factory JourneyFirstDestination.fromMap(Map<String, dynamic> map) =>
      JourneyFirstDestination(
        section: map['section']?.toString() ?? '',
        labelAr: map['labelAr']?.toString() ?? '',
        labelEn: map['labelEn']?.toString() ?? '',
        sessions: _navInt(map['sessions']),
        uniqueUsers: _navInt(map['uniqueUsers']),
        sharePct: _navDouble(map['sharePct']),
      );
}

class JourneyTransitionStat {
  final String from;
  final String to;
  final String fromAr;
  final String fromEn;
  final String toAr;
  final String toEn;
  final int count;
  final int uniqueUsers;
  final double pctFromSource;

  const JourneyTransitionStat({
    required this.from,
    required this.to,
    required this.fromAr,
    required this.fromEn,
    required this.toAr,
    required this.toEn,
    required this.count,
    required this.uniqueUsers,
    required this.pctFromSource,
  });

  String fromLabel(bool isAr) => isAr ? fromAr : fromEn;
  String toLabel(bool isAr) => isAr ? toAr : toEn;

  factory JourneyTransitionStat.fromMap(Map<String, dynamic> map) =>
      JourneyTransitionStat(
        from: map['from']?.toString() ?? '',
        to: map['to']?.toString() ?? '',
        fromAr: map['fromAr']?.toString() ?? '',
        fromEn: map['fromEn']?.toString() ?? '',
        toAr: map['toAr']?.toString() ?? '',
        toEn: map['toEn']?.toString() ?? '',
        count: _navInt(map['count']),
        uniqueUsers: _navInt(map['uniqueUsers']),
        pctFromSource: _navDouble(map['pctFromSource']),
      );
}

class JourneyPathStat {
  final List<String> steps;
  final List<String> stepsAr;
  final List<String> stepsEn;
  final int sessions;
  final int uniqueUsers;
  final int avgDurationSeconds;

  const JourneyPathStat({
    required this.steps,
    required this.stepsAr,
    required this.stepsEn,
    required this.sessions,
    required this.uniqueUsers,
    required this.avgDurationSeconds,
  });

  List<String> stepLabels(bool isAr) {
    final localized = isAr ? stepsAr : stepsEn;
    return localized.isNotEmpty ? localized : steps;
  }

  factory JourneyPathStat.fromMap(Map<String, dynamic> map) => JourneyPathStat(
        steps: _navStrings(map['steps']),
        stepsAr: _navStrings(map['stepsAr']),
        stepsEn: _navStrings(map['stepsEn']),
        sessions: _navInt(map['sessions']),
        uniqueUsers: _navInt(map['uniqueUsers']),
        avgDurationSeconds: _navInt(map['avgDurationSeconds']),
      );
}

class JourneyNavigationFlow {
  final JourneySessionStats sessionStats;
  final List<JourneyFirstDestination> firstAfterEntry;
  final List<JourneyTransitionStat> transitions;
  final List<JourneyPathStat> commonPaths;

  const JourneyNavigationFlow({
    this.sessionStats = const JourneySessionStats(),
    this.firstAfterEntry = const [],
    this.transitions = const [],
    this.commonPaths = const [],
  });

  bool get isEmpty =>
      sessionStats.totalSessions == 0 &&
      firstAfterEntry.isEmpty &&
      transitions.isEmpty &&
      commonPaths.isEmpty;

  factory JourneyNavigationFlow.fromMap(Map<String, dynamic> map) =>
      JourneyNavigationFlow(
        sessionStats: JourneySessionStats.fromMap(_navMap(map['sessionStats'])),
        firstAfterEntry: _navList(map['firstAfterEntry'])
            .map(JourneyFirstDestination.fromMap)
            .toList(),
        transitions: _navList(map['transitions'])
            .map(JourneyTransitionStat.fromMap)
            .toList(),
        commonPaths: _navList(map['commonPaths'])
            .map(JourneyPathStat.fromMap)
            .toList(),
      );
}
