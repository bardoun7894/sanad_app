import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sanad_app/core/l10n/language_provider.dart';
import 'package:sanad_app/core/services/gemini_service.dart';
import 'package:sanad_app/features/admin/providers/admin_provider.dart';
import 'package:sanad_app/features/admin/providers/risk_alerts_provider.dart';
import 'package:sanad_app/features/admin/providers/usage_insights_provider.dart';
import 'package:sanad_app/features/admin/widgets/dashboard/ai_assistant_panel.dart';
import 'package:sanad_app/features/admin/widgets/dashboard/risk_alerts_panel.dart';
import 'package:sanad_app/features/auth/models/auth_user.dart';
import 'package:sanad_app/features/auth/providers/auth_provider.dart';
import 'package:sanad_app/features/chat/services/ai_privacy_consent_service.dart';

class _MockGeminiService extends Mock implements GeminiService {}

void main() {
  setUpAll(() => registerFallbackValue(<GeminiChatMessage>[]));

  testWidgets(
    'admin AI still responds when a risk-alert patient has not accepted AI consent and anonymizes their name',
    (tester) async {
      final firestore = FakeFirebaseFirestore();
      final ai = _MockGeminiService();
      String? capturedPrompt;
      Set<String>? capturedSubjects;

      when(
        () => ai.sendMessage(
          userId: any(named: 'userId'),
          subjectUserIds: any(named: 'subjectUserIds'),
          messages: any(named: 'messages'),
          systemPrompt: any(named: 'systemPrompt'),
        ),
      ).thenAnswer((invocation) async {
        capturedPrompt = invocation.namedArguments[#systemPrompt] as String?;
        capturedSubjects =
            invocation.namedArguments[#subjectUserIds] as Set<String>?;
        return GeminiResponse(
          content: 'ملخص اليوم جاهز بنجاح',
          tokensUsed: 42,
          model: 'gemini-4-hydrogen',
        );
      });

      final consent = AiPrivacyConsentService(
        currentUserId: () => 'admin-1',
        readConsent: (uid) async {
          if (uid == 'admin-1' || uid == 'patient-consented') {
            return {
              'accepted': true,
              'version': aiPrivacyConsentVersion,
            };
          }
          return null;
        },
        saveConsent: (_, expectedUserId) async => {},
      );

      final alerts = [
        RiskAlert(
          patientId: 'patient-no-consent',
          patientName: 'Secret Unconsented Name',
          level: RiskLevel.high,
          daysCount: 4,
          lastUpdated: DateTime(2026, 12, 14),
        ),
        RiskAlert(
          patientId: 'patient-consented',
          patientName: 'Consented Patient',
          level: RiskLevel.moderate,
          daysCount: 3,
          lastUpdated: DateTime(2026, 12, 14),
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith(
            (ref) => AuthUser(
              uid: 'admin-1',
              email: 'admin@sanad.app',
              createdAt: DateTime(2026),
              provider: AuthProvider.email,
              role: UserRole.admin,
            ),
          ),
          languageProvider.overrideWith(
            (ref) => LanguageNotifier(initial: AppLanguage.arabic),
          ),
          aiPrivacyConsentServiceProvider.overrideWithValue(consent),
          riskAlertsProvider.overrideWith((ref) => Stream.value(alerts)),
          dashboardStatsProvider.overrideWith(
            (ref) async => const DashboardStats(totalUsers: 120),
          ),
          adminUsageInsightsProvider.overrideWith(
            (ref) async => const AdminUsageInsights({'windowDays': 30}),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: AiAssistantPanel(firestore: firestore, aiService: ai),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ملخص اليوم جاهز بنجاح'), findsOneWidget);
      expect(capturedSubjects, contains('patient-consented'));
      expect(capturedSubjects, isNot(contains('patient-no-consent')));
      expect(capturedPrompt, contains('Consented Patient'));
      expect(capturedPrompt, isNot(contains('Secret Unconsented Name')));
    },
  );
}
