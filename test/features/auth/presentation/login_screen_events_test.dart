// `/login` 화면이 열림 · 누름 · 끝남 · 로그인 없이 떠남을 넘어온 로그인 이벤트
// 함수로 보내는지 고정한다. 시험은 사용자 파일의 함수 대신 기록용 함수를
// 넣어 넘어온 값의 순서 · 내용을 본다.
//
// 주의: 화면은 내려갈 때(dispose) 한 번 판정하므로, 시험이 끝나 트리가
// 정리될 때 게스트로 남은 화면은 닫힘을 하나 더 보낸다. 그래서 화면이 떠
// 있는 채 끝나는 시험은 정리 전에 단언하거나, 화면을 명시적으로 내린 뒤
// 단언한다.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/facebook_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/data/pending_link_outcome.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/account_linking_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_auth_cta.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/login_event_harness.dart';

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
          repository ??
              createCancellingAuthRepository(shouldStubReloadUser: true),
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
Future<void> pushLoginFromTrigger(WidgetTester tester) async {
  await tester.tap(find.text('Trigger'));
  await tester.pumpAndSettle();
  expect(find.byType(LoginScreen), findsOneWidget);
}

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

/// 화면 이메일 누름 — 「이메일로 계속」 · 가입 링크 둘 다다.
const AppLoginEvent _emailPressed = AppLoginEvent(
  kind: AppLoginEventKind.pressed,
  surface: AppLoginSurface.loginScreen,
  method: AccountProvider.email,
);

/// 화면 Google 끝남 · 실패 · 계정 충돌.
const AppLoginEvent _googleAccountExists = AppLoginEvent(
  kind: AppLoginEventKind.finished,
  surface: AppLoginSurface.loginScreen,
  method: AccountProvider.google,
  outcome: AppLoginOutcome.failed,
  failure: AppLoginFailure.accountExists,
);

/// 충돌 시점에 보존된 pending credential 자리 값.
const Object _kPendingCredential = Object();

/// [finder] 로 찾은 위젯 하나를 화면 안으로 굴린 뒤 누른다.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// 계정 충돌(경로 A) 뒤 시트 버튼이 로그인 단계에서 실패하는 repository 를
/// 만든다 — 실패 종류는 예전 재인증 갈래의 [ReauthenticationRequiredException]
/// 을 그대로 둔다(이제 시트는 이 종류도 로그인 실패 문구로 다룬다).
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
    // 경로 A 실패는 로그인 단계 실패다 — 시트는 남고 화면 이동은 없다
    // (debug fb-limited-sheet-user-mismatch).
    (_) async => const Result<PendingLinkOutcome>.failure(
      ReauthenticationRequiredException(),
    ),
  );
  return repository;
}

