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
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/account_linking_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/auth_required.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_auth_cta.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/login_prompt_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_starter_kit/shared/widgets/keep_hangul_words_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/login_event_harness.dart';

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

/// 충돌 시점에 보존된 pending credential 자리 값.
const Object _kPendingCredential = Object();

/// 시트 열림.
const AppLoginEvent _sheetOpened = AppLoginEvent(
  kind: AppLoginEventKind.opened,
  surface: AppLoginSurface.loginSheet,
);

/// 시트 로그인 없이 닫힘.
const AppLoginEvent _sheetClosed = AppLoginEvent(
  kind: AppLoginEventKind.closed,
  surface: AppLoginSurface.loginSheet,
);

/// 시트 Google 누름.
const AppLoginEvent _googlePressed = AppLoginEvent(
  kind: AppLoginEventKind.pressed,
  surface: AppLoginSurface.loginSheet,
  method: AccountProvider.google,
);

/// 시트 Google 끝남 · 성공.
const AppLoginEvent _googleSucceeded = AppLoginEvent(
  kind: AppLoginEventKind.finished,
  surface: AppLoginSurface.loginSheet,
  method: AccountProvider.google,
  outcome: AppLoginOutcome.success,
);

/// 시트 Google 끝남 · 실패 · 계정 충돌.
const AppLoginEvent _googleAccountExists = AppLoginEvent(
  kind: AppLoginEventKind.finished,
  surface: AppLoginSurface.loginSheet,
  method: AccountProvider.google,
  outcome: AppLoginOutcome.failed,
  failure: AppLoginFailure.accountExists,
);

/// 시트 고정 헤더의 제목 finder — 끌어내림의 시작점이다(목록 스크롤 밖).
Finder findSheetTitle() => find
    .descendant(
      of: find.byType(LoginPromptSheet),
      matching: find.byType(KeepHangulWordsText),
    )
    .first;

/// 소셜 성공 뒤 시트가 닫히고 home 에 왔는지 확인한다.
void expectSheetGoneAtHome() {
  expect(find.byType(LoginPromptSheet), findsNothing);
  expect(find.text('HomeStub'), findsOneWidget);
}

