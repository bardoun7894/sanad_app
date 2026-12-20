import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/features/admin/widgets/dashboard/ai_assistant_panel.dart';
import 'package:sanad_app/features/admin/widgets/settings/admin_ai_model_card.dart';

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness, useMaterial3: true),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

void main() {
  group('AdminAiModelCard — 5 System UX States, RBAC & Double-Tap Lock', () {
    testWidgets('State 1 & 2: Loading config transitions to Empty default state', (
      tester,
    ) async {
      final configCompleter = Completer<Map<String, dynamic>?>();

      await tester.pumpWidget(
        _wrap(
          AdminAiModelCard(
            isOwner: true,
            loadConfigOverride: () => configCompleter.future,
          ),
        ),
      );

      // Initial Loading state
      expect(
        find.byKey(const ValueKey('admin_ai_config_loading')),
        findsOneWidget,
      );
      expect(find.text('جاري تحميل إعدادات الذكاء الاصطناعي...'), findsOneWidget);

      // Resolve with missing doc -> Empty default state
      configCompleter.complete(null);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('admin_ai_status_empty')), findsOneWidget);
      expect(
        find.text('الإعداد الافتراضي مفعل — لم يُجرَ اختبار بعد'),
        findsOneWidget,
      );
      expect(find.text('gemini-4-helium'), findsOneWidget);
      expect(find.text('gemini-2.5-flash'), findsOneWidget);

      // Verify LTR wrapping on English model ID inside RTL card
      final modelDir = tester.widget<Directionality>(
        find
            .ancestor(
              of: find.text('gemini-4-helium').first,
              matching: find.byType(Directionality),
            )
            .first,
      );
      expect(modelDir.textDirection, TextDirection.ltr);
    });

    testWidgets(
      'State 3 (Loading Probe + Double-Tap Lock) -> State 5 (Success Emerald Pill)',
      (tester) async {
        final probeCompleter = Completer<Map<String, dynamic>>();
        var probeCalls = 0;

        await tester.pumpWidget(
          _wrap(
            AdminAiModelCard(
              isOwner: true,
              loadConfigOverride: () async => {
                'primary_model': 'gemini-3.8-flash',
                'fallback_model': 'gemini-2.5-flash',
              },
              testConnectionOverride: () {
                probeCalls += 1;
                return probeCompleter.future;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final testBtn = find.byKey(const ValueKey('admin_ai_test_button'));
        expect(tester.getSize(testBtn).height, greaterThanOrEqualTo(44));

        // Rapid double-tap should only trigger 1 server call
        await tester.tap(testBtn);
        await tester.pump();
        await tester.tap(testBtn);
        await tester.pump();

        expect(probeCalls, 1);
        expect(
          find.byKey(const ValueKey('admin_ai_status_loading')),
          findsOneWidget,
        );
        expect(find.text('جاري فحص الاتصال...'), findsNWidgets(2));

        probeCompleter.complete({
          'ok': true,
          'activeModel': 'gemini-3.8-flash',
          'fallbackUsed': false,
          'latencyMs': 285,
          'checkedAt': '2026-12-18T12:00:00.000Z',
          'errorCode': null,
          'arabicMessage': 'متصل ويعمل بنجاح (gemini-3.8-flash) خلال 285 مللي ثانية.',
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('admin_ai_status_success')),
          findsOneWidget,
        );
        expect(find.text('متصل ويعمل'), findsOneWidget);
        expect(find.text('gemini-3.8-flash · 285 ms'), findsOneWidget);
      },
    );

    testWidgets('State 4: Partial Fallback renders amber banner with fallback model', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          AdminAiModelCard(
            isOwner: true,
            loadConfigOverride: () async => null,
            testConnectionOverride: () async => {
              'ok': true,
              'activeModel': 'gemini-2.5-flash',
              'fallbackUsed': true,
              'latencyMs': 410,
              'checkedAt': '2026-12-18T12:15:00.000Z',
              'errorCode': null,
              'arabicMessage': 'يعمل عبر النموذج الاحتياطي (gemini-2.5-flash)',
            },
          ),
          brightness: Brightness.dark,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('admin_ai_test_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('admin_ai_status_partial')),
        findsOneWidget,
      );
      expect(find.text('يعمل عبر النموذج الاحتياطي'), findsOneWidget);
      expect(find.text('gemini-2.5-flash · 410 ms'), findsOneWidget);
    });

    testWidgets('State 5: Error state maps missing_api_key with 1-tap retry', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          AdminAiModelCard(
            isOwner: true,
            loadConfigOverride: () async => null,
            testConnectionOverride: () async {
              calls += 1;
              if (calls == 1) {
                return {
                  'ok': false,
                  'activeModel': null,
                  'fallbackUsed': false,
                  'latencyMs': 12,
                  'errorCode': 'missing_api_key',
                  'arabicMessage':
                      'مفتاح Gemini API غير مضاف بعد. أضفه من قسم مفاتيح الربط في الإعدادات.',
                };
              }
              return {
                'ok': true,
                'activeModel': 'gemini-3.8-flash',
                'fallbackUsed': false,
                'latencyMs': 190,
                'errorCode': null,
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('admin_ai_test_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('admin_ai_status_error')), findsOneWidget);
      expect(find.text('غير متصل — أضف مفتاح Gemini أولاً'), findsOneWidget);
      expect(find.byKey(const ValueKey('admin_ai_retry_button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('admin_ai_retry_button')));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(
        find.byKey(const ValueKey('admin_ai_status_success')),
        findsOneWidget,
      );
    });

    testWidgets(
      'Non-owner admin has disabled dropdowns & save button but can run live connection test',
      (tester) async {
        var tested = false;
        await tester.pumpWidget(
          _wrap(
            AdminAiModelCard(
              isOwner: false,
              loadConfigOverride: () async => {
                'primary_model': 'gemini-3.8-flash',
                'fallback_model': 'gemini-2.5-flash',
              },
              testConnectionOverride: () async {
                tested = true;
                return {
                  'ok': true,
                  'activeModel': 'gemini-3.8-flash',
                  'fallbackUsed': false,
                  'latencyMs': 240,
                };
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('admin_ai_owner_only_badge')),
          findsOneWidget,
        );
        expect(find.text('متاح للمالك فقط'), findsOneWidget);

        // Save button disabled for non-owner
        final saveBtn = tester.widget<OutlinedButton>(
          find.byKey(const ValueKey('admin_ai_save_button')),
        );
        expect(saveBtn.onPressed, isNull);

        // Primary dropdown disabled for non-owner
        final primaryDd = tester.widget<DropdownButtonFormField<String>>(
          find.byKey(const ValueKey('admin_ai_primary_dropdown')),
        );
        expect(primaryDd.onChanged, isNull);

        // Test connection button still works for non-owner admin
        await tester.tap(find.byKey(const ValueKey('admin_ai_test_button')));
        await tester.pumpAndSettle();
        expect(tested, isTrue);
        expect(
          find.byKey(const ValueKey('admin_ai_status_success')),
          findsOneWidget,
        );
      },
    );

    testWidgets('Owner can change primary model and save to Firestore override', (
      tester,
    ) async {
      Map<String, dynamic>? savedPayload;

      await tester.pumpWidget(
        _wrap(
          AdminAiModelCard(
            isOwner: true,
            currentUserUid: 'owner-uid-1',
            loadConfigOverride: () async => {
              'primary_model': 'gemini-3.8-flash',
              'fallback_model': 'gemini-2.5-flash',
            },
            saveConfigOverride: (payload) async {
              savedPayload = payload;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open primary dropdown and pick gemini-4-hydrogen
      await tester.tap(find.byKey(const ValueKey('admin_ai_primary_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('gemini-4-hydrogen').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('admin_ai_save_button')));
      await tester.pumpAndSettle();

      expect(savedPayload, isNotNull);
      expect(savedPayload!['provider'], 'gemini');
      expect(savedPayload!['primary_model'], 'gemini-4-hydrogen');
      expect(savedPayload!['fallback_model'], 'gemini-2.5-flash');
      expect(savedPayload!['updated_by'], 'owner-uid-1');
    });
  });

  group('mapAdminAiErrorToMessage — Structured Error Mapping', () {
    test('maps quota_exceeded, missing_api_key, invalid_key, model_unavailable, timeout', () {
      final strings = S(AppLanguage.arabic);

      expect(
        mapAdminAiErrorToMessage(
          FirebaseFunctionsException(
            code: 'resource-exhausted',
            message: 'quota',
            details: {'errorCode': 'quota_exceeded'},
          ),
          strings,
        ),
        contains('الحصة'),
      );
      expect(
        mapAdminAiErrorToMessage(
          FirebaseFunctionsException(
            code: 'failed-precondition',
            message: 'missing',
            details: {'errorCode': 'missing_api_key'},
          ),
          strings,
        ),
        contains('مفتاح Gemini'),
      );
      expect(
        mapAdminAiErrorToMessage(
          FirebaseFunctionsException(
            code: 'internal',
            message: '404',
            details: {'errorCode': 'model_unavailable'},
          ),
          strings,
        ),
        contains('النموذج المحدد غير متاح'),
      );
      expect(
        mapAdminAiErrorToMessage(
          FirebaseFunctionsException(
            code: 'deadline-exceeded',
            message: 'timeout',
            details: {'errorCode': 'timeout'},
          ),
          strings,
        ),
        contains('انتهت مهلة الاتصال'),
      );
    });
  });
}