/// Google 을 눌러 충돌을 낸 뒤 계정 연결 시트의 경로 A 버튼을 누른다.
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
  group('로그인 화면 이벤트', () {
    testWidgets('T-34-SCREEN-01: 일반 모드 화면이 열리면 열림이 오고, 소셜 성공 뒤 '
        'home 으로 가서 화면이 내려가도 닫힘은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      final firebaseAuth = createSignedOutFirebaseAuth();
      stubGoogleSuccess(repository, firebaseAuth);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await pushLoginFromTrigger(tester);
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
      await pushLoginFromTrigger(tester);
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

    testWidgets('T-34-SCREEN-03: 시도가 너무 많으면 too_many_requests 실패 끝남이 '
        '오고 화면은 남는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      when(
        repository.signInWithGoogle,
      ).thenAnswer((_) async => const Result<User>.failure(TooManyRequests()));

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          AppLoginEvent(
            kind: AppLoginEventKind.finished,
            surface: AppLoginSurface.loginScreen,
            method: AccountProvider.google,
            outcome: AppLoginOutcome.failed,
            failure: AppLoginFailure.tooManyRequests,
          ),
        ]),
      );
    });

    testWidgets('T-34-SCREEN-04: 기존 수단을 모르는 계정 충돌은 account_exists '
        '실패 끝남이고 넘어온 값에 이메일 · 원인이 없다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'pii-34@example.com',
            cause: 'secret-cause-34',
          ),
        ),
      );

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleAccountExists,
        ]),
      );
      for (final AppLoginEvent event in recorder.events) {
        final text = event.toString();
        expect(text, isNot(contains('@')));
        expect(text, isNot(contains('pii-34')));
        expect(text, isNot(contains('secret-cause-34')));
      }
      expect(find.byType(AccountLinkingSheet), findsNothing);
    });

    testWidgets('T-34-SCREEN-05: 기존 수단을 아는 계정 충돌도 account_exists '
        '실패 끝남이고 그 뒤 계정 연결 시트가 뜬다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'pii-34@example.com',
            existingProvider: AccountProvider.google,
            pendingCredential: _kPendingCredential,
          ),
        ),
      );

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleAccountExists,
        ]),
      );
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
    });

    testWidgets('T-34-SCREEN-06: 가입 링크는 이메일 누름만 보내고 가입 화면이 위에 '
        '있는 동안 닫힘은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpScreenEventsHarness(tester, onLoginEvent: recorder.record);
      await pushLoginFromTrigger(tester);
      await tapVisible(tester, find.text('No account? Create one'));

      expect(find.text('SignupStub'), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[_screenOpened, _emailPressed]),
      );
    });

    testWidgets('T-34-SCREEN-07: 재인증 모드 화면은 그려졌다 내려가도 아무 이벤트도 '
        '보내지 않는다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        isReauth: true,
        currentUser: User(
          uid: 'signed-in-uid',
          email: 'signed-in@example.com',
          emailVerified: true,
          createdAt: DateTime.utc(2026),
          providerIds: const <String>['google.com', 'password'],
        ),
      );
      await pushLoginFromTrigger(tester);
      expect(find.byType(SocialButton), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);
      expect(recorder.events, isEmpty);
    });

    testWidgets('T-34-SCREEN-08: 「이메일로 계속」 은 이메일 누름만 보내고, 이메일 '
        '화면에서 돌아온 뒤 화면을 떠나면 닫힘이 온다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpScreenEventsHarness(tester, onLoginEvent: recorder.record);
      await pushLoginFromTrigger(tester);
      await tapVisible(tester, find.byType(EmailAuthCta));

      expect(find.text('EmailLoginStub'), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[_screenOpened, _emailPressed]),
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[_screenOpened, _emailPressed]),
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Trigger'), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _emailPressed,
          _screenClosed,
        ]),
      );
    });

    testWidgets('T-34-SCREEN-09: 정식 사용자로 화면이 내려가면 닫힘이 없고, 게스트로 '
        '내려가면 닫힘이 온다', (tester) async {
      final signedInRecorder = LoginEventRecorder();
      final signedInAuth = createSignedOutFirebaseAuth();
      final fb.User signedInUser = createSignedInFirebaseUser();
      when(() => signedInAuth.currentUser).thenReturn(signedInUser);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: signedInRecorder.record,
        firebaseAuth: signedInAuth,
        isFirebaseInitialized: true,
      );
      await pushLoginFromTrigger(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      expect(
        signedInRecorder.events,
        equals(const <AppLoginEvent>[_screenOpened]),
      );

      final guestRecorder = LoginEventRecorder();
      final guestAuth = createSignedOutFirebaseAuth();
      final fb.User guestUser = createAnonymousFirebaseUser();
      when(() => guestAuth.currentUser).thenReturn(guestUser);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: guestRecorder.record,
        firebaseAuth: guestAuth,
        isFirebaseInitialized: true,
      );
      await pushLoginFromTrigger(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      expect(
        guestRecorder.events,
        equals(const <AppLoginEvent>[_screenOpened, _screenClosed]),
      );
    });

    testWidgets('T-34-SCREEN-10: 앱 함수가 동기로 던져도 소셜 성공 뒤 home 으로 '
        '간다', (tester) async {
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      final firebaseAuth = createSignedOutFirebaseAuth();
      stubGoogleSuccess(repository, firebaseAuth);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: (AppLoginEventInput input) =>
            throw StateError('handler failed'),
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(find.text('HomeStub'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('T-34-SCREEN-11: 진행 중 정식 사용자가 되고 화면이 먼저 내려가면 '
        '성공 끝남이 한 번 오고 닫힘은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      final firebaseAuth = createSignedOutFirebaseAuth();
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      final GoRouter router = await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      // 진행 표시가 돌아 settle 하지 않는다.
      await tester.pump();

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[_screenOpened, _googlePressed]),
      );

      final fb.User signedInUser = createSignedInFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(signedInUser);
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('HomeStub'), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleSucceeded,
        ]),
      );

      pending.complete(createSignInSuccess());
      await tester.pumpAndSettle();

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleSucceeded,
        ]),
      );
    });

    testWidgets('T-34-SCREEN-12: 진행 중 게스트로 뒤로 가 화면이 내려가면 닫힘만 '
        '오고, 그 뒤 시도가 끝나도 끝남은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      // 진행 표시가 돌아 settle 하지 않는다.
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('Trigger'), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _screenClosed,
        ]),
      );

      pending.complete(createSignInSuccess());
      await tester.pumpAndSettle();

      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _screenClosed,
        ]),
      );
    });

    testWidgets('T-34-SCREEN-13: push 로 연 화면 위 계정 연결 시트의 이메일 경로는 '
        '화면 열림과 화면 닫힘을 잇달아 한 번씩 보낸다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            existingProvider: AccountProvider.email,
          ),
        ),
      );

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      final Finder emailButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(emailButton);
      await tester.tap(emailButton);
      await tester.pumpAndSettle();

      expect(find.text('EmailLoginStub'), findsOneWidget);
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

    testWidgets('T-34-SCREEN-19: push 로 연 화면에서 계정 연결 시트의 이메일 경로를 '
        '지난 뒤 이메일 화면에서 돌아와 다시 지나면 열림 · 닫힘 짝이 오지 '
        '않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            existingProvider: AccountProvider.email,
          ),
        ),
      );
      final Finder emailButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(FilledButton),
      );

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      await tester.ensureVisible(emailButton);
      await tester.tap(emailButton);
      await tester.pumpAndSettle();

      expect(find.text('EmailLoginStub'), findsOneWidget);
      final firstTrip = List<AppLoginEvent>.of(recorder.events);
      expect(firstTrip.length, 5);
      expect(firstTrip.sublist(0, 3), const <AppLoginEvent>[
        _screenOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
      expect(
        firstTrip.sublist(3),
        unorderedEquals(const <AppLoginEvent>[_screenOpened, _screenClosed]),
      );

      // 이메일 화면에서 뒤로 — 넘어갈 때 새로 그려진 로그인 화면으로 돌아온다.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('EmailLoginStub'), findsNothing);

      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      await tester.ensureVisible(emailButton);
      await tester.tap(emailButton);
      await tester.pumpAndSettle();

      // 두 번째에도 이메일 화면에 닿았다 — 짝이 없는 것이 헛통과가 아니다.
      expect(find.text('EmailLoginStub'), findsOneWidget);
      expect(recorder.events.length, 7);
      expect(
        recorder.events.sublist(5),
        equals(const <AppLoginEvent>[_googlePressed, _googleAccountExists]),
      );
    });

    testWidgets('T-34-SCREEN-14: 화면이 완전히 내려간 뒤에도 닫힘과 함께 온 읽기 함수가 '
        '앱 provider 를 읽는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await pushLoginFromTrigger(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsNothing);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[_screenOpened, _screenClosed]),
      );
      // 화면이 사라진 뒤에도 읽기는 던지지 않고 덮어 쓴 값을 돌려준다.
      expect(recorder.inputs.last.read(isFirebaseInitializedProvider), isTrue);
    });

    testWidgets('T-34-SCREEN-15: 실패로 화면이 남은 뒤 같은 수단을 다시 누르면 누름이 '
        '다시 오고 취소 끝남으로 끝난다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      var callCount = 0;
      when(repository.signInWithGoogle).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          return const Result<User>.failure(TooManyRequests());
        }
        return null;
      });

      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await pushLoginFromTrigger(tester);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          AppLoginEvent(
            kind: AppLoginEventKind.finished,
            surface: AppLoginSurface.loginScreen,
            method: AccountProvider.google,
            outcome: AppLoginOutcome.failed,
            failure: AppLoginFailure.tooManyRequests,
          ),
          _googlePressed,
          _googleCancelled,
        ]),
      );
    });

    testWidgets('T-34-SCREEN-17: go 로 연 화면 위 계정 연결 시트의 이메일 경로는 화면이 '
        '그대로라 열림 · 닫힘을 더 보내지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository(
        shouldStubReloadUser: true,
      );
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            existingProvider: AccountProvider.email,
          ),
        ),
      );

      final GoRouter router = await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      router.go(AppRoutes.login);
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      final Finder emailButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(emailButton);
      await tester.tap(emailButton);
      await tester.pumpAndSettle();

      expect(find.text('EmailLoginStub'), findsOneWidget);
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

  group('계정 연결 시트 경로 A 로그인 실패 이벤트', () {
    // debug fb-limited-sheet-user-mismatch — 경로 A 는 기존 provider 로그인
    // 뒤 연결하므로 실패는 로그인 단계 실패뿐이고, 경로 B 처럼 시트가 남는다.
    // 예전의 「재인증 필요 → /login 이동」 갈래(화면 열림 · 닫힘)는 없어졌다.
    testWidgets('T-34-SCREEN-16: push 로 연 화면 위 계정 연결 시트 경로 A 의 로그인 '
        '실패는 시트가 남아 열림 · 닫힘을 더 보내지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: _createReauthConflictRepository(),
      );
      await pushLoginFromTrigger(tester);
      await _tapReauthLinkButton(tester);

      expect(find.byType(AccountLinkingSheet), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _screenOpened,
          _googlePressed,
          _googleAccountExists,
        ]),
      );
    });

    testWidgets('T-34-SCREEN-18: go 로 연 화면 위 계정 연결 시트 경로 A 의 로그인 '
        '실패는 화면이 그대로라 열림 · 닫힘을 더 보내지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final GoRouter router = await pumpScreenEventsHarness(
        tester,
        onLoginEvent: recorder.record,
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
