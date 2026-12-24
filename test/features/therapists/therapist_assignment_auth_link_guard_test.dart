import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sanad_app/features/therapist_chat/models/therapist_chat.dart';
import 'package:sanad_app/features/therapist_chat/services/therapist_chat_service.dart';
import 'package:sanad_app/features/therapists/providers/therapist_assignment_provider.dart';

class _MockTherapistChatService extends Mock implements TherapistChatService {}

class _FakeChatThread extends Fake implements TherapistChatThread {}

TherapistChatThread _fakeThread({
  String therapistId = 'auth-uid-therapist',
  String userId = 'user-1',
}) {
  final now = DateTime.now();
  return TherapistChatThread(
    chatId: TherapistChatThread.generateChatId(therapistId, userId),
    therapistId: therapistId,
    userId: userId,
    therapistName: 'Dr. Linked',
    userName: 'Alice',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeChatThread());
    registerFallbackValue(ChatSource.direct);
  });

  group('Unlinked therapist assignment guard (linkTherapistToAuth)', () {
    late FakeFirebaseFirestore db;
    late _MockTherapistChatService chatService;
    late TherapistAssignmentNotifier sut;

    setUp(() {
      db = FakeFirebaseFirestore();
      chatService = _MockTherapistChatService();
      sut = TherapistAssignmentNotifier(
        firestore: db,
        chatService: chatService,
      );
    });

    test(
      'rejects therapist with auth_linked=false with zero side effects',
      () async {
        await db.collection('therapists').doc('random-doc-id').set({
          'id': 'random-doc-id',
          'name': 'Dr. Unlinked',
          'approval_status': 'approved',
          'auth_linked': false,
        });
        await db.collection('users').doc('user-1').set({
          'id': 'user-1',
          'display_name': 'Alice',
          'locale': 'ar',
        });

        final before = Map<String, dynamic>.from(
          (await db.collection('users').doc('user-1').get()).data() ?? {},
        );

        final result = await sut.assignTherapist(
          userId: 'user-1',
          therapistId: 'random-doc-id',
          therapistName: 'Dr. Unlinked',
          actorUid: 'admin-1',
          actorName: 'Admin',
          triggeredBy: 'admin',
        );

        expect(result, isA<AssignmentValidationError>());
        expect(
          (result as AssignmentValidationError).reason,
          'therapist_not_auth_linked',
        );
        expect(
          (await db.collection('users').doc('user-1').get()).data(),
          equals(before),
        );
        expect((await db.collection('activity_logs').get()).docs, isEmpty);
      },
    );

    test('allows therapist with auth_linked=true', () async {
      await db.collection('therapists').doc('auth-uid-therapist').set({
        'id': 'auth-uid-therapist',
        'name': 'Dr. Linked',
        'approval_status': 'approved',
        'auth_linked': true,
      });
      await db.collection('users').doc('user-1').set({
        'id': 'user-1',
        'display_name': 'Alice',
        'locale': 'ar',
      });

      final thread = _fakeThread();
      when(
        () => chatService.getOrCreateChat(
          therapistId: any(named: 'therapistId'),
          userId: any(named: 'userId'),
          therapistName: any(named: 'therapistName'),
          userName: any(named: 'userName'),
          therapistPhotoUrl: any(named: 'therapistPhotoUrl'),
          userPhotoUrl: any(named: 'userPhotoUrl'),
          source: any(named: 'source'),
        ),
      ).thenAnswer((_) async => thread);
      when(() => chatService.chatHasMessages(any()))
          .thenAnswer((_) async => true);

      final result = await sut.assignTherapist(
        userId: 'user-1',
        therapistId: 'auth-uid-therapist',
        therapistName: 'Dr. Linked',
        actorUid: 'admin-1',
        actorName: 'Admin',
        triggeredBy: 'admin',
      );

      expect(result, isA<AssignmentSuccess>());
    });

    test('localizeAssignmentError returns Arabic, English, and French messages', () {
      final ar = localizeAssignmentError(
        'therapist_not_auth_linked',
        locale: 'ar',
      );
      final en = localizeAssignmentError(
        'therapist_not_auth_linked',
        locale: 'en',
      );
      final fr = localizeAssignmentError(
        'therapist_not_auth_linked',
        locale: 'fr',
      );
      expect(ar, contains('ربط الحساب'));
      expect(en, contains('Link to Auth'));
      expect(fr, contains('Lier le compte'));
    });
  });
}