void main() {
  group('로그인 시트 이벤트', () {
    testWidgets('T-34-SHEET-01: 시트를 열면 열림이, 소셜 수단을 누르면 그 수단의 누름이 '
        '넘어온 함수로 온다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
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
    testWidgets('T-34-SHEET-04: 네트워크 실패면 network 실패 끝남이 오고 시트는 '
        '남는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(NoInternetConnection()),
      );

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        AppLoginEvent(
          kind: AppLoginEventKind.finished,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
          outcome: AppLoginOutcome.failed,
          failure: AppLoginFailure.network,
        ),
      ]);
      expect(find.byType(LoginPromptSheet), findsOneWidget);
    });

    testWidgets('T-34-SHEET-05: 킷 오류 계층 밖 오류면 service_unavailable 실패 '
        '끝남이 온다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      when(
        repository.signInWithGoogle,
      ).thenAnswer((_) async => throw StateError('raw failure'));

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        AppLoginEvent(
          kind: AppLoginEventKind.finished,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.google,
          outcome: AppLoginOutcome.failed,
          failure: AppLoginFailure.serviceUnavailable,
        ),
      ]);
      expect(find.byType(LoginPromptSheet), findsOneWidget);
    });

    testWidgets('T-34-SHEET-06: 기존 수단을 모르는 계정 충돌은 account_exists 이고 '
        '넘어온 값에 이메일 · 원인이 없다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'pii-34@example.com',
            cause: 'secret-cause-34',
          ),
        ),
      );

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
      for (final AppLoginEvent event in recorder.events) {
        final text = event.toString();
        expect(text, isNot(contains('@')));
        expect(text, isNot(contains('pii-34')));
        expect(text, isNot(contains('secret-cause-34')));
      }
      expect(find.byType(AccountLinkingSheet), findsNothing);
    });

    testWidgets('T-34-SHEET-07: 기존 수단을 아는 계정 충돌도 account_exists 이고 '
        '그 뒤 계정 연결 시트가 뜬다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'pii-34@example.com',
            existingProvider: AccountProvider.google,
            pendingCredential: _kPendingCredential,
          ),
        ),
      );

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
    });

    testWidgets('T-34-SHEET-08: 「이메일로 계속」 은 이메일 누름만 보내고 닫힘은 '
        '오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpSheetEventsHarness(tester, onLoginEvent: recorder.record);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EmailAuthCta));
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        AppLoginEvent(
          kind: AppLoginEventKind.pressed,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.email,
        ),
      ]);
      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(find.text('EmailLoginStub'), findsOneWidget);
    });

    testWidgets('T-34-SHEET-09: 시스템 뒤로 · 끌어내림으로 닫으면 매번 닫힘이 '
        '온다', (tester) async {
      final recorder = LoginEventRecorder();

      await pumpSheetEventsHarness(tester, onLoginEvent: recorder.record);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _sheetClosed,
      ]);

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      final double sheetHeight = tester
          .getSize(find.byType(LoginPromptSheet))
          .height;
      await tester.drag(findSheetTitle(), Offset(0, sheetHeight * 0.7));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _sheetClosed,
        _sheetOpened,
        _sheetClosed,
      ]);
    });

    testWidgets('T-34-SHEET-10: 계정 연결 시트에서 연결이 성공해 두 시트가 닫히면 '
        '닫힘은 오지 않는다', (tester) async {
      registerFallbackValue(AccountProvider.google);
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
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
      ).thenAnswer((_) async => createSignInSuccess());

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      final Finder linkButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(BrandedSocialButton),
      );
      await tester.ensureVisible(linkButton);
      await tester.tap(linkButton);
      await tester.pumpAndSettle();

      expect(find.byType(AccountLinkingSheet), findsNothing);
      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
    });

    testWidgets('T-34-SHEET-11: 계정 연결 시트의 이메일 경로는 시트 닫힘과 화면 '
        '열림을 잇달아 한 번씩 보낸다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      when(repository.signInWithGoogle).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            existingProvider: AccountProvider.email,
          ),
        ),
      );

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        loginPage: LoginScreen(onLoginEvent: recorder.record),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      final Finder emailButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(emailButton);
      await tester.tap(emailButton);
      await tester.pumpAndSettle();

      const screenOpened = AppLoginEvent(
        kind: AppLoginEventKind.opened,
        surface: AppLoginSurface.loginScreen,
      );
      final List<AppLoginEvent> events = recorder.events;
      expect(events.length, 5);
      expect(events.sublist(0, 3), const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
      expect(
        events.sublist(3),
        unorderedEquals(const <AppLoginEvent>[_sheetClosed, screenOpened]),
      );
      expect(events.where((e) => e == _sheetClosed).length, 1);
      expect(events.where((e) => e == screenOpened).length, 1);
    });

    testWidgets('T-34-SHEET-12: 앱 함수가 동기로 던져도 소셜 성공 뒤 시트가 닫히고 '
        'home 으로 간다', (tester) async {
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      stubGoogleSuccess(repository, firebaseAuth);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: (AppLoginEventInput input) =>
            throw StateError('handler failed'),
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expectSheetGoneAtHome();
    });

    testWidgets('T-34-SHEET-13: 앱 함수가 실패한 Future 를 돌려줘도 소셜 성공 뒤 '
        '시트가 닫히고 home 으로 간다', (tester) async {
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      stubGoogleSuccess(repository, firebaseAuth);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: (AppLoginEventInput input) =>
            Future<void>.error(StateError('handler failed')),
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expectSheetGoneAtHome();
    });

    testWidgets('T-34-SHEET-14: 앱 함수가 끝나지 않아도 소셜 성공 뒤 시트가 닫히고 '
        'home 으로 간다', (tester) async {
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      stubGoogleSuccess(repository, firebaseAuth);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: (AppLoginEventInput input) => Completer<void>().future,
        repository: repository,
        firebaseAuth: firebaseAuth,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expectSheetGoneAtHome();
    });

    testWidgets('T-34-SHEET-15: AuthRequired 가 띄운 시트의 열림이 넘긴 함수로 '
        '온다', (tester) async {
      final recorder = LoginEventRecorder();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
        useAuthRequired: true,
      );
      await tester.tap(find.byType(AuthRequired));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsOneWidget);
      expect(recorder.events, const <AppLoginEvent>[_sheetOpened]);
    });

    testWidgets('T-34-SHEET-16: 진행 중 같은 수단을 한 프레임에 두 번 눌러도 누름은 '
        '한 번이다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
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
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pump();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
      ]);
    });

    testWidgets('T-34-SHEET-17: 게스트에게 시트가 떠 있는 채 다른 화면으로 가면 '
        '닫힘이 온다', (tester) async {
      final recorder = LoginEventRecorder();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);

      final GoRouter router = await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(find.text('HomeStub'), findsOneWidget);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _sheetClosed,
      ]);
    });

    testWidgets('T-34-SHEET-18: 진행 중 정식 사용자가 되고 시트가 먼저 치워지면 '
        '성공 끝남이 한 번 오고 닫힘은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      final GoRouter router = await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pump();
      final fb.User signedInUser = createSignedInFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(signedInUser);
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleSucceeded,
      ]);

      pending.complete(createSignInSuccess());
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleSucceeded,
      ]);
    });

    testWidgets('T-34-SHEET-19: 진행 중 끌어내린 뒤 닫히는 동안 정식 사용자가 되면 '
        '성공 끝남 하나만 온다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pump();
      final double sheetHeight = tester
          .getSize(find.byType(LoginPromptSheet))
          .height;
      // 진행 표시가 시트 안 입력을 막지만 끌어내림은 시트 바깥 틀이 받는다.
      await tester.drag(
        findSheetTitle(),
        Offset(0, sheetHeight * 0.7),
        warnIfMissed: false,
      );
      // 놓는 순간 닫기가 시작된다 — 어떤 pump 보다 먼저 정식 사용자로 바꾼다.
      final fb.User signedInUser = createSignedInFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(signedInUser);
      await tester.pump();

      expect(find.byType(LoginPromptSheet), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleSucceeded,
      ]);

      pending.complete(createSignInSuccess());
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleSucceeded,
      ]);
    });

    testWidgets('T-34-SHEET-20: 게스트가 소셜 수단과 「이메일로 계속」 을 한 프레임에 '
        '누르고 시도가 끝나지 않으면 성공도 닫힘도 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      // 소셜 누름 뒤 첫 rebuild 전이라 「이메일로 계속」 이 아직 눌린다.
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.tap(find.byType(EmailAuthCta), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(find.text('EmailLoginStub'), findsOneWidget);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        AppLoginEvent(
          kind: AppLoginEventKind.pressed,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.email,
        ),
      ]);

      pending.complete(createSignInSuccess());
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        AppLoginEvent(
          kind: AppLoginEventKind.pressed,
          surface: AppLoginSurface.loginSheet,
          method: AccountProvider.email,
        ),
      ]);
    });

    testWidgets('T-34-SHEET-21: 진행 중 게스트로 시트가 치워지면 닫힘만 오고, 그 뒤 '
        '시도가 끝나도 끝남은 오지 않는다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);
      final pending = Completer<Result<User>?>();
      when(repository.signInWithGoogle).thenAnswer((_) => pending.future);

      final GoRouter router = await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      // 진행 표시가 돌아 settle 하지 않는다.
      await tester.pump();
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _sheetClosed,
      ]);

      pending.complete(createSignInSuccess());
      await tester.pumpAndSettle();

      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _sheetClosed,
      ]);
    });

    testWidgets('T-34-SHEET-22: 시트가 완전히 치워진 뒤에도 닫힘과 함께 온 읽기 함수가 '
        '앱 provider 를 읽는다', (tester) async {
      final recorder = LoginEventRecorder();
      final firebaseAuth = createSignedOutFirebaseAuth();
      final fb.User guest = createAnonymousFirebaseUser();
      when(() => firebaseAuth.currentUser).thenReturn(guest);

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        firebaseAuth: firebaseAuth,
        isFirebaseInitialized: true,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.events, const <AppLoginEvent>[
        _sheetOpened,
        _sheetClosed,
      ]);
      // 시트가 사라진 뒤에도 읽기는 던지지 않고 덮어 쓴 값을 돌려준다.
      expect(recorder.inputs.last.read(isFirebaseInitializedProvider), isTrue);
    });

    testWidgets('T-34-SHEET-23: 실패로 시트가 남은 뒤 같은 수단을 다시 누르면 누름이 '
        '다시 오고 취소 끝남으로 끝난다', (tester) async {
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
      var callCount = 0;
      when(repository.signInWithGoogle).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          return const Result<User>.failure(NoInternetConnection());
        }
        return null;
      });

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsOneWidget);
      expect(
        recorder.events,
        equals(const <AppLoginEvent>[
          _sheetOpened,
          _googlePressed,
          AppLoginEvent(
            kind: AppLoginEventKind.finished,
            surface: AppLoginSurface.loginSheet,
            method: AccountProvider.google,
            outcome: AppLoginOutcome.failed,
            failure: AppLoginFailure.network,
          ),
          _googlePressed,
          AppLoginEvent(
            kind: AppLoginEventKind.finished,
            surface: AppLoginSurface.loginSheet,
            method: AccountProvider.google,
            outcome: AppLoginOutcome.cancelled,
          ),
        ]),
      );
    });

    testWidgets('T-34-SHEET-24: 계정 연결 시트의 재인증 필요 경로는 화면 열림과 시트 '
        '닫힘을 잇달아 한 번씩 보낸다', (tester) async {
      registerFallbackValue(AccountProvider.google);
      final recorder = LoginEventRecorder();
      final repository = createCancellingAuthRepository();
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

      await pumpSheetEventsHarness(
        tester,
        onLoginEvent: recorder.record,
        repository: repository,
        loginPage: LoginScreen(onLoginEvent: recorder.record),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(findSocialButton(kProviderIdGoogle));
      await tester.pumpAndSettle();
      final Finder linkButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(BrandedSocialButton),
      );
      await tester.ensureVisible(linkButton);
      await tester.tap(linkButton);
      await tester.pumpAndSettle();

      const screenOpened = AppLoginEvent(
        kind: AppLoginEventKind.opened,
        surface: AppLoginSurface.loginScreen,
      );
      final List<AppLoginEvent> events = recorder.events;
      expect(events.length, 5);
      expect(events.sublist(0, 3), const <AppLoginEvent>[
        _sheetOpened,
        _googlePressed,
        _googleAccountExists,
      ]);
      expect(
        events.sublist(3),
        unorderedEquals(const <AppLoginEvent>[screenOpened, _sheetClosed]),
      );
      expect(events.where((e) => e == _sheetClosed).length, 1);
      expect(events.where((e) => e == screenOpened).length, 1);
    });
  });
}
