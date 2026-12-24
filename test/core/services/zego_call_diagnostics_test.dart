import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/services/zego_call_diagnostics.dart';
import 'package:sanad_app/core/services/zego_call_service.dart';

void main() {
  group('zegoErrorReason', () {
    test('extracts the real ZIM code and never leaks the user id or name', () {
      final reason = zegoErrorReason(
        code: 301001003,
        message:
            'id:secret-uid, name:Dr. Amna, exception:PlatformException(6000016, '
            'exceeded MAU, null, null), see docs',
      );
      expect(reason, 'zim_6000016');
    });

    test('falls back to the kit code when no ZIM code is present', () {
      expect(
        zegoErrorReason(code: 301003001, message: 'id:123456789, no exception'),
        'uikit_301003001',
      );
    });
  });

  group('ZegoCallService error diagnostics', () {
    late FakeFirebaseFirestore db;
    late bool sdkInitState;
    late ZegoCallService service;

    ZegoCallService build({
      required void Function() onInit,
      void Function()? onSend,
      bool initSucceeds = true,
    }) => ZegoCallService.forTest(
      firestore: db,
      sdkIsInit: () => sdkInitState,
      sdkInit: (_, __, ___, ____) async {
        sdkInitState = initSucceeds;
        onInit();
      },
      sdkUninit: () async => sdkInitState = false,
      sdkSend: ({
        required targetUserId,
        required targetUserName,
        required isVideoCall,
        required timeoutSeconds,
        required callID,
      }) async {
        onSend?.call();
        return false;
      },
    );

    void loginError() => service.recordSdkError(
      code: 301001003,
      message: 'exception:PlatformException(6000016, MAU, null, null)',
    );

    setUp(() {
      db = FakeFirebaseFirestore();
      sdkInitState = false;
    });

    test('records the login error although the SDK reports isInit', () async {
      service = build(onInit: loginError);
      await service.init(userId: 'therapist-1', userName: 'Dr. Amna');
      final doc = await db.collection('users').doc('therapist-1').get();
      expect(doc.data()?['zego_registration_error'], 'zim_6000016');
    });

    test('records the ZIM code instead of init_failed', () async {
      service = build(onInit: loginError, initSucceeds: false);
      await service.init(userId: 'therapist-1', userName: 'Dr. Amna');
      final doc = await db.collection('users').doc('therapist-1').get();
      expect(doc.data()?['zego_registered'], isFalse);
      expect(doc.data()?['zego_registration_error'], 'zim_6000016');
    });

    test('clears an old error after a clean login', () async {
      await db.collection('users').doc('therapist-1').set({
        'zego_registration_error': 'zim_6000016',
      });
      service = build(onInit: () {});
      await service.init(userId: 'therapist-1', userName: 'Dr. Amna');
      final doc = await db.collection('users').doc('therapist-1').get();
      expect(doc.data()?.containsKey('zego_registration_error'), isFalse);
    });

    test('writes failure_reason on a failed invite', () async {
      service = build(
        onInit: () {},
        onSend: () => service.recordSdkError(
          code: 301003001,
          message: 'exception:PlatformException(6000121, not login, null)',
        ),
      );
      await service.init(userId: 'therapist-1', userName: 'Dr. Amna');
      await service.sendCallInvitation(
        targetUserId: 'patient-1',
        targetUserName: 'Mohaned',
        callerUserId: 'therapist-1',
        callerName: 'Dr. Amna',
        callID: 'call-reason',
      );
      final doc = await db.collection('call_invites').doc('call-reason').get();
      expect(doc.data()?['status'], 'failed');
      expect(doc.data()?['failure_reason'], 'zim_6000121');
    });
  });
}
