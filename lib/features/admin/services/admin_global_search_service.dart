import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../therapist_portal/models/therapist_profile.dart';
import '../providers/admin_user_predicates.dart';

enum SearchResultType {
  patient,
  clinician,
  appointment,
  content,
  quote,
  officialPost,
  chat,
  page,
}

class SearchResult {
  final String id;
  final String title;
  final String subtitle;
  final SearchResultType type;
  final String route;
  final Object? extra;
  final int score;

  const SearchResult({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.route,
    this.extra,
    this.score = 0,
  });
}

class _AdminPageEntry {
  final String id;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final String route;
  final List<String> keywords;

  const _AdminPageEntry({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.route,
    required this.keywords,
  });
}

const List<_AdminPageEntry> _kAdminPages = [
  _AdminPageEntry(
    id: 'page_dashboard',
    titleAr: 'لوحة التحكم الرئيسية',
    titleEn: 'Dashboard',
    subtitleAr: 'المؤشرات والمهام اليومية',
    subtitleEn: 'KPIs & Daily Tasks',
    route: '/admin',
    keywords: ['dashboard', 'home', 'الرئيسية', 'لوحة التحكم', 'المهام'],
  ),
  _AdminPageEntry(
    id: 'page_users',
    titleAr: 'إدارة المستخدمين',
    titleEn: 'Users Directory',
    subtitleAr: 'الحسابات، الملفات، والاشتراكات',
    subtitleEn: 'Accounts, profiles & plans',
    route: '/admin/users',
    keywords: ['users', 'patients', 'مستخدمين', 'عملاء', 'حسابات'],
  ),
  _AdminPageEntry(
    id: 'page_therapists',
    titleAr: 'إدارة الأخصائيين',
    titleEn: 'Therapists',
    subtitleAr: 'اعتماد الأخصائيين والملفات السريرية',
    subtitleEn: 'Approvals & clinician profiles',
    route: '/admin/therapists',
    keywords: ['therapists', 'clinicians', 'doctors', 'أخصائيين', 'معالجين'],
  ),
  _AdminPageEntry(
    id: 'page_bookings',
    titleAr: 'الحجوزات والجلسات',
    titleEn: 'Bookings & Sessions',
    subtitleAr: 'جدول المواعيد والجلسات',
    subtitleEn: 'Appointments schedule',
    route: '/admin/bookings',
    keywords: ['bookings', 'sessions', 'appointments', 'حجوزات', 'جلسات', 'مواعيد'],
  ),
  _AdminPageEntry(
    id: 'page_payments',
    titleAr: 'المدفوعات والتحقق',
    titleEn: 'Payments & Verification',
    subtitleAr: 'التحويلات وبوابات الدفع',
    subtitleEn: 'Transfers & payment gateways',
    route: '/admin/payments',
    keywords: ['payments', 'billing', 'paypal', 'freemius', 'مدفوعات', 'دفع', 'تحويلات'],
  ),
  _AdminPageEntry(
    id: 'page_cms_content',
    titleAr: 'المقالات والتمارين والفيديوهات',
    titleEn: 'CMS Content',
    subtitleAr: 'إدارة المحتوى والمسودات',
    subtitleEn: 'Articles, exercises & drafts',
    route: '/admin/cms/content',
    keywords: ['cms', 'content', 'articles', 'exercises', 'محتوى', 'مقالات', 'تمارين', 'مسودة'],
  ),
  _AdminPageEntry(
    id: 'page_cms_quotes',
    titleAr: 'النصائح والاقتباسات اليومية',
    titleEn: 'Daily Quotes',
    subtitleAr: 'جدولة نصائح الصفحة الرئيسية',
    subtitleEn: 'Daily tips schedule',
    route: '/admin/cms/quotes',
    keywords: ['quotes', 'tips', 'نصائح', 'اقتباسات', 'يومية'],
  ),
  _AdminPageEntry(
    id: 'page_cms_challenges',
    titleAr: 'التحديات اليومية',
    titleEn: 'Daily Challenges',
    subtitleAr: 'إدارة تحديات التطبيق',
    subtitleEn: 'App challenges manager',
    route: '/admin/cms/challenges',
    keywords: ['challenges', 'تحديات', 'تحدي'],
  ),
  _AdminPageEntry(
    id: 'page_official_posts',
    titleAr: 'منشورات سند الرسمية',
    titleEn: 'Official Sanad Posts',
    subtitleAr: 'نشر ومتابعة المحتوى الرسمي بالمجتمع',
    subtitleEn: 'Official community broadcasts',
    route: '/admin/community/official-posts',
    keywords: ['official', 'posts', 'منشورات', 'رسمية', 'سند'],
  ),
  _AdminPageEntry(
    id: 'page_community',
    titleAr: 'إشراف المجتمع والبلاغات',
    titleEn: 'Community Moderation',
    subtitleAr: 'مراجعة المنشورات والبلاغات',
    subtitleEn: 'Reports & moderation queue',
    route: '/admin/community',
    keywords: ['community', 'moderation', 'reports', 'مجتمع', 'بلاغات'],
  ),
  _AdminPageEntry(
    id: 'page_notifications',
    titleAr: 'استوديو الإشعارات',
    titleEn: 'Notifications Studio',
    subtitleAr: 'إرسال الحملات والإشعارات الموجهة',
    subtitleEn: 'Push campaigns & broadcasts',
    route: '/admin/notifications',
    keywords: ['notifications', 'push', 'broadcast', 'إشعارات', 'حملات', 'تنبيهات'],
  ),
  _AdminPageEntry(
    id: 'page_support_chat',
    titleAr: 'دعم ومحادثات المستخدمين',
    titleEn: 'Support Inbox',
    subtitleAr: 'الرسائل المباشرة وتذاكر الدعم',
    subtitleEn: 'Live user support messages',
    route: '/admin/support-chat',
    keywords: ['chat', 'support', 'inbox', 'messages', 'دعم', 'محادثات', 'رسائل'],
  ),
  _AdminPageEntry(
    id: 'page_analytics',
    titleAr: 'التحليلات والتقارير',
    titleEn: 'Analytics & Reports',
    subtitleAr: 'أداء المحتوى والنمو والتفاعل',
    subtitleEn: 'Content engagement & KPIs',
    route: '/admin/analytics',
    keywords: ['analytics', 'reports', 'kpi', 'تحليلات', 'تقارير', 'إحصائيات'],
  ),
  _AdminPageEntry(
    id: 'page_data_audit',
    titleAr: 'إدارة البيانات والصلاحيات وسجل التدقيق',
    titleEn: 'Data, RBAC & Audit Log',
    subtitleAr: 'التصدير ومصفوفة الصلاحيات والسجلات',
    subtitleEn: 'Exports, permissions & audit trail',
    route: '/admin/data-management',
    keywords: ['data', 'rbac', 'audit', 'logs', 'permissions', 'صلاحيات', 'تدقيق', 'سجل', 'بيانات'],
  ),
  _AdminPageEntry(
    id: 'page_settings',
    titleAr: 'إعدادات النظام وبوابات الدفع',
    titleEn: 'System Settings',
    subtitleAr: 'وضع الصيانة، المفاتيح، وبوابات الدفع',
    subtitleEn: 'Maintenance, API keys & gateways',
    route: '/admin/settings',
    keywords: ['settings', 'config', 'maintenance', 'api', 'إعدادات', 'صيانة', 'مفاتيح'],
  ),
];

