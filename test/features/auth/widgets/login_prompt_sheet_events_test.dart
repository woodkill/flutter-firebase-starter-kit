// 로그인 시트가 열림 · 누름 · 끝남 · 로그인 없이 닫힘을 넘어온 로그인 이벤트
// 함수로 보내는지 고정한다. 시험은 사용자 파일의 함수 대신 기록용 함수를
// 넣어 넘어온 값의 순서 · 내용을 본다.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/facebook_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/auth_required.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/login_prompt_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

/// [AuthRepository] mock.
class _MockAuthRepository extends Mock implements AuthRepository {}

/// [fb.FirebaseAuth] mock.
class _MockFirebaseAuth extends Mock implements fb.FirebaseAuth {}

/// [fb.User] mock.
class _MockFirebaseUser extends Mock implements fb.User {}

/// 넘어온 로그인 이벤트 입력을 순서대로 모으는 기록용 함수 묶음.
class LoginEventRecorder {
  /// 넘어온 입력 — 넘어온 순서다.
  final List<AppLoginEventInput> inputs = <AppLoginEventInput>[];

  /// 넘어온 이벤트 — 넘어온 순서다.
  List<AppLoginEvent> get events =>
      inputs.map((AppLoginEventInput input) => input.event).toList();

  /// 시트 · 화면에 넣는 기록용 함수.
  void record(AppLoginEventInput input) => inputs.add(input);
}

/// 소셜 수단 3개를 모두 취소(`null`)로 끝내는 기본 repository mock 을 만든다.
AuthRepository createCancellingAuthRepository() {
  final repository = _MockAuthRepository();
  when(repository.signInWithGoogle).thenAnswer((_) async => null);
  when(repository.signInWithApple).thenAnswer((_) async => null);
  when(repository.signInWithFacebook).thenAnswer((_) async => null);
  return repository;
}

/// `currentUser` 가 null 인 Firebase Auth mock 을 만든다.
fb.FirebaseAuth createSignedOutFirebaseAuth() {
  final auth = _MockFirebaseAuth();
  when(() => auth.currentUser).thenReturn(null);
  when(auth.authStateChanges).thenAnswer((_) => const Stream<fb.User?>.empty());
  when(auth.userChanges).thenAnswer((_) => const Stream<fb.User?>.empty());
  return auth;
}

/// 정식(익명 아님) Firebase 사용자 mock 을 만든다.
fb.User createSignedInFirebaseUser() {
  final user = _MockFirebaseUser();
  when(() => user.isAnonymous).thenReturn(false);
  when(() => user.uid).thenReturn('signed-in-uid');
  return user;
}

/// 익명(게스트) Firebase 사용자 mock 을 만든다.
fb.User createAnonymousFirebaseUser() {
  final user = _MockFirebaseUser();
  when(() => user.isAnonymous).thenReturn(true);
  when(() => user.uid).thenReturn('guest-uid');
  return user;
}

/// 성공 결과로 돌려줄 킷 사용자 값을 만든다.
Result<User> createSignInSuccess() => Result<User>.success(
  User(
    uid: 'signed-in-uid',
    email: 'signed-in@example.com',
    emailVerified: true,
    createdAt: DateTime.utc(2026),
  ),
);

/// 트리거 페이지 경로 — [AppRoutes.home] 이 `/` 라 트리거를 따로 둔다(그래야
/// home 으로 가면 트리거 페이지와 그 위의 시트가 치워진다). 최상위 route
/// 하나라 시트 아래에서 더 pop 할 화면이 없다.
const String _kTriggerPath = '/gated';

