// 계정 연결 시트의 재인증 필요 경로가 `/login` 을 연 방식(push · go)에 따라
// 화면 열림 · 닫힘 이벤트를 어떻게 보내는지 고정한다. 시험은 사용자 파일의
// 함수 대신 기록용 함수를 넣어 넘어온 값의 순서 · 내용을 본다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/account_linking_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/login_event_harness.dart';

/// 트리거 페이지 경로.
const String _kTriggerPath = '/gated';

/// 충돌 시점에 보존된 pending credential 자리 값.
const Object _kPendingCredential = Object();

/// 화면 열림.
const AppLoginEvent _screenOpened = AppLoginEvent(
  kind: AppLoginEventKind.opened,
  surface: AppLoginSurface.loginScreen,
);

/// 화면 로그인 없이 떠남.
const AppLoginEvent _screenClosed = AppLoginEvent(
  kind: AppLoginEventKind.closed,
  surface: AppLoginSurface.loginScreen,
);

/// 화면 Google 누름.
const AppLoginEvent _googlePressed = AppLoginEvent(
  kind: AppLoginEventKind.pressed,
  surface: AppLoginSurface.loginScreen,
  method: AccountProvider.google,
);

/// 화면 Google 끝남 · 실패 · 계정 충돌.
const AppLoginEvent _googleAccountExists = AppLoginEvent(
  kind: AppLoginEventKind.finished,
  surface: AppLoginSurface.loginScreen,
  method: AccountProvider.google,
  outcome: AppLoginOutcome.failed,
  failure: AppLoginFailure.accountExists,
);

/// 재인증이 필요한 계정 충돌을 내는 repository 를 만든다.
AuthRepository _createReauthConflictRepository() {
  registerFallbackValue(AccountProvider.google);
  final AuthRepository repository = createCancellingAuthRepository(
    shouldStubReloadUser: true,
  );
  when(repository.signInWithGoogle).thenAnswer(
    (_) async => const Result<User>.failure(
      AccountExistsWithDifferentCredential(
        existingProvider: AccountProvider.google,
        pendingCredential: _kPendingCredential,
      ),
    ),
  );
  when(
    () => repository.linkPendingNativeCredential(
      existingProvider: any(named: 'existingProvider'),
      pendingCredential: any(named: 'pendingCredential'),
    ),
  ).thenAnswer(
    (_) async =>
        const Result<User>.failure(ReauthenticationRequiredException()),
  );
  return repository;
}

/// `/login` 화면 harness 를 pump 하고 그 라우터를 돌려준다.
Future<GoRouter> _pumpLinkingHarness(
  WidgetTester tester, {
  required LoginEventRecorder recorder,
  required AuthRepository repository,
}) async {
  final router = GoRouter(
    initialLocation: _kTriggerPath,
    routes: [
      GoRoute(
        path: _kTriggerPath,
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => context.push(AppRoutes.login),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, _) => LoginScreen(onLoginEvent: recorder.record),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('HomeStub'))),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        activeStrategiesProvider.overrideWithValue(const [
          GoogleAuthStrategy(),
        ]),
        firebaseAuthProvider.overrideWithValue(createSignedOutFirebaseAuth()),
        isFirebaseInitializedProvider.overrideWithValue(false),
        currentUserProvider.overrideWith((ref) => null),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

/// Google 을 눌러 충돌을 낸 뒤 계정 연결 시트의 재인증 갈래 버튼을 누른다.
Future<void> _tapReauthLinkButton(WidgetTester tester) async {
  await tester.tap(findSocialButton(kProviderIdGoogle));
  await tester.pumpAndSettle();
  final Finder linkButton = find.descendant(
    of: find.byType(AccountLinkingSheet),
    matching: find.byType(BrandedSocialButton),
  );
  await tester.ensureVisible(linkButton);
  await tester.tap(linkButton);
  await tester.pumpAndSettle();
}

void main() {
  group('계정 연결 재인증 경로 이벤트', () {
    testWidgets('T-34-SCREEN-16: push 로 연 화면 위 계정 연결 시트의 재인증 필요 경로는 '
        '화면 열림과 화면 닫힘을 잇달아 한 번씩 보낸다', (tester) async {
      final recorder = LoginEventRecorder();
      await _pumpLinkingHarness(
        tester,
        recorder: recorder,
        repository: _createReauthConflictRepository(),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      await _tapReauthLinkButton(tester);

      final List<AppLoginEvent> events = recorder.events;
      expect(events.length, 5);
      expect(events.sublist(0, 3), const <AppLoginEvent>[
        _screenOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
      expect(
        events.sublist(3),
        unorderedEquals(const <AppLoginEvent>[_screenOpened, _screenClosed]),
      );
    });

    testWidgets('T-34-SCREEN-18: go 로 연 화면 위 계정 연결 시트의 재인증 필요 경로는 '
        '화면이 그대로라 열림 · 닫힘을 더 보내지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final GoRouter router = await _pumpLinkingHarness(
        tester,
        recorder: recorder,
        repository: _createReauthConflictRepository(),
      );
      router.go(AppRoutes.login);
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      await _tapReauthLinkButton(tester);

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleAccountExists,
        ]),
      );
    });
  });
}