/// Unified admin-wide search across pages, users, therapists, bookings,
/// CMS content, daily quotes, official posts, and support chats.
class AdminGlobalSearchService {
  static String normalizeQuery(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Pure match score helper (0 = no match, higher = stronger match).
  static int matchScore(String normalizedQuery, Iterable<String> fields) {
    if (normalizedQuery.isEmpty) return 0;
    int best = 0;
    for (final raw in fields) {
      final norm = normalizeQuery(raw);
      if (norm.isEmpty) continue;
      if (norm == normalizedQuery) {
        best = best < 100 ? 100 : best;
      } else if (norm.startsWith(normalizedQuery)) {
        best = best < 80 ? 80 : best;
      } else if (norm.contains(normalizedQuery)) {
        best = best < 50 ? 50 : best;
      }
    }
    return best;
  }

  /// Pure helper to search static admin navigation pages.
  static List<SearchResult> searchPages(String query, {bool isAr = true}) {
    final norm = normalizeQuery(query);
    if (norm.isEmpty) return const [];
    final out = <SearchResult>[];
    for (final page in _kAdminPages) {
      final score = matchScore(norm, [
        page.titleAr,
        page.titleEn,
        page.subtitleAr,
        page.subtitleEn,
        ...page.keywords,
      ]);
      if (score > 0) {
        out.add(
          SearchResult(
            id: page.id,
            title: isAr ? page.titleAr : page.titleEn,
            subtitle: isAr ? page.subtitleAr : page.subtitleEn,
            type: SearchResultType.page,
            route: page.route,
            score: score + 5,
          ),
        );
      }
    }
    out.sort((a, b) => b.score.compareTo(a.score));
    return out.take(3).toList();
  }

  static Future<List<SearchResult>> searchAll({
    required String query,
    required bool isAr,
    FirebaseFirestore? firestore,
    int maxResults = 15,
  }) async {
    final norm = normalizeQuery(query);
    if (norm.isEmpty) return const [];

    final db = firestore ?? FirebaseFirestore.instance;
    final pageMatches = searchPages(query, isAr: isAr);

    Future<QuerySnapshot<Map<String, dynamic>>?> safeGet(
      Query<Map<String, dynamic>> q,
    ) async {
      try {
        return await q.get().timeout(const Duration(seconds: 6));
      } catch (e) {
        debugPrint('[GlobalSearch] query skipped: $e');
        return null;
      }
    }

    final snaps = await Future.wait([
      safeGet(db.collection('users').limit(150)),
      safeGet(db.collection('therapists').limit(100)),
      safeGet(db.collection('bookings').limit(100)),
      safeGet(db.collection('content').limit(100)),
      safeGet(db.collection('daily_quotes').limit(60)),
      safeGet(
        db
            .collection('posts')
            .where('post_source', isEqualTo: 'sanad_official')
            .limit(60),
      ),
      safeGet(db.collection('support_chats').limit(50)),
    ]);

    final results = <SearchResult>[...pageMatches];

    // 1. Users
    final usersSnap = snaps[0];
    if (usersSnap != null) {
      for (final doc in usersSnap.docs) {
        final data = doc.data();
        if (isDeletedUserData(data) ||
            isDemoUser(data) ||
            isGuestUserData(data)) {
          continue;
        }
        final name = (data['name'] ?? data['display_name'] ?? '').toString();
        final email = (data['email'] ?? '').toString();
        final phone = (data['phone'] ?? data['phone_number'] ?? '').toString();
        final score = matchScore(norm, [name, email, phone, doc.id]);
        if (score > 0) {
          results.add(
            SearchResult(
              id: doc.id,
              title: name.trim().isNotEmpty
                  ? name.trim()
                  : (email.isNotEmpty
                        ? email
                        : (isAr ? 'مستخدم غير مسمى' : 'Unnamed User')),
              subtitle: email.isNotEmpty ? email : doc.id,
              type: SearchResultType.patient,
              route: '/admin/users/${doc.id}',
              score: score,
            ),
          );
        }
      }
    }

    // 2. Therapists
    final therapistsSnap = snaps[1];
    if (therapistsSnap != null) {
      for (final doc in therapistsSnap.docs) {
        final data = doc.data();
        final name = (data['name'] ?? '').toString();
        final title = (data['title'] ?? '').toString();
        final specialty = (data['specialty'] ?? '').toString();
        final score = matchScore(norm, [name, title, specialty, doc.id]);
        if (score > 0) {
          TherapistProfile? profile;
          try {
            profile = TherapistProfile.fromFirestore(doc);
          } catch (_) {}
          results.add(
            SearchResult(
              id: doc.id,
              title: name.trim().isNotEmpty
                  ? name.trim()
                  : (isAr ? 'أخصائي' : 'Therapist'),
              subtitle: title.trim().isNotEmpty
                  ? title.trim()
                  : (specialty.isNotEmpty
                        ? specialty
                        : (isAr ? 'أخصائي نفسي' : 'Therapist')),
              type: SearchResultType.clinician,
              route: '/admin/therapists/${doc.id}',
              extra: profile,
              score: score,
            ),
          );
        }
      }
    }

    // 3. Bookings
    final bookingsSnap = snaps[2];
    if (bookingsSnap != null) {
      for (final doc in bookingsSnap.docs) {
        final data = doc.data();
        final clientName =
            (data['client_name'] ?? data['user_name'] ?? '').toString();
        final therapistName = (data['therapist_name'] ?? '').toString();
        final status = (data['status'] ?? '').toString();
        final score = matchScore(norm, [
          clientName,
          therapistName,
          status,
          doc.id,
        ]);
        if (score > 0) {
          results.add(
            SearchResult(
              id: doc.id,
              title: clientName.isNotEmpty
                  ? '$clientName • $therapistName'
                  : (isAr ? 'حجز #${doc.id.substring(0, 6)}' : 'Booking #${doc.id.substring(0, 6)}'),
              subtitle: isAr ? 'الحالة: $status' : 'Status: $status',
              type: SearchResultType.appointment,
              route: '/admin/bookings',
              score: score - 5,
            ),
          );
        }
      }
    }

    // 4. CMS Content
    final contentSnap = snaps[3];
    if (contentSnap != null) {
      for (final doc in contentSnap.docs) {
        final data = doc.data();
        final title = (data['title'] ?? '').toString();
        final category = (data['category'] ?? '').toString();
        final type = (data['type'] ?? '').toString();
        final isPublished = data['is_published'] != false;
        final score = matchScore(norm, [title, category, type]);
        if (score > 0) {
          results.add(
            SearchResult(
              id: doc.id,
              title: title.isNotEmpty ? title : doc.id,
              subtitle:
                  '$category • ${isPublished ? (isAr ? 'منشور' : 'Published') : (isAr ? 'مسودة' : 'Draft')}',
              type: SearchResultType.content,
              route: '/admin/cms/content',
              score: score,
            ),
          );
        }
      }
    }

    // 5. Daily Quotes
    final quotesSnap = snaps[4];
    if (quotesSnap != null) {
      for (final doc in quotesSnap.docs) {
        final data = doc.data();
        final text = (data['text'] ?? '').toString();
        final author = (data['author'] ?? '').toString();
        final score = matchScore(norm, [text, author]);
        if (score > 0) {
          results.add(
            SearchResult(
              id: doc.id,
              title: text.length > 72 ? '${text.substring(0, 72)}…' : text,
              subtitle: author.isNotEmpty
                  ? author
                  : (isAr ? 'نصيحة يومية' : 'Daily Quote'),
              type: SearchResultType.quote,
              route: '/admin/cms/quotes',
              score: score - 5,
            ),
          );
        }
      }
    }

    // 6. Official Posts
    final postsSnap = snaps[5];
    if (postsSnap != null) {
      for (final doc in postsSnap.docs) {
        final data = doc.data();
        final content = (data['content'] ?? '').toString();
        final author = (data['author_name'] ?? '').toString();
        final score = matchScore(norm, [content, author]);
        if (score > 0) {
          results.add(
            SearchResult(
              id: doc.id,
              title: content.length > 72
                  ? '${content.substring(0, 72)}…'
                  : content,
              subtitle: isAr ? 'منشور سند الرسمي' : 'Official Sanad Post',
              type: SearchResultType.officialPost,
              route: '/admin/community/official-posts',
              score: score - 5,
            ),
          );
        }
      }
    }

    // 7. Support Chats
    final chatsSnap = snaps[6];
    if (chatsSnap != null) {
      for (final doc in chatsSnap.docs) {
        final data = doc.data();
        final userName = (data['user_name'] ?? '').toString();
        final userEmail = (data['user_email'] ?? '').toString();
        final lastMsg = (data['last_message'] ?? '').toString();
        final score = matchScore(norm, [userName, userEmail, lastMsg, doc.id]);
        if (score > 0) {
          results.add(
            SearchResult(
              id: doc.id,
              title: userName.isNotEmpty
                  ? userName
                  : (isAr ? 'محادثة دعم' : 'Support Chat'),
              subtitle: lastMsg.isNotEmpty ? lastMsg : userEmail,
              type: SearchResultType.chat,
              route: '/admin/support-chat',
              score: score - 5,
            ),
          );
        }
      }
    }

    results.sort((a, b) => b.score.compareTo(a.score));
    return results.take(maxResults).toList();
  }
}
