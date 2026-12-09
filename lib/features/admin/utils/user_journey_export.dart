import '../providers/user_journey_provider.dart';
import 'xlsx_builder.dart';
import 'xlsx_download_stub.dart'
    if (dart.library.js_interop) 'xlsx_download_web.dart';

/// Builds and downloads `.xlsx` Excel workbooks for every section of the
/// Admin User Journey analytics screen (and a full multi-sheet export).
class UserJourneyExcelExporter {
  UserJourneyExcelExporter._();

  static String _dateStamp() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static XlsxSheet overviewSheet(UserJourneyInsights data, {required bool isAr}) {
    final t = data.totals;
    final e = data.engagementSummary;
    return XlsxSheet(
      name: isAr ? 'ملخص عام' : 'Overview',
      rightToLeft: isAr,
      rows: [
        [
          isAr ? 'المؤشر' : 'Metric',
          isAr ? 'القيمة' : 'Value',
          isAr ? 'ملاحظات' : 'Notes',
        ],
        [isAr ? 'الفترة الزمنية (أيام)' : 'Window (days)', data.windowDays, data.timezone],
        [isAr ? 'إجمالي الحسابات المسجلة' : 'Total registered users', t.users, ''],
        [isAr ? 'مستخدمون جدد في الفترة' : 'New users in window', t.newUsers, ''],
        [isAr ? 'نشطون آخر 24 ساعة' : 'Active last 24h', t.active1d, ''],
        [isAr ? 'نشطون آخر 7 أيام' : 'Active last 7 days', t.active7d, ''],
        [isAr ? 'نشطون خلال الفترة' : 'Active in window', t.activeWindow, ''],
        [
          isAr ? 'إجمالي زيارات الشاشات المتتبعة' : 'Tracked screen visits',
          e.totalVisits,
          e.hasScreenTelemetry
              ? (isAr ? 'التتبع مفعّل' : 'Telemetry active')
              : (isAr ? 'بانتظار زيارات التطبيق المحدّث' : 'Awaiting updated app visits'),
        ],
        [
          isAr ? 'إجمالي الوقت المنقضي (دقيقة)' : 'Total dwell time (min)',
          e.totalTrackedMinutes,
          formatJourneyDuration(e.totalTrackedSeconds, isAr: isAr),
        ],
        [
          isAr ? 'متوسط الوقت لكل مستخدم نشط (ثانية)' : 'Avg dwell per user (sec)',
          e.avgSecondsPerActiveUser,
          formatJourneyDuration(e.avgSecondsPerActiveUser, isAr: isAr),
        ],
        [
          isAr ? 'القسم الأكثر استهلاكاً للوقت' : 'Top section by dwell time',
          isAr ? (e.topTimeSectionAr ?? '-') : (e.topTimeSectionEn ?? '-'),
          '',
        ],
      ],
    );
  }

  static XlsxSheet peakHoursSheet(UserJourneyInsights data, {required bool isAr}) {
    return XlsxSheet(
      name: isAr ? 'أوقات الذروة بالساعة' : 'Peak Hours (24h)',
      rightToLeft: isAr,
      rows: [
        [
          isAr ? 'الساعة (توقيت الرياض)' : 'Hour (Asia/Riyadh)',
          isAr ? 'عدد الدخول / النشاط' : 'Active User-Slots',
          isAr ? 'إجمالي وقت المكوث (ثانية)' : 'Dwell Time (sec)',
          isAr ? 'إجمالي وقت المكوث' : 'Dwell Time',
        ],
        for (final h in data.hourlyDistribution)
          [
            '${h.hour.toString().padLeft(2, '0')}:00',
            h.count,
            h.durationSeconds,
            formatJourneyDuration(h.durationSeconds, isAr: isAr),
          ],
      ],
    );
  }

