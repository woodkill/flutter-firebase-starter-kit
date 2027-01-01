import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/facebook_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/naver_auth_strategy.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/domain/user.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_auth_cta.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_field.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/form_error_banner.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_sign_in_section.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_notifier.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

/// [AuthRepository] 를 mocktail 로 대체하기 위한 Mock.
class _MockAuthRepository extends Mock implements AuthRepository {}

/// [LoginScreen] 을 영문 로케일 + [AppTheme.light] 주입 상태로 pump 한다.
Future<void> _pumpLogin(
  WidgetTester tester,
  _MockAuthRepository mockRepo,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockRepo),
        activeStrategiesProvider.overrideWithValue(const <AuthStrategy>[
          GoogleAuthStrategy(),
          AppleAuthStrategy(),
          FacebookAuthStrategy(),
        ]),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LoginScreen(onLoginEvent: _ignoreLoginEvent),
      ),
    ),
  );
  await tester.pump();
}

/// 킷 하네스의 로그인 이벤트 함수 — 아무것도 하지 않는다(사용자 파일의 함수가
/// 킷 시험에 섞이지 않게 한다).
void _ignoreLoginEvent(AppLoginEventInput input) {}

void main() {
  late _MockAuthRepository mockRepo;

  setUp(() {
    mockRepo = _MockAuthRepository();
  });

  group('LoginScreen', () {
    testWidgets('6. 소셜 버튼 3개(Google + Apple + Facebook) 렌더링 — '
        'Phase 13.2 caller refactor 후 모든 provider 가 '
        'BrandedSocialButton 단일 위임', (tester) async {
      when(() => mockRepo.signInWithFacebook()).thenAnswer((_) async => null);
      await _pumpLogin(tester, mockRepo);
      // Phase 13.2 R7/R8 (옵션 A pivot, Wave 0 lock D-94) — Facebook 분기도
      // BrandedSocialButton.facebook 위임 (Meta 공식 자상 PNG + Apple
      // SignInWithAppleButton 패턴 mirror — 라벨은 `BrandedSocialButton` 의
      // 공통 골격이 로고 옆에 그린다).
      // Google/Apple/Facebook 3 provider 모두 BrandedSocialButton 단일
      // 위임 — sign_in_button 패키지 의존 폐기 (R10).
      expect(find.byType(SocialButton), findsNWidgets(3));
      expect(find.byType(BrandedSocialButton), findsNWidgets(3));
    });

    testWidgets('7. OrDivider "or" 텍스트가 표시된다', (tester) async {
      await _pumpLogin(tester, mockRepo);
      expect(find.text('or'), findsOneWidget);
    });

    testWidgets('8. 소셜 버튼 영역이 EmailAuthCta 위에 위치한다 (Phase 16.1 SC 1)', (
      tester,
    ) async {
      await _pumpLogin(tester, mockRepo);

      // Plan 13.1-08 — 첫 SocialButton (Google) 의 위치를 검증 (분기와 무관하게
      // SocialButton wrapper 는 모든 분기에서 사용됨).
      // Phase 16.1 — A 에서 이메일 form 이 제거되어 비교 대상이 EmailField 에서
      // 격하 CTA ([EmailAuthCta]) 로 바뀌었다. 좌표 비교 구조는 동일하다.
      final firstSocialButton = tester.getTopLeft(
        find.byType(SocialButton).first,
      );
      final emailCta = tester.getTopLeft(find.byType(EmailAuthCta));
      expect(
        firstSocialButton.dy,
        lessThan(emailCta.dy),
        reason: '소셜 버튼 영역이 이메일 CTA 위에 배치되어야 한다',
      );
    });

    // -----------------------------------------------------------------
    // Phase 8 Apple 로그인 시나리오 (AUTH-03-15, 16, 17)
    // Phase 9: 플랫폼 분기 제거(D-04). 통일 순서 Google→Apple→Facebook.
    // Phase 13.1-08: Apple 버튼은 두 번째(index 1) SocialButton — 내부적으로
    // BrandedSocialButton.apple() 의 자체 render (Apple 공식 Logo-only SVG +
    // 외부 텍스트 라벨 layer) 를 사용한다. Phase 13.3 Wave 4 Step 2 이전의
    // SDK 위제(SignInWithAppleButton) 위임은 그 시점에 폐기됐다.
    // -----------------------------------------------------------------
    group('LoginScreen Apple sign-in integration', () {
      /// Apple 버튼 finder — 통일 순서에서 두 번째(index 1) SocialButton.
      Finder findAppleButton() => find.byType(SocialButton).at(1);

      testWidgets('AUTH-03-15: Apple 로그인 성공 시 FormErrorBanner에 에러 없음 '
          '(navigation은 resolveAuthRedirect 위임)', (tester) async {
        when(() => mockRepo.signInWithApple()).thenAnswer(
          (_) async => Result<User>.success(
            User(
              uid: 'apple-uid',
              email: 'x@privaterelay.appleid.com',
              emailVerified: true,
              displayName: 'Apple User',
              createdAt: DateTime.utc(2026, 4, 11),
              providerIds: const <String>['apple.com'],
            ),
          ),
        );
        when(() => mockRepo.signInWithFacebook()).thenAnswer((_) async => null);

        await _pumpLogin(tester, mockRepo);
        await tester.pumpAndSettle();

        // D-04: 통일 순서에서 Apple 버튼은 두 번째.
        await tester.tap(findAppleButton());
        await tester.pumpAndSettle();

        // Repository 호출 검증.
        verify(() => mockRepo.signInWithApple()).called(1);

        // 소셜 영역 FormErrorBanner.exception == null (에러 없음).
        final banner = tester.widget<FormErrorBanner>(
          find.descendant(
            of: find.byType(SocialSignInSection),
            matching: find.byType(FormErrorBanner),
          ),
        );
        expect(banner.exception, isNull);
      });

      testWidgets(
        'AUTH-03-16: Apple 에러(ServiceUnavailable) 시 FormErrorBanner 표시',
        (tester) async {
          when(() => mockRepo.signInWithApple()).thenAnswer(
            (_) async => const Result<User>.failure(ServiceUnavailable()),
          );
          when(
            () => mockRepo.signInWithFacebook(),
          ).thenAnswer((_) async => null);

          await _pumpLogin(tester, mockRepo);
          await tester.pumpAndSettle();

          // D-04: 통일 순서에서 Apple 버튼은 두 번째.
          await tester.tap(findAppleButton());
          await tester.pumpAndSettle();

          final banner = tester.widget<FormErrorBanner>(
            find.descendant(
              of: find.byType(SocialSignInSection),
              matching: find.byType(FormErrorBanner),
            ),
          );
          expect(banner.exception, isA<ServiceUnavailable>());
        },
      );

      testWidgets('AUTH-03-17 (Phase 9.2 D-31 / Phase 16.1 SC 1): Apple '
          'AccountExistsWithDifferentCredential(email) 시 이메일 자동 채움 0 — '
          'A 에 이메일 필드 자체가 없고 소셜 배너만 표시된다', (tester) async {
        when(() => mockRepo.signInWithApple()).thenAnswer(
          (_) async => const Result<User>.failure(
            AccountExistsWithDifferentCredential(
              email: 'collision@example.com',
            ),
          ),
        );
        when(() => mockRepo.signInWithFacebook()).thenAnswer((_) async => null);

        await _pumpLogin(tester, mockRepo);
        await tester.pumpAndSettle();

        // D-04: 통일 순서에서 Apple 버튼은 두 번째.
        await tester.tap(findAppleButton());
        await tester.pumpAndSettle();

        // (Phase 9.2 D-31 / R3) D-10 자동 채움 + focus 호출 제거의 후속.
        // Phase 16.1 SC 1 — A 는 chooser 로 감산되어 EmailField 가 아예
        // 렌더되지 않으므로 "자동 채움 0" 이 구조적으로 보장된다. 원래 단언
        // (controller.text.isEmpty / focusNode 미포커스) 의 의도를 보존하면서
        // SC 1 회귀 가드로 강화한 형태다. exception.email 필드 자체는 보존
        // (Phase 17 부활 anchor — server-side provider 매핑 input).
        expect(find.byType(EmailField), findsNothing);

        // 소셜 영역 FormErrorBanner에는 여전히 에러가 표시되어야 한다 —
        // setState({_socialError = err, _emailError = null}) 블록 보존.
        final banner = tester.widget<FormErrorBanner>(
          find.descendant(
            of: find.byType(SocialSignInSection),
            matching: find.byType(FormErrorBanner),
          ),
        );
        expect(banner.exception, isA<AccountExistsWithDifferentCredential>());
      });
    });

    // -----------------------------------------------------------------
    // Phase 16.4 Naver FormErrorBanner surface joint (T-16.4-NAVER-BANNER-01,
    // 02). AUTH-03-15/16 (Apple) 은 이 surface joint 를 이미 provider-agnostic
    // 하게 mirror 하지만 Naver 전용 경로는 어떤 FormErrorBanner 테스트도 덮지
    // 않았다 (16.4-VALIDATION.md G-1/G-2). 이 group 은 `activeStrategiesProvider`
    // 를 Naver 단독으로 override 하는 로컬 pump helper 를 사용하며, 공유
    // `_pumpLogin` (Google/Apple/Facebook 3-strategy) 은 수정하지 않는다.
    // -----------------------------------------------------------------
    group('LoginScreen Naver sign-in banner surface joint (16.4)', () {
      /// [LoginScreen] 을 Naver 단독 활성 strategy 로 pump 한다 — 공유
      /// `_pumpLogin` 과 달리 Naver 버튼 index 를 모호하지 않게 고정한다.
      Future<void> pumpLoginNaverOnly(
        WidgetTester tester,
        _MockAuthRepository mockRepo,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(mockRepo),
              activeStrategiesProvider.overrideWithValue(const <AuthStrategy>[
                NaverAuthStrategy(),
              ]),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const LoginScreen(onLoginEvent: _ignoreLoginEvent),
            ),
          ),
        );
        await tester.pump();
      }

      /// Naver 버튼 finder — 단독 override 라 유일한 SocialButton 이다.
      ///
      /// index 신뢰는 이 finder 가 아니라 각 테스트가 탭 직전에 세우는
      /// `findsOneWidget` 단언이 보장한다 (strategy 목록이 늘면 그 단언이
      /// 먼저 깨져 「어느 버튼을 눌렀는지 모른 채 통과」 를 막는다).
      Finder findNaverButton() => find.byType(SocialButton).first;

      testWidgets('T-16.4-NAVER-BANNER-01: Naver 로그인 실패(ServiceUnavailable, '
          '레버 2 재개방 승격) 시 FormErrorBanner 에 ServiceUnavailable 표시', (
        tester,
      ) async {
        when(() => mockRepo.signInWithNaver()).thenAnswer(
          (_) async => const Result<User>.failure(ServiceUnavailable()),
        );

        await pumpLoginNaverOnly(tester, mockRepo);
        await tester.pumpAndSettle();

        // 단독 override 이므로 유일한 SocialButton 이 Naver 버튼이다.
        expect(
          find.byType(SocialButton),
          findsOneWidget,
          reason:
              'Naver 단독 override 에서 SocialButton 은 정확히 1개여야 '
              '(Naver 버튼) index 신뢰가 성립한다',
        );
        await tester.ensureVisible(findNaverButton());
        await tester.tap(findNaverButton());
        await tester.pumpAndSettle();

        verify(() => mockRepo.signInWithNaver()).called(1);

        final banner = tester.widget<FormErrorBanner>(
          find.descendant(
            of: find.byType(SocialSignInSection),
            matching: find.byType(FormErrorBanner),
          ),
        );
        expect(
          banner.exception,
          isA<ServiceUnavailable>(),
          reason:
              '레버 2 (custom-tab 재개방 승격) 의 사용자 가시 결과 — '
              'ServiceUnavailable 이 FormErrorBanner 에 표시돼야 한다',
        );
      });

      testWidgets(
        'T-16.4-NAVER-BANNER-02: Naver 로그인 취소(null, D-45 silent cancel) 시 FormErrorBanner.exception 은 null — 이 테스트는 실기기 취소 측정(WINDOWS.md row 6)을 대체하지 않는 방어 계층이다',
        (tester) async {
          when(() => mockRepo.signInWithNaver()).thenAnswer((_) async => null);

          await pumpLoginNaverOnly(tester, mockRepo);
          await tester.pumpAndSettle();

          expect(
            find.byType(SocialButton),
            findsOneWidget,
            reason:
                'Naver 단독 override 에서 SocialButton 은 정확히 1개여야 '
                '(Naver 버튼) index 신뢰가 성립한다',
          );
          await tester.ensureVisible(findNaverButton());
          await tester.tap(findNaverButton());
          await tester.pumpAndSettle();

          verify(() => mockRepo.signInWithNaver()).called(1);

          final banner = tester.widget<FormErrorBanner>(
            find.descendant(
              of: find.byType(SocialSignInSection),
              matching: find.byType(FormErrorBanner),
            ),
          );
          expect(
            banner.exception,
            isNull,
            reason: 'D-45 silent cancel — null 결과는 배너를 채우면 안 된다',
          );
        },
      );
    });

    group('WR-01 — 이메일 제출 ↔ 소셜 교차 잠금', () {
      testWidgets('loginProvider 가 AsyncLoading 이면 chooser 의 소셜 버튼이 모두 비활성', (
        tester,
      ) async {
        final completer = Completer<Result<User>>();
        when(
          () => mockRepo.signInWithEmail(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) => completer.future);

        await _pumpLogin(tester, mockRepo);
        await tester.pumpAndSettle();

        // 제출 전: 소셜 섹션은 열려 있다.
        expect(
          tester
              .widget<SocialSignInSection>(find.byType(SocialSignInSection))
              .isFormLoading,
          isFalse,
        );

        // `/login/email` 에서 제출이 시작된 상황을 재현한다 — chooser 는
        // form 화면 아래에 mount 된 채 loginProvider 를 watch 한다.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(LoginScreen)),
        );
        unawaited(
          container
              .read(loginProvider.notifier)
              .submit(email: 'user@example.com', password: 'pw'),
        );
        await tester.pump();

        expect(
          tester
              .widget<SocialSignInSection>(find.byType(SocialSignInSection))
              .isFormLoading,
          isTrue,
          reason: 'WR-01: 이메일 제출 중 chooser 소셜 섹션이 잠겨야 한다',
        );
        for (final branded in tester.widgetList<BrandedSocialButton>(
          find.byType(BrandedSocialButton),
        )) {
          expect(
            branded.onPressed,
            isNull,
            reason:
                'WR-01: 제출 중 소셜 arm 이 동시 in-flight 가 되면 auth '
                'state 가 마지막 완료자에 좌우된다 (T-07-05 / T-08-60)',
          );
        }

        completer.complete(const Result<User>.failure(InvalidCredentials()));
        await tester.pumpAndSettle();
      });
    });

    // --- IN-04 (Phase 09 review) — 소셜 실패 배너 잔류 ---

    group('IN-04 — 새 시도 시작 시 직전 provider 의 실패 배너를 비운다', () {
      Finder socialBanner() => find.descendant(
        of: find.byType(SocialSignInSection),
        matching: find.byType(FormErrorBanner),
      );

      AppException? bannerException(WidgetTester tester) =>
          tester.widget<FormErrorBanner>(socialBanner()).exception;

      testWidgets('Google 실패 배너가 뜬 뒤 Apple 을 탭해 **취소**하면 '
          'Google 배너가 사라진다 (취소는 조용히 AsyncData 로 복귀하므로, '
          '배너가 남으면 사용자는 Apple 이 실패했다고 오해한다)', (tester) async {
        when(() => mockRepo.signInWithGoogle()).thenAnswer(
          (_) async => const Result<User>.failure(ServiceUnavailable()),
        );
        when(() => mockRepo.signInWithFacebook()).thenAnswer((_) async => null);
        // Apple 은 사용자 취소 — repository 계약상 null.
        when(() => mockRepo.signInWithApple()).thenAnswer((_) async => null);

        await _pumpLogin(tester, mockRepo);
        await tester.pumpAndSettle();

        // 1) Google 실패 → 배너 표시 (전제).
        await tester.tap(find.byType(SocialButton).first);
        await tester.pumpAndSettle();
        expect(
          bannerException(tester),
          isA<ServiceUnavailable>(),
          reason: '전제: Google 실패 배너가 떠 있어야 한다',
        );

        // 2) Apple 탭 → 취소 → 배너가 남아 있으면 안 된다.
        await tester.tap(find.byType(SocialButton).at(1));
        await tester.pumpAndSettle();

        expect(
          bannerException(tester),
          isNull,
          reason: 'IN-04: 다른 provider 시도 시작 시 직전 배너는 비워져야 한다',
        );
      });

      testWidgets('같은 provider 재시도 성공 시에도 직전 실패 배너가 남지 않는다', (tester) async {
        when(() => mockRepo.signInWithFacebook()).thenAnswer((_) async => null);
        when(() => mockRepo.signInWithGoogle()).thenAnswer(
          (_) async => const Result<User>.failure(ServiceUnavailable()),
        );

        await _pumpLogin(tester, mockRepo);
        await tester.pumpAndSettle();

        await tester.tap(find.byType(SocialButton).first);
        await tester.pumpAndSettle();
        expect(bannerException(tester), isA<ServiceUnavailable>());

        // 재시도는 성공.
        when(() => mockRepo.signInWithGoogle()).thenAnswer(
          (_) async => Result<User>.success(
            User(
              uid: 'g-uid',
              email: 'g@example.com',
              emailVerified: true,
              createdAt: DateTime.utc(2026, 4, 11),
              providerIds: const <String>['google.com'],
            ),
          ),
        );
        await tester.tap(find.byType(SocialButton).first);
        await tester.pumpAndSettle();

        expect(bannerException(tester), isNull);
      });
    });
  });
}
