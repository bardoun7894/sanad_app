import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/services/notification_routing.dart';
import 'package:sanad_app/core/theme/app_colors.dart';
import 'package:sanad_app/core/theme/app_theme.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/subscription/providers/feature_gating_provider.dart';
import 'package:sanad_app/features/therapist_chat/models/therapist_chat.dart';
import 'package:sanad_app/features/therapist_chat/models/therapist_message.dart';
import 'package:sanad_app/features/therapist_chat/providers/therapist_chat_access_provider.dart';
import 'package:sanad_app/features/therapist_chat/providers/therapist_chat_provider.dart';
import 'package:sanad_app/features/therapist_chat/screens/therapist_chat_detail_screen.dart';
import 'package:sanad_app/features/therapist_chat/screens/user_therapist_chat_screen.dart';
import 'package:sanad_app/features/therapist_chat/services/therapist_chat_service.dart';

class _FakeAuthNotifier extends StateNotifier<AuthState>
    implements AuthNotifier {
  _FakeAuthNotifier()
    : super(const AuthState(status: AuthStatus.unauthenticated));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

TherapistChatThread _sampleThread({
  String therapistId = 'therapist1',
  String userId = 'patient1',
}) {
  return TherapistChatThread(
    chatId: '${therapistId}_$userId',
    therapistId: therapistId,
    userId: userId,
    therapistName: 'أ. آمنة الشيخ',
    userName: 'مهند جونيور',
    createdAt: DateTime(2026, 12, 24, 12, 0),
    updatedAt: DateTime(2026, 12, 24, 12, 35),
  );
}

BoxDecoration _bubbleDecoration(WidgetTester tester, String keyName) {
  final container = tester.widget<Container>(find.byKey(ValueKey(keyName)));
  return container.decoration! as BoxDecoration;
}

Row _bubbleRow(WidgetTester tester, String keyName) {
  return tester.widget<Row>(
    find.ancestor(of: find.byKey(ValueKey(keyName)), matching: find.byType(Row)).first,
  );
}

void main() {
  group('SenderType parsing & participant reconciliation', () {
    test('SenderTypeX.fromString handles case, whitespace, aliases, and fallback', () {
      expect(SenderTypeX.fromString('therapist'), SenderType.therapist);
      expect(SenderTypeX.fromString('  THERAPIST '), SenderType.therapist);
      expect(SenderTypeX.fromString('doctor'), SenderType.therapist);
      expect(SenderTypeX.fromString('specialist'), SenderType.therapist);
      expect(SenderTypeX.fromString('system'), SenderType.system);
      expect(SenderTypeX.fromString(' SYSTEM '), SenderType.system);
      expect(SenderTypeX.fromString('user'), SenderType.user);
      expect(SenderTypeX.fromString('patient'), SenderType.user);
      expect(SenderTypeX.fromString('client'), SenderType.user);
      expect(SenderTypeX.fromString(null), SenderType.user);
      expect(SenderTypeX.fromString('unknown'), SenderType.user);
    });

    test('resolvedSenderType fixes corrupted therapist message tagged as user', () {
      final corruptedTherapistMsg = TherapistMessage(
        id: 'm1',
        senderId: 'therapist1',
        senderName: 'أ. آمنة الشيخ',
        senderType: SenderType.user,
        content: 'السلام عليكم',
        timestamp: DateTime(2026, 12, 24, 12, 36),
      );

      expect(
        corruptedTherapistMsg.resolvedSenderType(
          therapistId: 'therapist1',
          userId: 'patient1',
        ),
        SenderType.therapist,
      );
    });

    test('resolvedSenderType fixes corrupted patient message tagged as therapist', () {
      final corruptedPatientMsg = TherapistMessage(
        id: 'm2',
        senderId: 'patient1',
        senderName: 'مهند',
        senderType: SenderType.therapist,
        content: 'أهلاً دكتورة',
        timestamp: DateTime(2026, 12, 24, 12, 37),
      );

      expect(
        corruptedPatientMsg.resolvedSenderType(
          therapistId: 'therapist1',
          userId: 'patient1',
        ),
        SenderType.user,
      );
    });

    test('resolvedSenderType preserves senderType for self-test chat and system messages', () {
      final selfMsg = TherapistMessage(
        id: 'm3',
        senderId: 'sameUid',
        senderType: SenderType.therapist,
        content: 'Self test',
        timestamp: DateTime(2026, 12, 24, 12, 0),
      );
      expect(
        selfMsg.resolvedSenderType(therapistId: 'sameUid', userId: 'sameUid'),
        SenderType.therapist,
      );

      final sysMsg = TherapistMessage(
        id: 'm4',
        senderId: 'system',
        senderType: SenderType.system,
        content: 'Context transferred',
        timestamp: DateTime(2026, 12, 24, 12, 1),
      );
      expect(
        sysMsg.resolvedSenderType(therapistId: 't1', userId: 'u1'),
        SenderType.system,
      );
    });
  });

  group('Role-aware chat notification routing', () {
    const chatId = 'therapist1_patient1';

    test('routes therapist recipient to /therapist/messages/:chatId', () {
      expect(
        therapistChatRouteForViewer(
          chatId: chatId,
          currentUserId: 'therapist1',
        ),
        '/therapist/messages/$chatId',
      );
      expect(
        therapistChatRouteForViewer(
          chatId: chatId,
          recipientRole: 'therapist',
        ),
        '/therapist/messages/$chatId',
      );
      expect(
        rewriteChatRouteForViewer(
          '/chat/therapist/$chatId',
          currentUserId: 'therapist1',
        ),
        '/therapist/messages/$chatId',
      );
    });

    test('routes patient recipient to /chat/therapist/:chatId and preserves unrelated routes', () {
      expect(
        therapistChatRouteForViewer(
          chatId: chatId,
          currentUserId: 'patient1',
        ),
        '/chat/therapist/$chatId',
      );
      expect(
        rewriteChatRouteForViewer(
          '/therapist/messages/$chatId',
          currentUserId: 'patient1',
        ),
        '/chat/therapist/$chatId',
      );
      expect(
        rewriteChatRouteForViewer(
          '/bookings',
          currentUserId: 'therapist1',
        ),
        '/bookings',
      );
    });
  });

  group('TherapistChatDetailScreen _MessageBubble contrast & RTL', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final isDark = brightness == Brightness.dark;
      testWidgets(
        'renders distinct incoming/outgoing bubbles and reconciles live messages (${isDark ? 'dark' : 'light'} RTL)',
        (tester) async {
          final stream = StreamController<List<TherapistMessage>>.broadcast();
          final thread = _sampleThread();
          final chatId = thread.chatId;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authProvider.overrideWith((ref) => _FakeAuthNotifier()),
                stringsProvider.overrideWithValue(S(AppLanguage.arabic)),
                therapistChatServiceProvider.overrideWithValue(
                  TherapistChatService(firestore: FakeFirebaseFirestore()),
                ),
                chatMessagesProvider(chatId).overrideWith((ref) => stream.stream),
                typingStatusProvider(chatId).overrideWith(
                  (ref) => Stream.value(const TypingStatus()),
                ),
              ],
              child: MaterialApp(
                theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: TherapistChatDetailScreen(
                    chatId: chatId,
                    initialThread: thread,
                  ),
                ),
              ),
            ),
          );

          stream.add([
            TherapistMessage(
              id: 'patient_msg',
              senderId: 'patient1',
              senderName: 'مهند جونيور',
              senderType: SenderType.user,
              content: 'السلام عليكم دكتورة',
              timestamp: DateTime(2026, 12, 24, 12, 30),
            ),
            // Mis-tagged therapist message (sender_type='user' in Firestore)
            TherapistMessage(
              id: 'therapist_msg',
              senderId: 'therapist1',
              senderName: 'أ. آمنة الشيخ',
              senderType: SenderType.user,
              content: 'وعليكم السلام أهلاً بك',
              timestamp: DateTime(2026, 12, 24, 12, 31),
              isRead: true,
            ),
            TherapistMessage(
              id: 'sys_msg',
              senderId: 'system',
              senderType: SenderType.system,
              content: 'تم بدء الجلسة',
              timestamp: DateTime(2026, 12, 24, 12, 32),
            ),
          ]);
          await tester.pumpAndSettle();

          final inDeco = _bubbleDecoration(tester, 'therapist_bubble_patient_msg_in');
          final outDeco = _bubbleDecoration(tester, 'therapist_bubble_therapist_msg_out');

          expect(outDeco.color, AppColors.primary);
          expect(inDeco.color, isDark ? AppColors.surfaceCurve : Colors.white);
          expect(inDeco.color, isNot(equals(outDeco.color)));
          expect(inDeco.border, isNotNull);
          expect(outDeco.border, isNull);
          expect(inDeco.borderRadius, isA<BorderRadiusDirectional>());
          expect(outDeco.borderRadius, isA<BorderRadiusDirectional>());

          expect(
            _bubbleRow(tester, 'therapist_bubble_patient_msg_in').mainAxisAlignment,
            MainAxisAlignment.start,
          );
          expect(
            _bubbleRow(tester, 'therapist_bubble_therapist_msg_out').mainAxisAlignment,
            MainAxisAlignment.end,
          );

          final bodyIn = tester.widget<Text>(find.text('السلام عليكم دكتورة'));
          final bodyOut = tester.widget<Text>(find.text('وعليكم السلام أهلاً بك'));
          expect(
            bodyIn.style?.color,
            isDark ? Colors.white : AppColors.textPrimary,
          );
          expect(bodyOut.style?.color, Colors.white);
          expect(find.text('تم بدء الجلسة'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await stream.close();
        },
      );
    }
  });

  group('UserTherapistChatScreen _MessageBubble contrast & live incoming', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final isDark = brightness == Brightness.dark;
      testWidgets(
        'live incoming therapist message renders as incoming bubble even if tagged user (${isDark ? 'dark' : 'light'} RTL)',
        (tester) async {
          final stream = StreamController<List<TherapistMessage>>.broadcast();
          final thread = _sampleThread();
          final chatId = thread.chatId;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authProvider.overrideWith((ref) => _FakeAuthNotifier()),
                stringsProvider.overrideWithValue(S(AppLanguage.arabic)),
                therapistChatServiceProvider.overrideWithValue(
                  TherapistChatService(firestore: FakeFirebaseFirestore()),
                ),
                chatMessagesProvider(chatId).overrideWith((ref) => stream.stream),
                typingStatusProvider(chatId).overrideWith(
                  (ref) => Stream.value(const TypingStatus()),
                ),
                therapistChatAccessProvider(thread.therapistId).overrideWith(
                  (ref) => Stream.value(TherapistChatAccess.full),
                ),
                canSendMessagesProvider.overrideWith(
                  (ref) => Stream.value(true),
                ),
              ],
              child: MaterialApp(
                theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: UserTherapistChatScreen(
                    chatId: chatId,
                    initialThread: thread,
                  ),
                ),
              ),
            ),
          );

          // Step 1: chat opens with patient's outgoing message
          final patientMsg = TherapistMessage(
            id: 'u1',
            senderId: 'patient1',
            senderName: 'مهند جونيور',
            senderType: SenderType.user,
            content: 'مرحباً أستاذة',
            timestamp: DateTime(2026, 12, 24, 12, 40),
          );
          stream.add([patientMsg]);
          await tester.pumpAndSettle();

          // Step 2: therapist replies live while chat is already open
          // (simulating both normal and corrupted sender_type='user')
          final liveTherapistReply = TherapistMessage(
            id: 't1',
            senderId: 'therapist1',
            senderName: 'أ. آمنة الشيخ',
            senderType: SenderType.user,
            content: 'مرحباً بك في سند',
            timestamp: DateTime(2026, 12, 24, 12, 41),
          );
          stream.add([patientMsg, liveTherapistReply]);
          await tester.pumpAndSettle();

          final outDeco = _bubbleDecoration(tester, 'user_bubble_u1_out');
          final inDeco = _bubbleDecoration(tester, 'user_bubble_t1_in');

          expect(outDeco.color, AppColors.primary);
          expect(inDeco.color, isDark ? AppColors.surfaceCurve : Colors.white);
          expect(inDeco.color, isNot(equals(outDeco.color)));
          expect(inDeco.border, isNotNull);
          expect(outDeco.border, isNull);
          expect(inDeco.borderRadius, isA<BorderRadiusDirectional>());
          expect(outDeco.borderRadius, isA<BorderRadiusDirectional>());

          expect(
            _bubbleRow(tester, 'user_bubble_u1_out').mainAxisAlignment,
            MainAxisAlignment.end,
          );
          expect(
            _bubbleRow(tester, 'user_bubble_t1_in').mainAxisAlignment,
            MainAxisAlignment.start,
          );

          final bodyOut = tester.widget<Text>(find.text('مرحباً أستاذة'));
          final bodyIn = tester.widget<Text>(find.text('مرحباً بك في سند'));
          expect(bodyOut.style?.color, Colors.white);
          expect(
            bodyIn.style?.color,
            isDark ? Colors.white : AppColors.textPrimary,
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await stream.close();
        },
      );
    }
  });
}