  static XlsxSheet weekdaysSheet(UserJourneyInsights data, {required bool isAr}) {
    return XlsxSheet(
      name: isAr ? 'الأيام الأكثر نشاطاً' : 'Weekday Activity',
      rightToLeft: isAr,
      rows: [
        [
          isAr ? 'اليوم' : 'Weekday',
          isAr ? 'أيام المستخدمين النشطة' : 'Active User-Days',
          isAr ? 'وقت المكوث (ثانية)' : 'Dwell Time (sec)',
          isAr ? 'وقت المكوث' : 'Dwell Time',
        ],
        for (final d in data.weekdayDistribution)
          [
            d.label(isAr),
            d.count,
            d.durationSeconds,
            formatJourneyDuration(d.durationSeconds, isAr: isAr),
          ],
      ],
    );
  }

  static XlsxSheet sectionsSheet(UserJourneyInsights data, {required bool isAr}) {
    return XlsxSheet(
      name: isAr ? 'الأقسام والوقت المنقضي' : 'Sections & Time Spent',
      rightToLeft: isAr,
      rows: [
        [
          isAr ? 'القسم' : 'Section',
          isAr ? 'المستخدمون النشطون (الفترة)' : 'Active Users (Window)',
          isAr ? 'عدد الأنشطة (الفترة)' : 'Actions (Window)',
          isAr ? 'عدد الزيارات المتتبعة' : 'Tracked Visits',
          isAr ? 'إجمالي الوقت (ثانية)' : 'Total Dwell (sec)',
          isAr ? 'إجمالي الوقت' : 'Total Dwell',
          isAr ? 'متوسط وقت الزيارة (ثانية)' : 'Avg Dwell / Visit (sec)',
          isAr ? 'المستخدمون (منذ البداية)' : 'Users (All-Time)',
          isAr ? 'الأنشطة (منذ البداية)' : 'Actions (All-Time)',
        ],
        for (final s in data.sections)
          [
            s.label(isAr),
            s.uniqueUsers,
            s.events,
            s.visits,
            s.totalDurationSeconds,
            formatJourneyDuration(s.totalDurationSeconds, isAr: isAr),
            s.avgDurationSeconds,
            s.uniqueUsersAllTime,
            s.eventsAllTime,
          ],
      ],
    );
  }

  static XlsxSheet funnelAndOnboardingSheet(
    UserJourneyInsights data, {
    required bool isAr,
  }) {
    final rows = <List<Object?>>[
      [
        isAr ? 'مرحلة قمع التحويل' : 'Conversion Funnel Stage',
        isAr ? 'عدد المستخدمين' : 'Users',
        isAr ? 'النسبة من الإجمالي (%)' : '% of Total',
        isAr ? 'نسبة الانتقال من المرحلة السابقة (%)' : '% from Previous Stage',
      ],
      for (final f in data.funnel)
        [f.label(isAr), f.count, f.rateFromTotal, f.rateFromPrev],
      [],
      [
        isAr ? 'أول ميزة يجربها المستخدم الجديد' : 'First Feature Tried',
        isAr ? 'عدد المستخدمين' : 'Users',
        '',
        '',
      ],
      for (final ff in data.firstFeature) [ff.label(isAr), ff.users, '', ''],
    ];

    return XlsxSheet(
      name: isAr ? 'قمع التحويل والبداية' : 'Funnel & First Feature',
      rightToLeft: isAr,
      rows: rows,
    );
  }

