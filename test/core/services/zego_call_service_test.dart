import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/services/zego_call_service.dart';

void main() {
  group('localizeZegoCallMessage', () {
    test('returns non-empty localized strings for ar (default), en, fr', () {
      for (final key in ZegoCallMessageKey.values) {
        final ar = localizeZegoCallMessage(key);
        final en = localizeZegoCallMessage(key, locale: 'en');
        final fr = localizeZegoCallMessage(key, locale: 'fr');
        expect(ar, isNotEmpty);
        expect(en, isNotEmpty);
        expect(fr, isNotEmpty);
        expect(ar, isNot(equals(en)));
      }
    });
  });

  group('ZegoCallService.sendCallInvitation', () {
    test('returns Arabic web-unsupported error on web without SDK calls', () async {
      var initCalls = 0;
      var sendCalls = 0;
      final service = ZegoCallService.forTest(
        firestore: FakeFirebaseFirestore(),
        isWeb: true,
        sdkIsInit: () => false,
        sdkInit: (_, __, ___, ____) async => initCalls++,
        sdkSend: ({
          required targetUserId,
          required targetUserName,
          required isVideoCall,
          required timeoutSeconds,
          required callID,
        }) async {
          sendCalls++;
          return true;
        },
      );

      final result = await service.sendCallInvitation(
        targetUserId: 'patient-1',
        targetUserName: 'Patient',
        callerUserId: 'therapist-1',
        callerName: 'Therapist',
        locale: 'ar',
      );

      expect(result.ok, isFalse);
      expect(
        result.error,
        localizeZegoCallMessage(ZegoCallMessageKey.webUnsupported, locale: 'ar'),
      );
      expect(initCalls, 0);
      expect(sendCalls, 0);
    });

    test('auto-reinits on mobile when !isRegistered before sending', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('patient-1').set({'zego_registered': true});

      var sdkInitState = false;
      var initCalls = 0;
      var sendCalls = 0;

      final service = ZegoCallService.forTest(
        firestore: db,
        isWeb: false,
        sdkIsInit: () => sdkInitState,
        sdkInit: (_, __, ___, ____) async {
          initCalls++;
          sdkInitState = true;
        },
        sdkSend: ({
          required targetUserId,
          required targetUserName,
          required isVideoCall,
          required timeoutSeconds,
          required callID,
        }) async {
          sendCalls++;
          return true;
        },
      );

      expect(service.isRegistered, isFalse);

      final result = await service.sendCallInvitation(
        targetUserId: 'patient-1',
        targetUserName: 'Patient',
        callerUserId: 'therapist-1',
        callerName: 'Dr. Amna',
        callID: 'call-auto-reinit',
        chatId: 'therapist-1_patient-1',
        locale: 'ar',
      );

      expect(result.ok, isTrue);
      expect(result.error, isNull);
      expect(result.warning, isNull);
      expect(initCalls, 1);
      expect(sendCalls, 1);
      expect(service.isRegistered, isTrue);

      final therapistDoc = await db.collection('users').doc('therapist-1').get();
      expect(therapistDoc.data()?['zego_registered'], isTrue);

      final inviteDoc =
          await db.collection('call_invites').doc('call-auto-reinit').get();
      expect(inviteDoc.exists, isTrue);
      expect(inviteDoc.data()?['status'], 'ringing');
    });

    test('returns Arabic notReady when auto-reinit fails', () async {
      final db = FakeFirebaseFirestore();
      var initAttempts = 0;
      var sendCalls = 0;

      final service = ZegoCallService.forTest(
        firestore: db,
        isWeb: false,
        sdkIsInit: () => false,
        sdkInit: (_, __, ___, ____) async {
          initAttempts++;
        },
        sdkSend: ({
          required targetUserId,
          required targetUserName,
          required isVideoCall,
          required timeoutSeconds,
          required callID,
        }) async {
          sendCalls++;
          return true;
        },
      );

      final result = await service.sendCallInvitation(
        targetUserId: 'patient-1',
        targetUserName: 'Patient',
        callerUserId: 'therapist-1',
        callerName: 'Dr. Amna',
        locale: 'ar',
      );

      expect(result.ok, isFalse);
      expect(
        result.error,
        localizeZegoCallMessage(ZegoCallMessageKey.notReady, locale: 'ar'),
      );
      expect(initAttempts, 3);
      expect(sendCalls, 0);

      final therapistDoc = await db.collection('users').doc('therapist-1').get();
      expect(therapistDoc.data()?['zego_registered'], isFalse);
      expect(therapistDoc.data()?['zego_registration_error'], 'init_failed');
    });

    test(
      'forces one-shot reinit and retries when active session send() returns false (stale ZIM session)',
      () async {
        final db = FakeFirebaseFirestore();
        await db.collection('users').doc('patient-1').set({'zego_registered': true});

        var sdkInitState = false;
        var initCalls = 0;
        var uninitCalls = 0;
        var sendCalls = 0;

        final service = ZegoCallService.forTest(
          firestore: db,
          isWeb: false,
          sdkIsInit: () => sdkInitState,
          sdkInit: (_, __, ___, ____) async {
            initCalls++;
            sdkInitState = true;
          },
          sdkUninit: () {
            uninitCalls++;
            sdkInitState = false;
          },
          sdkSend: ({
            required targetUserId,
            required targetUserName,
            required isVideoCall,
            required timeoutSeconds,
            required callID,
          }) async {
            sendCalls++;
            // First send fails on stale ZIM session; retry after force reinit succeeds.
            return sendCalls >= 2;
          },
        );

        await service.init(userId: 'therapist-1', userName: 'Dr. Mohamed');
        expect(initCalls, 1);

        final result = await service.sendCallInvitation(
          targetUserId: 'patient-1',
          targetUserName: 'Mohaned',
          callerUserId: 'therapist-1',
          callerName: 'Dr. Mohamed',
          callID: 'call-stale-recovered',
          locale: 'ar',
        );

        expect(result.ok, isTrue);
        expect(result.error, isNull);
        expect(uninitCalls, 1);
        expect(initCalls, 2);
        expect(sendCalls, 2);

        final inviteDoc =
            await db.collection('call_invites').doc('call-stale-recovered').get();
        expect(inviteDoc.data()?['status'], 'ringing');
      },
    );

    test(
      'marks call_invites failed and returns Arabic error when retry also returns false',
      () async {
        final db = FakeFirebaseFirestore();
        await db.collection('users').doc('patient-1').set({'zego_registered': true});

        var sdkInitState = false;
        var initCalls = 0;
        var sendCalls = 0;

        final service = ZegoCallService.forTest(
          firestore: db,
          isWeb: false,
          sdkIsInit: () => sdkInitState,
          sdkInit: (_, __, ___, ____) async {
            initCalls++;
            sdkInitState = true;
          },
          sdkUninit: () {
            sdkInitState = false;
          },
          sdkSend: ({
            required targetUserId,
            required targetUserName,
            required isVideoCall,
            required timeoutSeconds,
            required callID,
          }) async {
            sendCalls++;
            return false;
          },
        );

        await service.init(userId: 'therapist-1', userName: 'Dr. Mohamed');

        final result = await service.sendCallInvitation(
          targetUserId: 'patient-1',
          targetUserName: 'Mohaned',
          callerUserId: 'therapist-1',
          callerName: 'Dr. Mohamed',
          callID: 'call-still-failed',
          locale: 'ar',
        );

        expect(result.ok, isFalse);
        expect(
          result.error,
          localizeZegoCallMessage(
            ZegoCallMessageKey.invitationRejected,
            locale: 'ar',
          ),
        );
        expect(initCalls, 2);
        expect(sendCalls, 2);

        final inviteDoc =
            await db.collection('call_invites').doc('call-still-failed').get();
        expect(inviteDoc.data()?['status'], 'failed');
        expect(inviteDoc.data()?['ended_at'], isNotNull);
      },
    );

    test('surfaces Arabic reachability warning when callee zego_registered is false', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('patient-off').set({'zego_registered': false});

      var sdkInitState = false;
      final service = ZegoCallService.forTest(
        firestore: db,
        isWeb: false,
        sdkIsInit: () => sdkInitState,
        sdkInit: (_, __, ___, ____) async {
          sdkInitState = true;
        },
        sdkSend: ({
          required targetUserId,
          required targetUserName,
          required isVideoCall,
          required timeoutSeconds,
          required callID,
        }) async => true,
      );

      final result = await service.sendCallInvitation(
        targetUserId: 'patient-off',
        targetUserName: 'Offline User',
        callerUserId: 'therapist-1',
        callerName: 'Dr. Amna',
        locale: 'ar',
      );

      expect(result.ok, isTrue);
      expect(
        result.warning,
        localizeZegoCallMessage(
          ZegoCallMessageKey.calleeUnreachable,
          locale: 'ar',
        ),
      );
    });
  });
}
