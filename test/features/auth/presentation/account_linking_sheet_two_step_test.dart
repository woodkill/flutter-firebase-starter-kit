// Phase 16 Plan 16-19 Task 2/3 — AccountLinkingSheet 2단계 reactive 플로우
// 회귀 테스트 (**hook 미주입 · 실제 repository 경로**).
//
// **CR-02 리뷰 요구사항 근거:** 16-REVIEW-FIX.md § Skipped Issues 의
// "hook 주입으로 repository 를 우회하는 테스트" anchor 에 대응해, 본 파일은
// `onExistingProviderSignIn` 을 **한 건도 주입하지 않고** `authRepositoryProvider`
// override 만으로 시트 → repository 경로를 실제로 통과시킨다.
//
// 역할 분담:
//   - 본 파일 (TS1~TS7) — 실 repository 경로 (hook 주입 0).
//   - account_linking_sheet_custom_token_test.dart — hook seam 계약 (주입 O).
//
// 7 behavior (mockup surface-a-two-step-reactive.md 경로 A/B/C/D):
//   TS1: CT↔CT end-to-end — 서버 already-exists(existingProvider=kakao,
//        pendingCredential 부재) → 시트 CTA 탭 → signInWithExistingProvider
//        1회 호출 + linkCustomTokenProviderArm verifyNever (경로 B)
//   TS2: 성공 후속 — 시트 닫힘 + 안내 SnackBar + /home 라우팅
//   TS3: 취소(null) — 시트 유지 + 네비게이션 0
//   TS4: 실패 graceful (고른 계정의 이메일 충돌) — 실패 SnackBar +
//        시트 유지 + 네비게이션 0 + 예외 전파 0
//   TS4b (WR-01, 2차·4차 리뷰): 실패 문구가 순환 안내
//        (errorAccountExistsWithUnknownProvider = "처음 가입한 방식으로 다시
//        로그인해 주세요") 로 collapse 되지 않고 transient / 결정적 실패
//        (고른 계정의 이메일 충돌) / 그 외로 분리된다 — 결정적 실패에
//        "잠시 후 다시 시도" 어휘가 붙지 않음을 함께 잠근다
//   TS5: native 회귀 (A1) — pendingCredential 존재 시 linkPendingNativeCredential
//        호출 + signInWithExistingProvider verifyNever (경로 A 변경 0)
//   TS6: naver 기존 — 과거 graceful 차단 분기 제거 확인 (경로 B 정상 수행)
//   TS7: email 기존 — repository 호출 0 + /login/email 라우팅 (경로 C 는
//        자동 link 0 계약 유지, 도착지만 Phase 16.1 로 재정렬)

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/kakao_auth_strategy.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/data/pending_link_outcome.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/account_linking_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/auth_in_progress_overlay.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/email_login_screen.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/keep_hangul_words_finder.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

/// client-side `account-exists-with-different-credential` 이 보존하는 native
/// pending credential 대역 (경로 A 진입 조건).
const Object _kPendingCredential = Object();

/// 킷 하네스의 로그인 이벤트 함수 — 아무것도 하지 않는다(사용자 파일의 함수가
/// 킷 시험에 섞이지 않게 한다).
void _ignoreLoginEvent(AppLoginEventInput input) {}

