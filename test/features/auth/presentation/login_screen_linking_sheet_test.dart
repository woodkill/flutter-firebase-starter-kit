// Phase 16 Plan 16-08 Task 2 — login/signup catch path 의 AccountLinkingSheet
// wiring + sheet link action 검증.
//
// 5 behavior:
//   T1: social notifier AsyncError(existingProvider=google, isNative) →
//       AccountLinkingSheet 노출 + inline FormErrorBanner 미노출 (sheet 우선)
//   T2: existingProvider == null (unknown) → sheet 미노출 + FormErrorBanner
//       inline 노출 (R2 회귀 0)
//   T3: sheet provider 버튼 tap → linkPendingNativeCredential 호출 → linked →
//       sheet pop(true) + /home 이동 (안내 SnackBar 0) · signedInOnly → 경로 B
//       와 같은 step 2 안내 + /home · 연결 대기 중 시트가 먼저 내려가도 안내 ·
//       이동 유지 (debug fb-limited-sheet-user-mismatch)
//   T4: sheet dismiss/cancel (TextButton) → pop(false) + linkedProviders 변경 0
//   T5 (viewport): sheet provider 버튼이 viewport 밖이면 ensureVisible 후 tap
//   T6 · T7: 경로 A 실패 = 로그인 단계 실패 → 경로 B 와 같은 로그인 실패 문구 ·
//       시트 유지 (연결 실패 문구 · 재로그인 라우팅 0)
//   T-17-APPCHECK-05: 경로 A · 경로 B 로그인 실패가 AppCheckFailedException 이면
//       SnackBar = ko errorAppCheckFailed · 시트 유지 · 라우팅 0
//       (Phase 17 D-42 · D-43)

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/data/pending_link_outcome.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/account_linking_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/form_error_banner.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_sign_in_section.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/keep_hangul_words_finder.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

/// client-side `account-exists-with-different-credential` 이 보존하는 native
/// pending credential 대역 (Plan 16-19 경로 A 진입 조건).
const Object _kPendingCredential = Object();

/// 킷 하네스의 로그인 이벤트 함수 — 아무것도 하지 않는다(사용자 파일의 함수가
/// 킷 시험에 섞이지 않게 한다).
void _ignoreLoginEvent(AppLoginEventInput input) {}

