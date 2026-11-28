// `/login` 화면이 열림 · 누름 · 끝남 · 로그인 없이 떠남을 넘어온 로그인 이벤트
// 함수로 보내는지 고정한다. 시험은 사용자 파일의 함수 대신 기록용 함수를
// 넣어 넘어온 값의 순서 · 내용을 본다.
//
// 주의: 화면은 내려갈 때(dispose) 한 번 판정하므로, 시험이 끝나 트리가
// 정리될 때 게스트로 남은 화면은 닫힘을 하나 더 보낸다. 그래서 화면이 떠
// 있는 채 끝나는 시험은 정리 전에 단언하거나, 화면을 명시적으로 내린 뒤
// 단언한다.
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
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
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

  /// 화면에 넣는 기록용 함수.
  void record(AppLoginEventInput input) => inputs.add(input);
}

/// 소셜 수단 3개를 모두 취소(`null`)로 끝내는 기본 repository mock 을 만든다.
AuthRepository createCancellingAuthRepository() {
  final repository = _MockAuthRepository();
  when(repository.signInWithGoogle).thenAnswer((_) async => null);
  when(repository.signInWithApple).thenAnswer((_) async => null);
  when(repository.signInWithFacebook).thenAnswer((_) async => null);
  when(
    repository.reloadUser,
  ).thenAnswer((_) async => const Result<void>.success(null));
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

/// 성공 결과로 돌려줄 킷 사용자 값을 만든다.
Result<User> createSignInSuccess() => Result<User>.success(
  User(
    uid: 'signed-in-uid',
    email: 'signed-in@example.com',
    emailVerified: true,
    createdAt: DateTime.utc(2026),
  ),
);

/// [repository] 의 Google 로그인이 [firebaseAuth] 의 사용자를 정식으로 바꾸고
/// 성공을 돌려주게 한다.
void stubGoogleSuccess(
  AuthRepository repository,
  fb.FirebaseAuth firebaseAuth,
) {
  final fb.User signedInUser = createSignedInFirebaseUser();
  when(repository.signInWithGoogle).thenAnswer((_) async {
    when(() => firebaseAuth.currentUser).thenReturn(signedInUser);
    return createSignInSuccess();
  });
}

/// 트리거 페이지 경로 — [AppRoutes.home] 이 `/` 라 트리거를 따로 둔다(그래야
/// home 으로 가면 그 위의 `/login` 이 내려간다).
const String _kTriggerPath = '/gated';

/// 화면 이벤트 시험 harness 를 pump 하고 그 라우터를 돌려준다.
///
/// - `/gated` 의 트리거 버튼(`Trigger`)이 `/login` 을 push 한다. `/login` 은
///   [isReauth] · [onLoginEvent] 를 넘긴 [LoginScreen] 이다.
/// - `/login/email` · `/signup` · home(`/`) 은 문구 stub 이다.
/// - [repository] · [firebaseAuth] · [strategies] · [isFirebaseInitialized] ·
///   [currentUser] 로 provider 를 바꿀 수 있다. 기본은 취소로 끝나는
///   repository · 로그인하지 않은 Firebase Auth · Google · Apple · Facebook ·
///   초기화 플래그 거짓 · 킷 사용자 없음이다.
Future<GoRouter> pumpScreenEventsHarness(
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
  bool isReauth = false,
  User? currentUser,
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
        builder: (_, _) =>
            LoginScreen(isReauth: isReauth, onLoginEvent: onLoginEvent),
      ),
      GoRoute(
        path: AppRoutes.emailLogin,
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('EmailLoginStub'))),
      ),
      GoRoute(
        path: AppRoutes.signup,
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('SignupStub'))),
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
        authRepositoryProvider.overrideWithValue(
          repository ?? createCancellingAuthRepository(),
        ),
        activeStrategiesProvider.overrideWithValue(strategies),
        firebaseAuthProvider.overrideWithValue(
          firebaseAuth ?? createSignedOutFirebaseAuth(),
        ),
        isFirebaseInitializedProvider.overrideWithValue(isFirebaseInitialized),
        currentUserProvider.overrideWith((ref) => currentUser),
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

/// 트리거로 `/login` 을 연다.
Future<void> openLoginScreen(WidgetTester tester) async {
  await tester.tap(find.text('Trigger'));
  await tester.pumpAndSettle();
  expect(find.byType(LoginScreen), findsOneWidget);
}

/// [providerId] 수단의 소셜 버튼 finder.
Finder findSocialButton(String providerId) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is SocialButton && widget.strategy.providerId == providerId,
);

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

/// 화면 Google 끝남 · 성공.
const AppLoginEvent _googleSucceeded = AppLoginEvent(
  kind: AppLoginEventKind.finished,
  surface: AppLoginSurface.loginScreen,
  method: AccountProvider.google,
  outcome: AppLoginOutcome.success,
);

/// 화면 Google 끝남 · 취소.
const AppLoginEvent _googleCancelled = AppLoginEvent(
  kind: AppLoginEventKind.finished,
  surface: AppLoginSurface.loginScreen,
  method: AccountProvider.google,
  outcome: AppLoginOutcome.cancelled,
);

void main() {
  group('로그인 화면 이벤트', () {
    testWidgets('T-34-SCREEN-01: 일반 모드 화면이 열리면 열림이 오고, 소셜 성공 뒤 '
        'home 으로 가서 화면이 내려가도 닫힘은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      stubGoogleSuccess(repository, firebaseAuth);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await openLoginScreen(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(find.text('HomeStub'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleSucceeded,
        ]),
      );
    });

    testWidgets('T-34-SCREEN-02: 취소면 취소 끝남이 오고, 그 뒤 뒤로 가면 닫힘이 '
        '온다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpScreenEventsHarness(tester, onLoginEvent: recorder.record);
      await openLoginScreen(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleCancelled,
        ]),
      );
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('Trigger'), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleCancelled,
          _screenClosed,
        ]),
      );
    });
  });
}