/// 로그인 시트 이벤트 시험 harness 를 pump 하고 그 라우터를 돌려준다.
///
/// - `/gated` 의 트리거 버튼(`Trigger`)이 [showLoginPromptSheet] 를
///   [onLoginEvent] 와 함께 연다. [useAuthRequired] 가 참이면 트리거를
///   `AuthRequired` 로 감싸 그 위젯이 시트를 연다.
/// - `/login` 은 [loginPage](기본 문구 stub) · `/login/email` · home(`/`) 은
///   문구 stub 이다.
/// - [repository] · [firebaseAuth] · [strategies] · [isFirebaseInitialized] 로
///   provider 를 바꿀 수 있다. 기본은 취소로 끝나는 repository · 로그인하지
///   않은 Firebase Auth · Google · Apple · Facebook · 초기화 플래그 거짓이다.
Future<GoRouter> pumpSheetEventsHarness(
  WidgetTester tester, {
  required AppLoginEventHandler onLoginEvent,
  AuthRepository? repository,
  fb.FirebaseAuth? firebaseAuth,
  List<AuthStrategy> strategies = const <AuthStrategy>[
    GoogleAuthStrategy(),
    AppleAuthStrategy(),
    FacebookAuthStrategy(),
  ],
  bool isFirebaseInitialized = false,
  Widget loginPage = const Scaffold(body: Center(child: Text('LoginStub'))),
  bool useAuthRequired = false,
}) async {
  final router = GoRouter(
    initialLocation: _kTriggerPath,
    routes: [
      GoRoute(
        path: _kTriggerPath,
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: useAuthRequired
                  ? AuthRequired(
                      onAuthenticated: () {},
                      onLoginEvent: onLoginEvent,
                      child: const Text('Trigger'),
                    )
                  : ElevatedButton(
                      onPressed: () => showLoginPromptSheet(
                        context,
                        onLoginEvent: onLoginEvent,
                      ),
                      child: const Text('Trigger'),
                    ),
            ),
          ),
        ),
      ),
      GoRoute(path: AppRoutes.login, builder: (_, _) => loginPage),
      GoRoute(
        path: AppRoutes.emailLogin,
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('EmailLoginStub'))),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('HomeStub'))),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          repository ?? createCancellingAuthRepository(),
        ),
        activeStrategiesProvider.overrideWithValue(strategies),
        firebaseAuthProvider.overrideWithValue(
          firebaseAuth ?? createSignedOutFirebaseAuth(),
        ),
        isFirebaseInitializedProvider.overrideWithValue(isFirebaseInitialized),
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

/// [providerId] 수단의 소셜 버튼 finder.
Finder findSocialButton(String providerId) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is SocialButton && widget.strategy.providerId == providerId,
);

void main() {
  group('로그인 시트 이벤트', () {
    testWidgets('T-34-SHEET-01: 시트를 열면 열림이, 소셜 수단을 누르면 그 수단의 누름이 '
        '넘어온 함수로 온다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = _MockAuthRepository();
      // 끝나지 않는 시도 — 끝남이 생기지 않아 누름까지만 본다.
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      // 진행 표시가 돌아 settle 하지 않는다.
      await tester.pump();

      expect(recorder.events, const <AppLoginEvent>[
        AppLoginEvent(
          kind: AppLoginEventKind.opened,
          surface: AppLoginSurface.loginSheet,
        ),
        AppLoginEvent(
          kind: AppLoginEventKind.pressed,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
        ),
      ]);
      // 읽기 함수는 앱의 container 를 읽는다.
      expect(recorder.inputs.last.read(isFirebaseInitializedProvider), isFalse);
    });

    testWidgets('T-34-SHEET-02: 소셜 성공이면 성공 끝남이 오고 시트가 닫혀도 닫힘은 '
        '오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User signedInUser = createSignedInFirebaseUser();
      when(repository.signInWithGoogle).thenAnswer((_) async {
        when(() => firebaseAuth.currentUser).thenReturn(signedInUser);
        return createSignInSuccess();
      });

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        AppLoginEvent(
          kind: AppLoginEventKind.opened,
          surface: AppLoginSurface.loginSheet,
        ),
        AppLoginEvent(
          kind: AppLoginEventKind.pressed,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
        ),
        AppLoginEvent(
          kind: AppLoginEventKind.finished,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
          outcome: AppLoginOutcome.success,
        ),
      ]);
      expect(find.text('HomeStub'), findsOneWidget);
      expect(find.byType(LoginPromptSheet), findsNothing);
    });

    testWidgets('T-34-SHEET-03: 취소면 취소 끝남이 오고, 그 뒤 바깥을 눌러 닫으면 '
        '닫힘이 온다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpSheetEventsHarness(tester, onLoginEvent: recorder.record);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(
        recorder.events.last,
        const AppLoginEvent(
          kind: AppLoginEventKind.finished,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
          outcome: AppLoginOutcome.cancelled,
        ),
      );
      expect(find.byType(LoginPromptSheet), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        AppLoginEvent(
          kind: AppLoginEventKind.opened,
          surface: AppLoginSurface.loginSheet,
        ),
        AppLoginEvent(
          kind: AppLoginEventKind.pressed,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
        ),
        AppLoginEvent(
          kind: AppLoginEventKind.finished,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
          outcome: AppLoginOutcome.cancelled,
        ),
        AppLoginEvent(
          kind: AppLoginEventKind.closed,
          surface: AppLoginSurface.loginSheet,
        ),
      ]);
    });
  });
}