void main() {
  late _MockAuthRepository mockRepo;

  setUpAll(() {
    registerFallbackValue(AccountProvider.kakao);
  });

  setUp(() {
    mockRepo = _MockAuthRepository();
  });

  /// 모바일 portrait viewport — modal bottom sheet 하단 컨텐츠 hit-test 함정
  /// 회피 (memory feedback_test_viewport_ensure_visible).
  Future<void> usePortraitSurface(
    WidgetTester tester, {
    Size size = const Size(400, 800),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  /// modal bottom sheet entrance 애니메이션 settle (pumpAndSettle 은
  /// BrandedSocialButton 비동기 자산 디코딩으로 hang 가능 → 명시적 다단계 pump).
  Future<void> settleSheetEntrance(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
  }

  /// LoginScreen 을 GoRouter 가 감싸는 harness 를 [tester] 로 pump 한다.
  ///
  /// [ProviderScope] 는 `pumpWidget` 의 직접 인자다 (riverpod_lint root 판정).
  ///
  /// **hook 주입 0** — LoginScreen 은 pendingCredential 만 전달하므로 시트는
  /// `authRepositoryProvider` 를 직접 read 한다 (CR-02 요구사항).
  Future<void> pumpHarness(
    WidgetTester tester, {
    required AccountProvider existingProvider,
    Object? pendingCredential,
    Locale locale = const Locale('en'),
  }) async {
    when(() => mockRepo.signInWithKakao()).thenAnswer(
      (_) async => Result<User>.failure(
        AccountExistsWithDifferentCredential(
          email: 'collide@example.com',
          existingProvider: existingProvider,
          pendingCredential: pendingCredential,
        ),
      ),
    );
    final router = GoRouter(
      initialLocation: AppRoutes.login,
      routes: [
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) =>
              const LoginScreen(onLoginEvent: _ignoreLoginEvent),
        ),
        GoRoute(
          path: AppRoutes.emailLogin,
          builder: (context, state) => const EmailLoginScreen(),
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
            KakaoAuthStrategy(),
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
  }

  /// 충돌 → 시트 노출까지 진행한다 (login screen 의 Kakao 버튼 탭).
  Future<void> openSheet(
    WidgetTester tester, {
    required AccountProvider existingProvider,
    Object? pendingCredential,
    Locale locale = const Locale('en'),
    Size surfaceSize = const Size(400, 800),
  }) async {
    await usePortraitSurface(tester, size: surfaceSize);
    await pumpHarness(
      tester,
      existingProvider: existingProvider,
      pendingCredential: pendingCredential,
      locale: locale,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BrandedSocialButton).first);
    await settleSheetEntrance(tester);
    expect(find.byType(AccountLinkingSheet), findsOneWidget);
  }

  /// 시트 안 CTA 를 탭한다 (form-tail 좌표 hit-test 회피 — ensureVisible 명시).
  Future<void> tapSheetCta(WidgetTester tester) async {
    final sheetButton = find.descendant(
      of: find.byType(AccountLinkingSheet),
      matching: find.byType(BrandedSocialButton),
    );
    await tester.ensureVisible(sheetButton);
    await tester.pump();
    await tester.tap(sheetButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// step 1 로그인 성공 응답 fixture.
  Result<User> successResult() => Result<User>.success(
    User(
      uid: 'u1',
      email: 'collide@example.com',
      emailVerified: true,
      createdAt: DateTime.utc(2026),
      providerIds: const ['kakao'],
    ),
  );

  group('TS1 — CT↔CT end-to-end (경로 B, hook 미주입)', () {
    testWidgets(
      '서버 already-exists(kakao) 시트 CTA 탭 → signInWithExistingProvider 1회 + '
      'linkCustomTokenProviderArm verifyNever',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer((_) async => successResult());
        when(
          () => mockRepo.linkCustomTokenProviderArm(
            targetProvider: any(named: 'targetProvider'),
          ),
        ).thenAnswer((_) async => null);

        await openSheet(tester, existingProvider: AccountProvider.kakao);
        await tapSheetCta(tester);

        verify(
          () => mockRepo.signInWithExistingProvider(
            provider: AccountProvider.kakao,
          ),
        ).called(1);
        verifyNever(
          () => mockRepo.linkCustomTokenProviderArm(
            targetProvider: any(named: 'targetProvider'),
          ),
        );
      },
    );
  });

  group('TS2 — 성공 후속 (시트 닫힘 + 안내 SnackBar + /home)', () {
    testWidgets(
      'step 1 성공 → 시트 pop + accountLinkingSignInThenLinkHint SnackBar + /home',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer((_) async => successResult());

        await openSheet(tester, existingProvider: AccountProvider.kakao);
        await tapSheetCta(tester);
        await tester.pump(const Duration(seconds: 1));

        expect(find.byType(AccountLinkingSheet), findsNothing);
        expect(
          find.text(
            'Signed in with your Kakao account. You can add other sign-in '
            'methods in Settings > My Account > Link an account.',
          ),
          findsOneWidget,
        );
        expect(find.text('HOME'), findsOneWidget);
      },
    );
  });

  group('TS3 — 취소 (경로 D silent no-op)', () {
    testWidgets('step 1 null 반환 → 시트 유지 + 네비게이션 0', (tester) async {
      when(
        () => mockRepo.signInWithExistingProvider(
          provider: any(named: 'provider'),
        ),
      ).thenAnswer((_) async => null);

      await openSheet(tester, existingProvider: AccountProvider.kakao);
      await tapSheetCta(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(AccountLinkingSheet), findsOneWidget);
      expect(find.text('HOME'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('TS4 — 실패 graceful (경로 D, 고른 계정의 이메일 충돌)', () {
    testWidgets(
      'Failure(AccountExistsWithDifferentCredential) → 실패 SnackBar + 시트 유지 + '
      '네비게이션 0 + 예외 전파 0',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer(
          (_) async => const Result<User>.failure(
            AccountExistsWithDifferentCredential(
              email: 'collide@example.com',
              existingProvider: AccountProvider.kakao,
            ),
          ),
        );

        await openSheet(tester, existingProvider: AccountProvider.kakao);
        await tapSheetCta(tester);
        await tester.pump(const Duration(seconds: 1));

        // WR-01 (4차 리뷰): 순환 안내도, "잠시 후 다시 시도" 도 아닌
        // 결정적 실패 전용 문구 (같은 실패를 되풀이하는 재시도 차단).
        expect(
          find.text(
            'The email on the account you chose is already used by another '
            "account, so you couldn't sign in. Check that it's the Kakao "
            'account you signed up with, or use another sign-in method '
            'below.',
          ),
          findsOneWidget,
        );
        // 재시도 어휘 미노출 — 이 실패는 재시도로 해소되지 않는다.
        expect(find.textContaining('try again later'), findsNothing);
        expect(find.byType(AccountLinkingSheet), findsOneWidget);
        expect(find.text('HOME'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  // WR-01 (2차 리뷰) — step 1 실패를 errorAccountExistsWithUnknownProvider 로
  // collapse 하면, 사용자는 바로 그 순간 시트가 지목한 "처음 가입한 방식" 으로
  // 로그인을 시도해 실패한 상태이므로 지시가 자기 자신을 가리키는 순환이
  // 된다. 프로젝트가 이미 한 번 진단하고 고친 collapse 패턴의 재발 방지.
  group('TS4b — WR-01: step 1 실패 문구 분리 (순환 안내 회귀 잠금)', () {
    /// step 1 실패 시 순환 안내 문구가 노출되지 않음을 단언한다.
    void expectNoCircularGuidance(WidgetTester tester) {
      expect(
        find.text(
          'This email is already registered with another sign-in method. '
          'Please sign in with the method you originally used.',
        ),
        findsNothing,
      );
    }

    testWidgets(
      'Failure(NoInternetConnection) → transient 문구 (재시도 유도) + 순환 안내 0',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer(
          (_) async => const Result<User>.failure(NoInternetConnection()),
        );

        await openSheet(tester, existingProvider: AccountProvider.kakao);
        await tapSheetCta(tester);
        await tester.pump(const Duration(seconds: 1));

        expect(
          find.text(
            "Couldn't sign in due to a network or service error. "
            'Please try again later.',
          ),
          findsOneWidget,
        );
        expectNoCircularGuidance(tester);
        expect(find.byType(AccountLinkingSheet), findsOneWidget);
        expect(find.text('HOME'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Failure(TooManyRequests) → transient 문구 (동일 arm)', (
      tester,
    ) async {
      when(
        () => mockRepo.signInWithExistingProvider(
          provider: any(named: 'provider'),
        ),
      ).thenAnswer((_) async => const Result<User>.failure(TooManyRequests()));

      await openSheet(tester, existingProvider: AccountProvider.kakao);
      await tapSheetCta(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(
        find.text(
          "Couldn't sign in due to a network or service error. "
          'Please try again later.',
        ),
        findsOneWidget,
      );
      expectNoCircularGuidance(tester);
    });

    // 4차 WR-01 · quick 261208-i1b — 이메일 충돌(다시 시도해도 같은 결과)이
    // transient / catch-all arm 으로 되돌아가면 "잠시 후 다시 시도" 안내가
    // 붙어 같은 실패를 되풀이하게 된다. 전용 arm 을 잠근다.
    testWidgets(
      'Failure(AccountExistsWithDifferentCredential) → 결정적 실패 전용 문구 + '
      '재시도 어휘 0 + 순환 안내 0',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer(
          (_) async => const Result<User>.failure(
            AccountExistsWithDifferentCredential(
              email: 'collide@example.com',
              // 예외의 수단은 이메일 주인 계정의 수단이라 시트 수단과 다를 수
              // 있다. 문구 라벨이 시트 수단(kakao)에서 오는지 가르려고 다르게 둔다.
              existingProvider: AccountProvider.google,
            ),
          ),
        );

        await openSheet(tester, existingProvider: AccountProvider.kakao);
        await tapSheetCta(tester);
        await tester.pump(const Duration(seconds: 1));

        expect(
          find.text(
            'The email on the account you chose is already used by another '
            "account, so you couldn't sign in. Check that it's the Kakao "
            'account you signed up with, or use another sign-in method '
            'below.',
          ),
          findsOneWidget,
        );
        // "Please try again later." 계열 (transient / catch-all) 미노출.
        expect(find.textContaining('try again later'), findsNothing);
        expectNoCircularGuidance(tester);
        expect(find.byType(AccountLinkingSheet), findsOneWidget);
      },
    );

    // quick 261208-i1b — ko 는 줄바꿈이 가장 긴 locale 이다. 좁은 폭(360dp)에서
    // 사용자 승인 문구가 카카오 라벨을 펼친 원문 그대로 오류 없이 뜬다.
    testWidgets('ko 360dp — 이메일 충돌 문구가 카카오 라벨로 펼쳐져 오류 없이 뜬다', (tester) async {
      when(
        () => mockRepo.signInWithExistingProvider(
          provider: any(named: 'provider'),
        ),
      ).thenAnswer(
        (_) async => const Result<User>.failure(
          AccountExistsWithDifferentCredential(
            email: 'collide@example.com',
            existingProvider: AccountProvider.kakao,
          ),
        ),
      );

      await openSheet(
        tester,
        existingProvider: AccountProvider.kakao,
        locale: const Locale('ko'),
        surfaceSize: const Size(360, 800),
      );
      await tapSheetCta(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(
        findKeepHangulWordsText(
          '고른 계정의 이메일을 다른 계정이 이미 쓰고 있어 로그인하지 '
          '못했습니다. 가입할 때 쓴 카카오 계정이 맞는지 확인하거나, '
          '아래에서 다른 방식으로 로그인해 주세요.',
        ),
        findsOneWidget,
      );
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Failure(UnknownException) → catch-all 문구 + 순환 안내 0', (
      tester,
    ) async {
      when(
        () => mockRepo.signInWithExistingProvider(
          provider: any(named: 'provider'),
        ),
      ).thenAnswer((_) async => const Result<User>.failure(UnknownException()));

      await openSheet(tester, existingProvider: AccountProvider.kakao);
      await tapSheetCta(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(
        find.text("Couldn't sign you in. Please try again later."),
        findsOneWidget,
      );
      expectNoCircularGuidance(tester);
      expect(find.byType(AccountLinkingSheet), findsOneWidget);
    });
  });

  group('TS5 — 경로 A (native + pendingCredential) 진입 분기', () {
    // 경로 A 의 「기존 provider 로그인 → 보류 자격증명 1회 연결」 은 repository
    // 한 호출(linkPendingNativeCredential) 안에서 끝난다 — 시트가 경로 B 의
    // signInWithExistingProvider 를 따로 부르지 않는다 (debug
    // fb-limited-sheet-user-mismatch).
    testWidgets(
      'pendingCredential 존재 native 충돌 → linkPendingNativeCredential 호출 + '
      '시트의 signInWithExistingProvider 직접 호출 0',
      (tester) async {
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
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer((_) async => successResult());

        await openSheet(
          tester,
          existingProvider: AccountProvider.google,
          pendingCredential: _kPendingCredential,
        );
        await tapSheetCta(tester);

        verify(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: AccountProvider.google,
            pendingCredential: any(named: 'pendingCredential'),
          ),
        ).called(1);
        verifyNever(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        );
      },
    );
  });

  group('TS6 — naver 기존 provider (graceful 차단 분기 제거 확인)', () {
    testWidgets(
      'existingProvider=naver CTA 탭 → signInWithExistingProvider(naver) 호출',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer((_) async => successResult());

        await openSheet(tester, existingProvider: AccountProvider.naver);
        await tapSheetCta(tester);

        verify(
          () => mockRepo.signInWithExistingProvider(
            provider: AccountProvider.naver,
          ),
        ).called(1);
      },
    );
  });

  group('TS7 — email 기존 provider (경로 C: 자동 link 0 유지 · 도착지 재정렬)', () {
    testWidgets(
      'existingProvider=email CTA 탭 → repository 호출 0 + /login/email 도착',
      (tester) async {
        when(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        ).thenAnswer((_) async => successResult());

        await usePortraitSurface(tester);
        await pumpHarness(tester, existingProvider: AccountProvider.email);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BrandedSocialButton).first);
        await settleSheetEntrance(tester);
        expect(find.byType(AccountLinkingSheet), findsOneWidget);

        // email 은 BrandedSocialButton 이 아닌 FilledButton fallback 이다.
        final emailCta = find.descendant(
          of: find.byType(AccountLinkingSheet),
          matching: find.byType(FilledButton),
        );
        await tester.ensureVisible(emailCta);
        await tester.pump();
        await tester.tap(emailCta);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        verifyNever(
          () => mockRepo.signInWithExistingProvider(
            provider: any(named: 'provider'),
          ),
        );
        verifyNever(
          () => mockRepo.linkPendingNativeCredential(
            existingProvider: any(named: 'existingProvider'),
            pendingCredential: any(named: 'pendingCredential'),
          ),
        );
        expect(find.byType(AccountLinkingSheet), findsNothing);
        expect(find.text('HOME'), findsNothing);
        expect(find.byType(EmailLoginScreen), findsOneWidget);
        // CR-01 회귀 가드 — chooser 를 스택에 남긴 채 form 을 push 해야
        // 한다. go() 단독 착지면 스택 원소가 1개라 back 버튼이 렌더되지
        // 않아 소셜 chooser 도달 경로가 사라진다.
        expect(
          find.byType(BackButton),
          findsOneWidget,
          reason: 'CR-01: form 전용 화면은 항상 chooser 로 복귀 가능해야 한다',
        );
      },
    );
  });

  // --- WR-05 (Phase 09 review) — step 1 진행 중 sheet dismiss 차단 ---

  group('WR-05 — step 1 진행 중에는 시트 자체가 잠긴다', () {
    /// step 1 을 보류시킨 채 "진행 중" 상태에 고정한다.
    ///
    /// `signInWithExistingProvider` 가 완료되지 않는 Future 를 돌려주면
    /// `_isLinking == true` 구간에 머무른다 — 실제 IdP OAuth 왕복이 수 초
    /// 걸리는 상황의 재현이다. 이 구간에 시트가 닫히면 `!mounted` 조기
    /// return 때문에 pop(true) · 안내 SnackBar · /home 이 모두 유실되는데
    /// Firebase 세션은 이미 성립해 있다.
    Future<Completer<Result<User>>> enterLinkingState(
      WidgetTester tester,
    ) async {
      final gate = Completer<Result<User>>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete(successResult());
      });
      when(
        () => mockRepo.signInWithExistingProvider(
          provider: any(named: 'provider'),
        ),
      ).thenAnswer((_) => gate.future);

      await openSheet(tester, existingProvider: AccountProvider.kakao);
      await tapSheetCta(tester);

      // 전제 확인 — 진행 중 오버레이가 떠 있어야 이후 단언이 의미를 갖는다.
      expect(find.byType(AuthInProgressOverlay), findsOneWidget);
      return gate;
    }

    testWidgets('barrier 탭으로 닫히지 않는다 (PopScope 가 maybePop 을 차단)', (
      tester,
    ) async {
      await enterLinkingState(tester);

      // 시트 바깥 상단 = barrier 영역.
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.byType(AccountLinkingSheet),
        findsOneWidget,
        reason: '진행 중 barrier 탭으로 시트가 닫히면 로그인 결과가 유실된다',
      );
    });

    testWidgets('drag 내림으로 닫히지 않는다 — PopScope 로는 막히지 않는 경로다 '
        '(ModalBottomSheet 의 onClosing 이 maybePop 이 아니라 Navigator.pop 을 '
        '직접 호출하므로 별도 drag 차단기가 필요하다)', (tester) async {
      await enterLinkingState(tester);

      await tester.drag(
        find.byType(AccountLinkingSheet),
        const Offset(0, 600),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.byType(AccountLinkingSheet),
        findsOneWidget,
        reason: '진행 중 drag 로 시트가 닫히면 로그인 결과가 유실된다',
      );
    });

    testWidgets('대조군 — 진행 중이 아니면 barrier 탭으로 정상 dismiss 된다 '
        '(WR-05 수정이 시트를 영구 잠금으로 굳히지 않았음을 보증)', (tester) async {
      await openSheet(tester, existingProvider: AccountProvider.kakao);

      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(AccountLinkingSheet), findsNothing);
    });

    testWidgets('잠금이 풀린 뒤(step 1 성공) 시트가 닫히고 /home 으로 이동한다 '
        '— 잠금이 결과 전달을 방해하지 않음을 보증', (tester) async {
      final gate = await enterLinkingState(tester);

      gate.complete(successResult());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.byType(AccountLinkingSheet), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
    });
  });
}
