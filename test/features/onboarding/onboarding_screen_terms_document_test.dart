// 온보딩 약관 슬라이드에서 웹 문서 주소를 준 확인 행의 링크 열기가 실패해도
// 진행이 막히지 않는지 보는 화면 시험.
//
// 고정하는 것: 확인 행 링크를 눌러 열기가 실패하면(PlatformException) 하단 알림
// 한 줄이 뜨고, 그 뒤 필수 셋에 체크하고 「시작하기」 를 누르면 약관 동의가
// 저장되고 홈으로 간다.
//
// 기본 시험 화면(800×600)에서 마지막 슬라이드의 행 · 링크 · 「시작하기」 가 화면
// 밖일 수 있어 누르기 전에 화면 안으로 옮긴다. 행은 제목 링크와 겹치지 않게
// 체크박스를 누른다.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/analytics/analytics_service.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/onboarding/presentation/app_terms_confirmation_slot.dart';
import 'package:flutter_starter_kit/features/onboarding/presentation/onboarding_screen.dart';
import 'package:flutter_starter_kit/features/terms/domain/terms_state.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_notifier.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/keep_hangul_words_finder.dart';
import '../../helpers/terms_document_fakes.dart';
import '../../helpers/terms_tile_finder.dart';

/// 인증 저장소 mock — Firebase 를 끈 화면이라 부르지 않는다.
class _MockAuthRepository extends Mock implements AuthRepository {}

/// 분석 서비스 mock — 수집을 꺼 둔다.
class _MockAnalyticsService extends Mock implements AnalyticsService {
  @override
  bool get isEnabled => false;
}

/// Crashlytics 서비스 mock.
class _MockCrashlytics extends Mock implements CrashlyticsService {}

/// 약관 동의 저장 인자를 기록하는 TermsNotifier — 실제 저장은 하지 않는다.
class _RecordingTermsNotifier extends TermsNotifier {
  /// 받은 동의 값 (이용약관, 개인정보, 마케팅) — 부른 차례대로다.
  final List<(bool, bool, bool)> acceptCalls = <(bool, bool, bool)>[];

  @override
  TermsState build() => const TermsState();

  @override
  Future<Result<void>> accept({
    required bool service,
    required bool privacy,
    required bool marketing,
  }) async {
    acceptCalls.add((service, privacy, marketing));
    return const Result.success(null);
  }

  @override
  Future<void> reloadForUser({String? uid, bool isAnonymous = false}) async {}
}

/// 확인 행 문구.
const _linkedLabel = 'Test linked confirmation';

/// 확인 행 링크가 열 주소.
final Uri _linkedUrl = Uri.parse('https://example.com/confirmation');

/// 웹 문서 주소를 준 확인 행 하나를 돌려주는 builder.
List<AppTermsConfirmation> _buildLinkedConfirmation(
  AppTermsConfirmationsInput input,
) => <AppTermsConfirmation>[
  AppTermsConfirmation(label: _linkedLabel, detailUrl: _linkedUrl),
];

/// 온보딩 · 홈 두 경로의 라우터.
GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: AppRoutes.onboarding,
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        name: AppRoutes.onboardingName,
        builder: (_, _) => const OnboardingScreen(
          termsConfirmationsBuilder: _buildLinkedConfirmation,
        ),
      ),
      GoRoute(
        path: AppRoutes.home,
        name: AppRoutes.homeName,
        builder: (_, _) => const Scaffold(body: Text('HOME')),
      ),
    ],
  );
}

/// [finder] 를 화면 안으로 옮긴 뒤 누르고 그리기가 끝날 때까지 기다린다.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'T-35-SCREEN-01: 확인 행 링크 열기가 실패하면 하단 알림이 뜨고, 그 뒤 필수 셋을 체크하고 「시작하기」 를 누르면 약관이 저장되고 홈으로 간다',
    (tester) async {
      final analytics = _MockAnalyticsService();
      when(
        () => analytics.logEvent(any(), parameters: any(named: 'parameters')),
      ).thenAnswer((_) async {});
      final terms = _RecordingTermsNotifier();
      final launcher = FakeTermsDocumentLauncher(
        result: () async => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
      );
      SharedPreferences.setMockInitialValues({});
      final router = _buildRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isFirebaseInitializedProvider.overrideWithValue(false),
            authRepositoryProvider.overrideWithValue(_MockAuthRepository()),
            analyticsServiceProvider.overrideWithValue(analytics),
            crashlyticsServiceProvider.overrideWithValue(_MockCrashlytics()),
            termsProvider.overrideWith(() => terms),
            ...termsDocumentOverrides(launcher: launcher),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(OnboardingScreen)),
      );
      // 「다음」 두 번 → 마지막 슬라이드.
      for (var i = 0; i < 2; i++) {
        await tester.tap(
          find.widgetWithText(FilledButton, l10n.onboardingNext),
        );
        await tester.pumpAndSettle();
      }

      // 확인 행 링크 → 열기 실패 → 하단 알림 한 줄 · 체크 그대로.
      final linkedTile = findTermsTileOf(_linkedLabel);
      await _tapVisible(tester, findTermsTitleLink(linkedTile));
      expect(launcher.calls, <Uri>[_linkedUrl]);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        findKeepHangulWordsText(l10n.termsDocumentOpenFailed),
        findsOneWidget,
      );
      expect(readTermsTileValue(tester, linkedTile), isFalse);

      // 하단 알림이 「시작하기」 를 가리지 않게 사라질 때까지 기다린다.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      // 필수 셋(이용약관 · 개인정보처리방침 · 확인 행) 체크.
      for (final label in [
        l10n.termsService,
        l10n.termsPrivacy,
        _linkedLabel,
      ]) {
        await _tapVisible(
          tester,
          findTermsTileCheckbox(findTermsTileOf(label)),
        );
        expect(
          readTermsTileValue(tester, findTermsTileOf(label)),
          isTrue,
          reason: label,
        );
      }

      await _tapVisible(
        tester,
        find.widgetWithText(FilledButton, l10n.onboardingGetStarted),
      );

      expect(terms.acceptCalls, <(bool, bool, bool)>[(true, true, false)]);
      expect(find.text('HOME'), findsOneWidget);
    },
  );
}
