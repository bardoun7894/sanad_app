import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Coverage status for a single day inside the unified monthly content calendar.
class CalendarDayCoverage {
  final DateTime date;
  final String dateKey; // YYYY-MM-DD
  final int quotesCount;
  final int challengesCount;
  final int notificationsCount;

  const CalendarDayCoverage({
    required this.date,
    required this.dateKey,
    this.quotesCount = 0,
    this.challengesCount = 0,
    this.notificationsCount = 0,
  });

  bool get hasQuote => quotesCount > 0;
  bool get hasChallenge => challengesCount > 0;
  bool get hasNotification => notificationsCount > 0;

  /// A day is considered incomplete if it lacks a quote or a challenge.
  bool get isMissingContent => !hasQuote || !hasChallenge;

  List<String> get missingLabels {
    final labels = <String>[];
    if (!hasQuote) labels.add('اقتباس');
    if (!hasChallenge) labels.add('تحدي');
    if (!hasNotification) labels.add('إشعار');
    return labels;
  }
}

/// Complete monthly audit report across all 4 content streams.
class MonthlyCalendarAudit {
  final int year;
  final int month;
  final List<CalendarDayCoverage> days;
  final List<String> missingMoodAdvice; // moods out of 6 without active advice

  const MonthlyCalendarAudit({
    required this.year,
    required this.month,
    required this.days,
    required this.missingMoodAdvice,
  });

  List<CalendarDayCoverage> get missingQuoteDays =>
      days.where((d) => !d.hasQuote).toList();

  List<CalendarDayCoverage> get missingChallengeDays =>
      days.where((d) => !d.hasChallenge).toList();

  List<CalendarDayCoverage> get missingNotificationDays =>
      days.where((d) => !d.hasNotification).toList();

  List<CalendarDayCoverage> get daysWithAnyGap =>
      days.where((d) => d.isMissingContent).toList();

  bool get hasAnyAlert =>
      daysWithAnyGap.isNotEmpty || missingMoodAdvice.isNotEmpty;
}

/// Parsed monthly bundle ready for preview and batch import into Firestore.
class MonthlyImportBundle {
  final List<Map<String, dynamic>> quotes;
  final List<Map<String, dynamic>> challenges;
  final List<Map<String, dynamic>> moodAdvice;
  final List<Map<String, dynamic>> notifications;
  final List<String> warnings;

  const MonthlyImportBundle({
    this.quotes = const [],
    this.challenges = const [],
    this.moodAdvice = const [],
    this.notifications = const [],
    this.warnings = const [],
  });

  int get totalItems =>
      quotes.length + challenges.length + moodAdvice.length + notifications.length;
}

/// Pure domain + Firestore service for the Unified Monthly Content Calendar and
/// Monthly File Import (Quotes, Challenges, Mood Advice, Scheduled Notifications).
class MonthlyContentCalendarService {
  static const List<String> requiredMoods = [
    'happy',
    'calm',
    'anxious',
    'sad',
    'angry',
    'tired',
  ];

  static String formatDateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  /// Pure computation: builds a full day-by-day audit for [year]/[month].
  static MonthlyCalendarAudit buildAudit({
    required int year,
    required int month,
    required List<DateTime> quoteDates,
    required List<String> challengeDateKeys,
    required List<DateTime> notificationDates,
    required Set<String> activeMoodKeys,
  }) {
    final totalDays = daysInMonth(year, month);
    final quoteCounts = <String, int>{};
    for (final d in quoteDates) {
      if (d.year == year && d.month == month) {
        final key = formatDateKey(d);
        quoteCounts[key] = (quoteCounts[key] ?? 0) + 1;
      }
    }

    final challengeCounts = <String, int>{};
    final monthPrefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    for (final raw in challengeDateKeys) {
      final key = raw.trim();
      if (key.startsWith(monthPrefix) && key.length >= 10) {
        final norm = key.substring(0, 10);
        challengeCounts[norm] = (challengeCounts[norm] ?? 0) + 1;
      }
    }

    final notifCounts = <String, int>{};
    for (final d in notificationDates) {
      if (d.year == year && d.month == month) {
        final key = formatDateKey(d);
        notifCounts[key] = (notifCounts[key] ?? 0) + 1;
      }
    }

    final days = <CalendarDayCoverage>[];
    for (var day = 1; day <= totalDays; day++) {
      final date = DateTime(year, month, day);
      final key = formatDateKey(date);
      days.add(
        CalendarDayCoverage(
          date: date,
          dateKey: key,
          quotesCount: quoteCounts[key] ?? 0,
          challengesCount: challengeCounts[key] ?? 0,
          notificationsCount: notifCounts[key] ?? 0,
        ),
      );
    }

    final missingMoods = requiredMoods
        .where((m) => !activeMoodKeys.contains(m))
        .toList();

    return MonthlyCalendarAudit(
      year: year,
      month: month,
      days: days,
      missingMoodAdvice: missingMoods,
    );
  }