  static XlsxSheet segmentsAndPlatformsSheet(
    UserJourneyInsights data, {
    required bool isAr,
  }) {
    final rows = <List<Object?>>[
      [
        isAr ? 'شريحة الاستهداف' : 'Targeting Segment',
        isAr ? 'عدد العملاء' : 'Users',
        isAr ? 'النسبة من المستخدمين (%)' : '% of Users',
        isAr ? 'أبرز الاهتمامات' : 'Top Interests',
        isAr ? 'الوصف والتوصية' : 'Description',
      ],
      for (final seg in data.segments)
        [
          seg.label(isAr),
          seg.count,
          seg.shareOfUsers,
          seg.topSections.map((t) => t.label(isAr)).join(isAr ? '، ' : ', '),
          seg.description(isAr),
        ],
      [],
      [
        isAr ? 'المنصة' : 'Platform',
        isAr ? 'المستخدمون' : 'Unique Users',
        isAr ? 'الزيارات' : 'Visits',
        isAr ? 'وقت المكوث (ثانية)' : 'Dwell (sec)',
        isAr ? 'وقت المكوث' : 'Dwell Time',
      ],
      for (final p in data.platforms)
        [
          p.label(isAr),
          p.uniqueUsers,
          p.visits,
          p.durationSeconds,
          formatJourneyDuration(p.durationSeconds, isAr: isAr),
        ],
    ];

    return XlsxSheet(
      name: isAr ? 'شرائح الاستهداف والمنصات' : 'Segments & Platforms',
      rightToLeft: isAr,
      rows: rows,
    );
  }

  static XlsxSheet topUsersSheet(
    UserJourneyInsights data, {
    required bool isAr,
  }) {
    return XlsxSheet(
      name: isAr ? 'الأكثر تفاعلاً' : 'Top Active Users',
      rightToLeft: isAr,
      rows: [
        [
          isAr ? 'الترتيب' : 'Rank',
          isAr ? 'الاسم' : 'Name',
          isAr ? 'أيام النشاط' : 'Active Days',
          isAr ? 'إجمالي الأنشطة' : 'Total Actions',
          isAr ? 'وقت المكوث (ثانية)' : 'Dwell (sec)',
          isAr ? 'القسم المفضل' : 'Top Section',
          isAr ? 'مشترك؟' : 'Premium',
          isAr ? 'حجز جلسة؟' : 'Booked',
          isAr ? 'آخر ظهور' : 'Last Seen',
        ],
        for (var i = 0; i < data.topUsers.length; i++)
          [
            i + 1,
            data.topUsers[i].name,
            data.topUsers[i].activeDays,
            data.topUsers[i].events,
            data.topUsers[i].totalDurationSeconds,
            data.sectionLabel(data.topUsers[i].topSectionKey, isAr),
            data.topUsers[i].isPremium
                ? (isAr ? 'نعم' : 'Yes')
                : (isAr ? 'لا' : 'No'),
            data.topUsers[i].hasBooked
                ? (isAr ? 'نعم' : 'Yes')
                : (isAr ? 'لا' : 'No'),
            data.topUsers[i].lastSeen ?? '',
          ],
      ],
    );
  }

  static XlsxSheet navigationPathsSheet(
    UserJourneyInsights data, {
    required bool isAr,
  }) {
    final nav = data.navigationFlow;
    final sess = nav.sessionStats;
    final arrow = isAr ? ' ← ' : ' -> ';
    final rows = <List<Object?>>[
      [
        isAr ? 'مؤشر الجلسات' : 'Session Metric',
        isAr ? 'القيمة' : 'Value',
        isAr ? 'تفاصيل' : 'Details',
        '',
        '',
      ],
      [
        isAr ? 'إجمالي الجلسات المتتبعة' : 'Total Tracked Sessions',
        sess.totalSessions,
        '',
        '',
        '',
      ],
      [
        isAr ? 'متوسط مدة الجلسة (ثانية)' : 'Avg Session Duration (sec)',
        sess.avgSessionDurationSeconds,
        formatJourneyDuration(sess.avgSessionDurationSeconds, isAr: isAr),
        '',
        '',
      ],
      [
        isAr ? 'متوسط الشاشات لكل جلسة' : 'Avg Screens / Session',
        sess.avgScreensPerSession,
        '',
        '',
        '',
      ],
      [],
      [
        isAr ? 'أول وجهة بعد الدخول' : 'First Destination After Entry',
        isAr ? 'الجلسات' : 'Sessions',
        isAr ? 'المستخدمون' : 'Unique Users',
        isAr ? 'النسبة (%)' : 'Share (%)',
        '',
      ],
      for (final f in nav.firstAfterEntry)
        [f.label(isAr), f.sessions, f.uniqueUsers, f.sharePct, ''],
      [],
      [
        isAr ? 'أكثر مسارات التنقل شيوعاً' : 'Top Multi-Step Paths',
        isAr ? 'الجلسات' : 'Sessions',
        isAr ? 'المستخدمون' : 'Unique Users',
        isAr ? 'متوسط المدة (ثانية)' : 'Avg Duration (sec)',
        isAr ? 'متوسط المدة' : 'Avg Duration',
      ],
      for (final p in nav.commonPaths)
        [
          p.stepLabels(isAr).join(arrow),
          p.sessions,
          p.uniqueUsers,
          p.avgDurationSeconds,
          formatJourneyDuration(p.avgDurationSeconds, isAr: isAr),
        ],
      [],
      [
        isAr ? 'من قسم' : 'From Section',
        isAr ? 'إلى قسم' : 'To Section',
        isAr ? 'عدد الانتقالات' : 'Transitions',
        isAr ? 'المستخدمون' : 'Unique Users',
        isAr ? 'النسبة من القسم المصدر (%)' : '% From Source',
      ],
      for (final tr in nav.transitions)
        [
          tr.fromLabel(isAr),
          tr.toLabel(isAr),
          tr.count,
          tr.uniqueUsers,
          tr.pctFromSource,
        ],
    ];

    return XlsxSheet(
      name: isAr ? 'مسارات التنقل والجلسات' : 'Navigation Paths',
      rightToLeft: isAr,
      rows: rows,
    );
  }

