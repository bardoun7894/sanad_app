import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/admin/providers/admin_provider.dart';
import 'package:sanad_app/features/admin/services/admin_chat_service.dart';

void main() {
  group('DashboardStats USD currency unification', () {
    test('formats revenue below 1000 in USD without SAR', () {
      const stats = DashboardStats(totalRevenue: 450);
      expect(stats.formattedRevenue, '\$450');
      expect(stats.formattedRevenue.contains('SAR'), isFalse);
    });

    test('formats revenue >= 1000 in USD compact k format', () {
      const stats = DashboardStats(totalRevenue: 2500);
      expect(stats.formattedRevenue, '\$2.5k');
      expect(stats.formattedRevenue.contains('SAR'), isFalse);
    });
  });

  group('Support chat priority & risk flag triage', () {
    test('ChatThread defaults priority to normal and riskFlag to false', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('support_chats').doc('u1').set({
        'user_email': 'u1@example.com',
        'user_name': 'Ahmad',
        'last_message': 'Hello',
        'last_message_time': Timestamp.now(),
        'unread_count_admin': 1,
      });

      final snap = await db.collection('support_chats').doc('u1').get();
      final thread = ChatThread.fromFirestore(snap);

      expect(thread.priority, 'normal');
      expect(thread.riskFlag, isFalse);
      expect(thread.isUrgentOrRisk, isFalse);
    });

    test('AdminChatService.updateThreadTriage persists priority and risk_flag', () async {
      final db = FakeFirebaseFirestore();
      final service = AdminChatService(firestore: db);

      await db.collection('support_chats').doc('u2').set({
        'user_email': 'u2@example.com',
        'user_name': 'Sara',
        'last_message': 'Need help urgently',
        'last_message_time': Timestamp.now(),
        'unread_count_admin': 1,
      });

      await service.updateThreadTriage(
        userId: 'u2',
        priority: 'urgent',
        riskFlag: true,
        riskNote: 'Escalated by admin',
        updatedBy: 'admin-1',
      );

      final snap = await db.collection('support_chats').doc('u2').get();
      final thread = ChatThread.fromFirestore(snap);

      expect(thread.priority, 'urgent');
      expect(thread.riskFlag, isTrue);
      expect(thread.riskNote, 'Escalated by admin');
      expect(thread.isUrgentOrRisk, isTrue);
    });
  });
}