  /// Parses a monthly file payload in either JSON or CSV format.
  ///
  /// JSON format:
  /// ```json
  /// {
  ///   "quotes": [{"date":"2026-12-01","text":"...","author":"...","category":"General"}],
  ///   "challenges": [{"date":"2026-12-01","title":"...","description":"...","type":"breathing","duration_minutes":5}],
  ///   "mood_advice": [{"mood":"anxious","advice":"..."}],
  ///   "notifications": [{"date":"2026-12-01","title":"...","body":"...","segment":"all","action_route":"/home"}]
  /// }
  /// ```
  ///
  /// CSV format (header required):
  /// `stream,date,title,body,extra`
  /// where `stream` is `quote` | `challenge` | `mood_advice` | `notification`.
  static MonthlyImportBundle parseMonthlyPayload(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const MonthlyImportBundle(
        warnings: ['الملف فارغ — يرجى لصق محتوى JSON أو CSV صالح.'],
      );
    }
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return _parseJson(trimmed);
    }
    return _parseCsv(trimmed);
  }

  static MonthlyImportBundle _parseJson(String raw) {
    final warnings = <String>[];
    final quotes = <Map<String, dynamic>>[];
    final challenges = <Map<String, dynamic>>[];
    final moodAdvice = <Map<String, dynamic>>[];
    final notifications = <Map<String, dynamic>>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const MonthlyImportBundle(
          warnings: ['صيغة JSON يجب أن تكون كائناً يحتوي على الحقول: quotes, challenges, mood_advice, notifications.'],
        );
      }

      final rawQuotes = decoded['quotes'];
      if (rawQuotes is List) {
        for (var i = 0; i < rawQuotes.length; i++) {
          final item = rawQuotes[i];
          if (item is! Map) continue;
          final text = (item['text'] ?? '').toString().trim();
          final dateStr = (item['date'] ?? item['publish_date'] ?? '').toString().trim();
          if (text.isEmpty) {
            warnings.add('اقتباس #${i + 1}: النص فارغ وتم تجاوزه.');
            continue;
          }
          quotes.add({
            'date': dateStr,
            'text': text,
            'text_en': (item['text_en'] ?? '').toString().trim(),
            'author': (item['author'] ?? '').toString().trim(),
            'author_en': (item['author_en'] ?? '').toString().trim(),
            'category': (item['category'] ?? 'General').toString().trim(),
          });
        }
      }

      final rawChallenges = decoded['challenges'];
      if (rawChallenges is List) {
        for (var i = 0; i < rawChallenges.length; i++) {
          final item = rawChallenges[i];
          if (item is! Map) continue;
          final title = (item['title'] ?? '').toString().trim();
          final dateStr = (item['date'] ?? item['scheduled_date'] ?? '').toString().trim();
          if (title.isEmpty) {
            warnings.add('تحدي #${i + 1}: العنوان فارغ وتم تجاوزه.');
            continue;
          }
          challenges.add({
            'scheduled_date': dateStr,
            'title': title,
            'title_en': (item['title_en'] ?? '').toString().trim(),
            'description': (item['description'] ?? '').toString().trim(),
            'description_en': (item['description_en'] ?? '').toString().trim(),
            'type': (item['type'] ?? 'general').toString().trim(),
            'duration_minutes': (item['duration_minutes'] as num?)?.toInt() ?? 5,
          });
        }
      }

      final rawMood = decoded['mood_advice'];
      if (rawMood is List) {
        for (var i = 0; i < rawMood.length; i++) {
          final item = rawMood[i];
          if (item is! Map) continue;
          final mood = (item['mood'] ?? '').toString().trim().toLowerCase();
          final advice = (item['advice'] ?? '').toString().trim();
          if (mood.isEmpty || advice.isEmpty) {
            warnings.add('نصيحة مزاج #${i + 1}: المزاج أو النص فارغ وتم تجاوزه.');
            continue;
          }
          moodAdvice.add({
            'mood': mood,
            'advice': advice,
            'advice_en': (item['advice_en'] ?? '').toString().trim(),
          });
        }
      }

      final rawNotifs = decoded['notifications'];
      if (rawNotifs is List) {
        for (var i = 0; i < rawNotifs.length; i++) {
          final item = rawNotifs[i];
          if (item is! Map) continue;
          final title = (item['title'] ?? '').toString().trim();
          final body = (item['body'] ?? '').toString().trim();
          final dateStr = (item['date'] ?? item['scheduled_at'] ?? '').toString().trim();
          if (title.isEmpty || body.isEmpty) {
            warnings.add('إشعار #${i + 1}: العنوان أو المحتوى فارغ وتم تجاوزه.');
            continue;
          }
          notifications.add({
            'date': dateStr,
            'title': title,
            'body': body,
            'segment': (item['segment'] ?? 'all').toString().trim(),
            'action_route': (item['action_route'] ?? '/home').toString().trim(),
          });
        }
      }
    } catch (e) {
      warnings.add('خطأ في قراءة JSON: $e');
    }

    return MonthlyImportBundle(
      quotes: quotes,
      challenges: challenges,
      moodAdvice: moodAdvice,
      notifications: notifications,
      warnings: warnings,
    );
  }

  static MonthlyImportBundle _parseCsv(String raw) {
    final warnings = <String>[];
    final quotes = <Map<String, dynamic>>[];
    final challenges = <Map<String, dynamic>>[];
    final moodAdvice = <Map<String, dynamic>>[];
    final notifications = <Map<String, dynamic>>[];

    final lines = const LineSplitter()
        .convert(raw)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    for (var i = 0; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      if (i == 0 && cols.isNotEmpty && cols[0].toLowerCase() == 'stream') {
        continue; // header row
      }
      if (cols.length < 3) {
        warnings.add('السطر ${i + 1}: عدد الأعمدة أقل من ٣ وتم تجاوزه.');
        continue;
      }
      final stream = cols[0].trim().toLowerCase();
      final dateOrMood = cols[1].trim();
      final titleOrText = cols[2].trim();
      final bodyOrAuthor = cols.length > 3 ? cols[3].trim() : '';
      final extra = cols.length > 4 ? cols[4].trim() : '';

      switch (stream) {
        case 'quote':
        case 'quotes':
        case 'اقتباس':
          quotes.add({
            'date': dateOrMood,
            'text': titleOrText,
            'text_en': '',
            'author': bodyOrAuthor,
            'author_en': '',
            'category': extra.isEmpty ? 'General' : extra,
          });
          break;
        case 'challenge':
        case 'challenges':
        case 'تحدي':
          challenges.add({
            'scheduled_date': dateOrMood,
            'title': titleOrText,
            'title_en': '',
            'description': bodyOrAuthor,
            'description_en': '',
            'type': extra.isEmpty ? 'general' : extra,
            'duration_minutes': 5,
          });
          break;
        case 'mood_advice':
        case 'mood':
        case 'مزاج':
          moodAdvice.add({
            'mood': dateOrMood.toLowerCase(),
            'advice': titleOrText,
            'advice_en': bodyOrAuthor,
          });
          break;
        case 'notification':
        case 'notifications':
        case 'إشعار':
          notifications.add({
            'date': dateOrMood,
            'title': titleOrText,
            'body': bodyOrAuthor.isEmpty ? titleOrText : bodyOrAuthor,
            'segment': extra.isEmpty ? 'all' : extra,
            'action_route': '/home',
          });
          break;
        default:
          warnings.add('السطر ${i + 1}: نوع غير معروف "$stream".');
      }
    }

    return MonthlyImportBundle(
      quotes: quotes,
      challenges: challenges,
      moodAdvice: moodAdvice,
      notifications: notifications,
      warnings: warnings,
    );
  }

  static List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    result.add(buf.toString());
    return result;
  }

  /// Fetches live Firestore data and builds the monthly audit for [year]/[month].
  Future<MonthlyCalendarAudit> loadMonthlyAudit({
    required FirebaseFirestore firestore,
    required int year,
    required int month,
  }) async {
    final snaps = await Future.wait([
      firestore
          .collection('daily_quotes')
          .get()
          .timeout(const Duration(seconds: 12)),
      firestore
          .collection('daily_challenges')
          .get()
          .timeout(const Duration(seconds: 12)),
      firestore
          .collection('mood_advice')
          .get()
          .timeout(const Duration(seconds: 12)),
      firestore
          .collection('notification_campaigns')
          .get()
          .timeout(const Duration(seconds: 12))
          .catchError((_) => firestore.collection('notifications').limit(1).get()),
    ]);

    final quoteDates = <DateTime>[];
    for (final doc in snaps[0].docs) {
      final ts = doc.data()['publish_date'];
      if (ts is Timestamp) quoteDates.add(ts.toDate());
    }

    final challengeDateKeys = <String>[];
    for (final doc in snaps[1].docs) {
      final data = doc.data();
      final scheduled = (data['scheduled_date'] ?? '').toString().trim();
      if (scheduled.isNotEmpty) {
        challengeDateKeys.add(scheduled);
      } else if (data['publish_date'] is Timestamp) {
        challengeDateKeys.add(
          formatDateKey((data['publish_date'] as Timestamp).toDate()),
        );
      }
    }

    final activeMoods = <String>{};
    for (final doc in snaps[2].docs) {
      final data = doc.data();
      final isActive = data['is_active'] ?? true;
      final text = (data['advice'] ?? '').toString().trim();
      if (isActive == true && text.isNotEmpty) {
        activeMoods.add(doc.id.toLowerCase());
      }
    }

    final notifDates = <DateTime>[];
    for (final doc in snaps[3].docs) {
      final data = doc.data();
      final ts = data['scheduled_at'] ?? data['created_at'];
      if (ts is Timestamp) {
        notifDates.add(ts.toDate());
      } else if (ts is String) {
        final parsed = DateTime.tryParse(ts);
        if (parsed != null) notifDates.add(parsed);
      }
    }

    return buildAudit(
      year: year,
      month: month,
      quoteDates: quoteDates,
      challengeDateKeys: challengeDateKeys,
      notificationDates: notifDates,
      activeMoodKeys: activeMoods,
    );
  }

  /// Commits a parsed [MonthlyImportBundle] across all 4 Firestore collections.
  Future<int> commitImportBundle({
    required FirebaseFirestore firestore,
    required MonthlyImportBundle bundle,
    required String adminUid,
  }) async {
    var written = 0;
    final batch = firestore.batch();

    for (final q in bundle.quotes) {
      final date = DateTime.tryParse((q['date'] ?? '').toString()) ?? DateTime.now();
      final ref = firestore.collection('daily_quotes').doc();
      batch.set(ref, {
        'text': q['text'],
        'text_en': q['text_en'] ?? '',
        'author': q['author'] ?? '',
        'author_en': q['author_en'] ?? '',
        'category': q['category'] ?? 'General',
        'publish_date': Timestamp.fromDate(date),
        'is_active': true,
        'imported_by': adminUid,
        'created_at': FieldValue.serverTimestamp(),
      });
      written++;
    }

    for (final c in bundle.challenges) {
      final dateStr = (c['scheduled_date'] ?? '').toString();
      final parsedDate = DateTime.tryParse(dateStr);
      final ref = firestore.collection('daily_challenges').doc();
      batch.set(ref, {
        'title': c['title'],
        'title_en': c['title_en'] ?? '',
        'description': c['description'] ?? '',
        'description_en': c['description_en'] ?? '',
        'type': c['type'] ?? 'general',
        'duration_minutes': c['duration_minutes'] ?? 5,
        'scheduled_date': dateStr.isNotEmpty ? dateStr : null,
        'publish_date': parsedDate != null ? Timestamp.fromDate(parsedDate) : null,
        'order': written,
        'is_active': true,
        'imported_by': adminUid,
      });
      written++;
    }

    for (final m in bundle.moodAdvice) {
      final moodId = (m['mood'] ?? '').toString().trim().toLowerCase();
      if (moodId.isEmpty) continue;
      final ref = firestore.collection('mood_advice').doc(moodId);
      batch.set(
        ref,
        {
          'advice': m['advice'],
          'advice_en': m['advice_en'] ?? '',
          'is_active': true,
          'updated_by': adminUid,
        },
        SetOptions(merge: true),
      );
      written++;
    }

    for (final n in bundle.notifications) {
      final date = DateTime.tryParse((n['date'] ?? '').toString()) ??
          DateTime.now().add(const Duration(hours: 2));
      final ref = firestore.collection('notification_campaigns').doc();
      batch.set(ref, {
        'title': n['title'],
        'body': n['body'],
        'segment': n['segment'] ?? 'all',
        'action_route': n['action_route'] ?? '/home',
        'scheduled_at': Timestamp.fromDate(date),
        'status': 'scheduled',
        'source': 'monthly_calendar_import',
        'created_by': adminUid,
        'created_at': FieldValue.serverTimestamp(),
      });
      written++;
    }

    if (written > 0) {
      await batch.commit();
    }
    return written;
  }

  /// Sample JSON template admins can copy and fill for a full month.
  static String sampleJsonTemplate(int year, int month) {
    final ym = '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
    return '''{
  "quotes": [
    {"date": "$ym-01", "text": "خطوة صغيرة كل يوم تصنع فرقاً كبيراً.", "author": "سند", "category": "عام"}
  ],
  "challenges": [
    {"date": "$ym-01", "title": "تنفس عميق لمدة ٣ دقائق", "description": "خذ نفساً بطيئاً ٤ ثوانٍ ثم زفيراً هادئاً.", "type": "breathing", "duration_minutes": 3}
  ],
  "mood_advice": [
    {"mood": "anxious", "advice": "توقف للحظة وتنفس ببطء، لست وحدك في هذا الشعور."}
  ],
  "notifications": [
    {"date": "$ym-01T09:00:00", "title": "صباح الهدوء", "body": "ابدأ يومك بتحدي اليوم في سند.", "segment": "all", "action_route": "/home"}
  ]
}''';
  }
}