  static XlsxSheet aiReportSheet(
    UserJourneyAiReport report, {
    required bool isAr,
  }) {
    final lines = report.markdown
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    return XlsxSheet(
      name: isAr ? 'تقرير الذكاء الاصطناعي' : 'AI Analysis Report',
      rightToLeft: isAr,
      rows: [
        [
          isAr ? 'التقرير الشامل بالذكاء الاصطناعي' : 'AI Comprehensive Report',
          isAr ? 'المصدر: ${report.model}' : 'Model: ${report.model}',
        ],
        [
          isAr ? 'تاريخ التوليد' : 'Generated At',
          report.generatedAt,
        ],
        [],
        for (final line in lines) [line, ''],
      ],
    );
  }

  static Future<void> exportSingleSheet(
    XlsxSheet sheet,
    String filePrefix,
  ) async {
    final bytes = XlsxBuilder.buildWorkbook([sheet]);
    await saveXlsx(bytes, '${filePrefix}_${_dateStamp()}.xlsx');
  }

  static Future<void> exportPeakTimes(
    UserJourneyInsights data, {
    required bool isAr,
  }) async {
    final bytes = XlsxBuilder.buildWorkbook([
      peakHoursSheet(data, isAr: isAr),
      weekdaysSheet(data, isAr: isAr),
    ]);
    await saveXlsx(bytes, 'sanad_peak_times_${data.windowDays}d_${_dateStamp()}.xlsx');
  }

  static Future<void> exportFullWorkbook(
    UserJourneyInsights data, {
    required bool isAr,
    UserJourneyAiReport? aiReport,
  }) async {
    final sheets = <XlsxSheet>[
      overviewSheet(data, isAr: isAr),
      peakHoursSheet(data, isAr: isAr),
      weekdaysSheet(data, isAr: isAr),
      sectionsSheet(data, isAr: isAr),
      navigationPathsSheet(data, isAr: isAr),
      funnelAndOnboardingSheet(data, isAr: isAr),
      segmentsAndPlatformsSheet(data, isAr: isAr),
      topUsersSheet(data, isAr: isAr),
      if (aiReport != null && aiReport.markdown.isNotEmpty)
        aiReportSheet(aiReport, isAr: isAr),
    ];
    final bytes = XlsxBuilder.buildWorkbook(sheets);
    await saveXlsx(
      bytes,
      'sanad_user_journey_${data.windowDays}d_${_dateStamp()}.xlsx',
    );
  }
}