void main() {
  late _MockAuthRepository mockRepo;

  setUpAll(() {
    registerFallbackValue(AccountProvider.google);
  });

  setUp(() {
    mockRepo = _MockAuthRepository();
  });

  /// 모바일 portrait viewport 로 설정한다 — modal bottom sheet 하단 컨텐츠가
  /// default 800x600 landscape 밖에 위치해 hit-test 실패하는 함정 회피
  /// (memory feedback_test_viewport_ensure_visible).
  Future<void> usePortraitSurface(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  /// modal bottom sheet entrance 애니메이션을 완전히 settle 시킨다 —
  /// `pumpAndSettle` 은 BrandedSocialButton 비동기 자산 디코딩으로 hang 될
  /// 수 있어 명시적 다단계 pump 로 sheet slide-up 종료 후 안정화한다.
  Future<void> settleSheetEntrance(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
  }

  /// LoginScreen 을 GoRouter 가 감싸는 harness 를 [tester] 로 pump 한다 —
  /// sheet → context.go(/home) 검증 가능. /home 진입 시 sentinel 'HOME' 텍스트
  /// 노출. [ProviderScope] 는 `pumpWidget` 의 직접 인자다 (riverpod_lint root
  /// 판정). 라우팅 단언용으로 만든 [GoRouter] 를 돌려준다.
  Future<GoRouter> pumpHarness(
    WidgetTester tester, {
    required Result<User>? Function() onGoogleSignIn,
    Locale locale = const Locale('en'),
  }) async {
    when(
      () => mockRepo.signInWithGoogle(),
    ).thenAnswer((_) async => onGoogleSignIn());
    final router = GoRouter(
      initialLocation: AppRoutes.login,
      routes: [
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) =>
              const LoginScreen(onLoginEvent: _ignoreLoginEvent),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) => const Scaffold(body: Text('HOME')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(mockRepo),
          activeStrategiesProvider.overrideWithValue(const <AuthStrategy>[
            GoogleAuthStrategy(),
          ]),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    return router;
  }

  /// 경로 B step 2 안내 문구 (en · provider = Google) — 경로 A signedInOnly 도
  /// 같은 문구다.
  final signInThenLinkHint = lookupAppLocalizations(
    const Locale('en'),
  ).accountLinkingSignInThenLinkHint('Google');

  /// 경로 A 시트(Google · pendingCredential 보존)를 열고 시트 버튼을 탭한다.
  /// 라우팅 단언용 [GoRouter] 를 돌려준다.
  Future<GoRouter> openPathASheetAndTap(WidgetTester tester) async {
    final router = await pumpHarness(
      tester,
      onGoogleSignIn: () => const Result<User>.failure(
        AccountExistsWithDifferentCredential(
          email: 'collide@example.com',
          existingProvider: AccountProvider.google,
          pendingCredential: _kPendingCredential,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BrandedSocialButton).first);
    await settleSheetEntrance(tester);
    expect(find.byType(AccountLinkingSheet), findsOneWidget);

    final sheetButton = find.descendant(
      of: find.byType(AccountLinkingSheet),
      matching: find.byType(BrandedSocialButton),
    );
    await tester.ensureVisible(sheetButton);
    await tester.tap(sheetButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return router;
  }

  group('T1 — native account-exists → AccountLinkingSheet 노출', () {
    testWidgets(
      'AsyncError(existingProvider=google, isNative) → sheet 노출 + inline banner 미노출',
      (tester) async {
        await usePortraitSurface(tester);
        await pumpHarness(
          tester,
          onGoogleSignIn: () => const Result<User>.failure(
            AccountExistsWithDifferentCredential(
              email: 'collide@example.com',
              existingProvider: AccountProvider.google,
              // Plan 16-19: native arm(경로 A) 진입 조건 — client-side
              // account-exists 충돌은 pendingCredential 을 보존한다.
              pendingCredential: _kPendingCredential,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(BrandedSocialButton).first);
        await settleSheetEntrance(tester);

        // sheet 노출 (sheet 안 BrandedSocialButton + dismiss TextButton).
        expect(find.byType(AccountLinkingSheet), findsOneWidget);
        // inline FormErrorBanner 에 account-exists 미표시 (sheet 우선).
        final inlineBanner = tester.widget<FormErrorBanner>(
          find.descendant(
            of: find.byType(SocialSignInSection),
            matching: find.byType(FormErrorBanner),
          ),
        );
        expect(
          inlineBanner.exception,
          isNot(isA<AccountExistsWithDifferentCredential>()),
        );
      },
    );
  });

  group('T2 — unknown provider → FormErrorBanner inline (R2 회귀 0)', () {
    testWidgets(
      'existingProvider == null → sheet 미노출 + FormErrorBanner inline 노출',
      (tester) async {
        await pumpHarness(
          tester,
          onGoogleSignIn: () => const Result<User>.failure(
            AccountExistsWithDifferentCredential(email: 'old@example.com'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(BrandedSocialButton).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // sheet 미노출.
        expect(find.byType(AccountLinkingSheet), findsNothing);
        // inline FormErrorBanner 에 account-exists 표시 (R2 baseline).
        final inlineBanner = tester.widget<FormErrorBanner>(
          find.descendant(
            of: find.byType(SocialSignInSection),
            matching: find.byType(FormErrorBanner),
          ),
        );
        expect(
          inlineBanner.exception,
          isA<AccountExistsWithDifferentCredential>(),
        );
        // unknown fallback 메시지 verbatim.
        expect(
          find.text(
            'This email is already registered with another sign-in method. '
            'Please sign in with the method you originally used.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('T3 — sheet provider 버튼 tap → link 성공 → /home', () {
    testWidgets(
      'sheet Google 버튼 tap → linkPendingNativeCredential 호출 → /home 이동',
      (tester) async {
        await usePortraitSurface(tester);
        when(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: any(named: 'existingProvider'),
            pendingCredential: any(named: 'pendingCredential'),
          ),
        ).thenAnswer(
          (_) async => const Result<PendingLinkOutcome>.success(
            PendingLinkOutcome.linked,
          ),
        );

        await pumpHarness(
          tester,
          onGoogleSignIn: () => const Result<User>.failure(
            AccountExistsWithDifferentCredential(
              email: 'collide@example.com',
              existingProvider: AccountProvider.google,
              // Plan 16-19: native arm(경로 A) 진입 조건 — client-side
              // account-exists 충돌은 pendingCredential 을 보존한다.
              pendingCredential: _kPendingCredential,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 충돌 trigger → sheet 노출.
        await tester.tap(find.byType(BrandedSocialButton).first);
        await settleSheetEntrance(tester);
        expect(find.byType(AccountLinkingSheet), findsOneWidget);

        // sheet 안 Google BrandedSocialButton tap (sheet 내부 단일 버튼).
        final sheetButton = find.descendant(
          of: find.byType(AccountLinkingSheet),
          matching: find.byType(BrandedSocialButton),
        );
        await tester.ensureVisible(sheetButton);
        await tester.tap(sheetButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        verify(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: AccountProvider.google,
            pendingCredential: any(named: 'pendingCredential'),
          ),
        ).called(1);
        // /home 이동 확인.
        expect(find.text('HOME'), findsOneWidget);
        // 연결까지 됐으므로 「계정 연결에서 추가」 안내는 없다.
        expect(findKeepHangulWordsText(signInThenLinkHint), findsNothing);
      },
    );

    testWidgets('signedInOnly (로그인만 · 연결 건너뜀/실패) → 경로 B 와 같은 '
        'step 2 안내 SnackBar + /home', (tester) async {
      await usePortraitSurface(tester);
      when(
        () => mockRepo.linkPendingNativeCredential(
          existingProvider: any(named: 'existingProvider'),
          pendingCredential: any(named: 'pendingCredential'),
        ),
      ).thenAnswer(
        (_) async => const Result<PendingLinkOutcome>.success(
          PendingLinkOutcome.signedInOnly,
        ),
      );

      await openPathASheetAndTap(tester);
      await tester.pumpAndSettle();

      expect(find.text('HOME'), findsOneWidget);
      expect(findKeepHangulWordsText(signInThenLinkHint), findsOneWidget);
      expect(find.byType(AccountLinkingSheet), findsNothing);
    });

    testWidgets('연결 대기 중 auth guard 이동으로 시트가 먼저 내려가도 '
        'signedInOnly 안내 · /home 이 남는다', (tester) async {
      await usePortraitSurface(tester);
      final pending = Completer<Result<PendingLinkOutcome>?>();
      when(
        () => mockRepo.linkPendingNativeCredential(
          existingProvider: any(named: 'existingProvider'),
          pendingCredential: any(named: 'pendingCredential'),
        ),
      ).thenAnswer((_) => pending.future);

      final router = await openPathASheetAndTap(tester);
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
      // 로그인 성립 → userChanges → guard 가 /login 을 홈으로 바꾸는 상황을
      // 흉내낸다 — 시트 route 가 /login 과 함께 제거된다.
      router.go(AppRoutes.home);
      await tester.pumpAndSettle();
      expect(find.byType(AccountLinkingSheet), findsNothing);

      pending.complete(
        const Result<PendingLinkOutcome>.success(
          PendingLinkOutcome.signedInOnly,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('HOME'), findsOneWidget);
      expect(findKeepHangulWordsText(signInThenLinkHint), findsOneWidget);
    });
  });

  group('T4 — sheet dismiss/cancel → pop(false) + link 미호출', () {
    testWidgets(
      'TextButton "Sign in with another method" tap → sheet dismiss + link 미호출',
      (tester) async {
        await usePortraitSurface(tester);
        await pumpHarness(
          tester,
          onGoogleSignIn: () => const Result<User>.failure(
            AccountExistsWithDifferentCredential(
              email: 'collide@example.com',
              existingProvider: AccountProvider.google,
              // Plan 16-19: native arm(경로 A) 진입 조건 — client-side
              // account-exists 충돌은 pendingCredential 을 보존한다.
              pendingCredential: _kPendingCredential,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(BrandedSocialButton).first);
        await settleSheetEntrance(tester);
        expect(find.byType(AccountLinkingSheet), findsOneWidget);

        final dismissBtn = find.text('Sign in with another method');
        await tester.ensureVisible(dismissBtn);
        await tester.tap(dismissBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // sheet dismiss + linkedProviders 변경 0 (link 미호출).
        expect(find.byType(AccountLinkingSheet), findsNothing);
        verifyNever(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: any(named: 'existingProvider'),
            pendingCredential: any(named: 'pendingCredential'),
          ),
        );
      },
    );
  });

  group('T6 · T7 — 경로 A 실패 = 로그인 단계 실패 → 경로 B 와 같은 문구 · 시트 유지', () {
    // debug fb-limited-sheet-user-mismatch — 경로 A 는 기존 provider 로 먼저
    // 로그인하고, 로그인 뒤 연결 실패는 signedInOnly(성공 갈래)로 온다. 그래서
    // Failure 는 로그인 단계 실패뿐이고, 문구 · 시트 처리가 경로 B step 1 과
    // 같다 (연결 실패 문구 · 재로그인 라우팅을 쓰지 않는다).
    final en = lookupAppLocalizations(const Locale('en'));
    final cases = <String, (AppException, String)>{
      'ServiceUnavailable (예: 옛 user-mismatch 폴백)': (
        const ServiceUnavailable(),
        en.authSignInFailedTransient,
      ),
      'AccountExistsWithDifferentCredential (고른 계정의 이메일 충돌)': (
        // 예외의 수단(이메일 주인 계정)을 시트 수단(Google)과 다르게 둬,
        // 문구 라벨이 시트 수단에서 오는지 가른다.
        const AccountExistsWithDifferentCredential(
          existingProvider: AccountProvider.kakao,
        ),
        en.authSignInFailedEmailInUse('Google'),
      ),
      'ReauthenticationRequiredException (분류 밖)': (
        const ReauthenticationRequiredException(),
        en.authSignInFailedUnknown,
      ),
    };
    for (final entry in cases.entries) {
      testWidgets('${entry.key} → 로그인 실패 문구 · 시트 유지 · 이동 0', (tester) async {
        await usePortraitSurface(tester);
        final (exception, expectedCopy) = entry.value;
        when(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: any(named: 'existingProvider'),
            pendingCredential: any(named: 'pendingCredential'),
          ),
        ).thenAnswer(
          (_) async => Result<PendingLinkOutcome>.failure(exception),
        );

        final router = await openPathASheetAndTap(tester);

        verify(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: AccountProvider.google,
            pendingCredential: any(named: 'pendingCredential'),
          ),
        ).called(1);
        expect(findKeepHangulWordsText(expectedCopy), findsOneWidget);
        // 옛 경로 A 의 연결 실패 · 재로그인 문구는 더 이상 쓰지 않는다.
        expect(
          findKeepHangulWordsText(en.settingsLinkFailedTransient),
          findsNothing,
        );
        expect(findKeepHangulWordsText(en.authReauthRequired), findsNothing);
        // 시트 유지(재시도 · 하단 dismiss 가능) · 화면 이동 0.
        expect(find.byType(AccountLinkingSheet), findsOneWidget);
        expect(find.text('HOME'), findsNothing);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          AppRoutes.login,
        );
      });
    }
  });

  group('T5 — viewport: 좁은 화면에서 ensureVisible 후 tap', () {
    testWidgets('좁은 viewport (320x560) → sheet 버튼 ensureVisible 후 link 호출', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(
        () => mockRepo.linkPendingNativeCredential(
          existingProvider: any(named: 'existingProvider'),
          pendingCredential: any(named: 'pendingCredential'),
        ),
      ).thenAnswer(
        (_) async =>
            const Result<PendingLinkOutcome>.success(PendingLinkOutcome.linked),
      );

      await pumpHarness(
        tester,
        onGoogleSignIn: () => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'collide@example.com',
            existingProvider: AccountProvider.google,
            // Plan 16-19: native arm(경로 A) 진입 조건 — client-side
            // account-exists 충돌은 pendingCredential 을 보존한다.
            pendingCredential: _kPendingCredential,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BrandedSocialButton).first);
      await settleSheetEntrance(tester);
      expect(find.byType(AccountLinkingSheet), findsOneWidget);

      final sheetButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(BrandedSocialButton),
      );
      // 좁은 viewport 에서 CTA hit-test 회피 (ensureVisible 후 tap).
      await tester.ensureVisible(sheetButton);
      await tester.pump();
      await tester.tap(sheetButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      verify(
        () => mockRepo.linkPendingNativeCredential(
          existingProvider: AccountProvider.google,
          pendingCredential: any(named: 'pendingCredential'),
        ),
      ).called(1);
    });
  });

  group('T-17-APPCHECK-05: 연결 시트 App Check 문구 (Phase 17 D-42 · D-43)', () {
    const ko = Locale('ko');
    final appCheckCopy = lookupAppLocalizations(ko).errorAppCheckFailed;
    final reauthCopy = lookupAppLocalizations(ko).authReauthRequired;

    /// 시트를 열고 sheet provider 버튼을 탭한다. [pendingCredential] 이 있으면
    /// 경로 A(로그인 + 연결), 없으면 경로 B(step 1 로그인)다.
    Future<GoRouter> openSheetAndTap(
      WidgetTester tester, {
      required Object? pendingCredential,
    }) async {
      await usePortraitSurface(tester);
      final router = await pumpHarness(
        tester,
        locale: ko,
        onGoogleSignIn: () => Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'collide@example.com',
            existingProvider: AccountProvider.google,
            pendingCredential: pendingCredential,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BrandedSocialButton).first);
      await settleSheetEntrance(tester);
      expect(find.byType(AccountLinkingSheet), findsOneWidget);

      final sheetButton = find.descendant(
        of: find.byType(AccountLinkingSheet),
        matching: find.byType(BrandedSocialButton),
      );
      await tester.ensureVisible(sheetButton);
      await tester.tap(sheetButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      return router;
    }

    testWidgets('경로 A 로그인 실패 AppCheckFailedException → 전용 문구 · 시트 유지', (
      tester,
    ) async {
      when(
        () => mockRepo.linkPendingNativeCredential(
          existingProvider: any(named: 'existingProvider'),
          pendingCredential: any(named: 'pendingCredential'),
        ),
      ).thenAnswer(
        (_) async =>
            const Result<PendingLinkOutcome>.failure(AppCheckFailedException()),
      );

      final router = await openSheetAndTap(
        tester,
        pendingCredential: _kPendingCredential,
      );

      expect(findKeepHangulWordsText(appCheckCopy), findsOneWidget);
      expect(findKeepHangulWordsText(reauthCopy), findsNothing);
      // 실패는 시트 유지(경로 B 와 같음) · 화면 이동 0.
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
      expect(findKeepHangulWordsText('HOME'), findsNothing);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AppRoutes.login,
      );
    });

    testWidgets('경로 B step 1 로그인 실패 AppCheckFailedException → 전용 문구 · 시트 유지', (
      tester,
    ) async {
      when(
        () => mockRepo.signInWithExistingProvider(
          provider: any(named: 'provider'),
        ),
      ).thenAnswer(
        (_) async => const Result<User>.failure(AppCheckFailedException()),
      );

      final router = await openSheetAndTap(tester, pendingCredential: null);

      verify(
        () => mockRepo.signInWithExistingProvider(
          provider: AccountProvider.google,
        ),
      ).called(1);
      expect(findKeepHangulWordsText(appCheckCopy), findsOneWidget);
      expect(findKeepHangulWordsText(reauthCopy), findsNothing);
      // 실패는 시트 유지(재시도 가능) · 화면 이동 0.
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
      expect(findKeepHangulWordsText('HOME'), findsNothing);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AppRoutes.login,
      );
    });
  });
}
