import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/provider_id.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/facebook_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/kakao_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/line_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/naver_auth_strategy.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_auth_cta.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_field.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/or_divider.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/password_field.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_sign_in_section.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/features/auth/presentation/login_screen.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/brand_button_text_scale.dart';
import '../../../helpers/keep_hangul_words_finder.dart';

class _FakeFirebaseAuth extends Mock implements fb.FirebaseAuth {}

class _FakeAuthRepository extends Mock implements AuthRepository {}

/// 소셜 버튼 6개를 모두 켠 목록.
const List<AuthStrategy> _sixStrategies = <AuthStrategy>[
  GoogleAuthStrategy(),
  AppleAuthStrategy(),
  FacebookAuthStrategy(),
  KakaoAuthStrategy(),
  NaverAuthStrategy(),
  LineAuthStrategy(),
];

/// GoRouter 가 마지막으로 진입한 location 을 기록하는 recorder.
class LastLocationRecorder {
  /// 마지막으로 진입한 location (query 포함 URL).
  String? lastPushedLocation;
}

/// [LoginScreen] 을 [GoRouter] + [MaterialApp.router] 로 pump 한다.
///
/// `/login` 에서 시작하며, [AppRoutes.emailLogin] stub route 를 함께 등록해
/// chooser CTA 의 push 대상 (Phase 16.1 SC 2) 을 단언할 수 있게 한다.
/// Phase 16.1 에서 `?focus=email` 쿼리 진입 계약이 폐기되어 이 harness 는 더
/// 이상 쿼리 파라미터를 주입하지 않는다. [ProviderScope] 는 `pumpWidget` 의
/// 직접 인자다 (riverpod_lint root 판정).
///
/// [strategies] 는 `activeStrategiesProvider` 로 표시할 소셜 목록이다 —
/// 기본값은 Google · Apple · Facebook 3개이고, Phase 17.3 D-17 테스트는 빈
/// 목록(소셜 0개)을 넘긴다.
///
/// [locale] 은 화면 언어다 — 기본값은 en 이다.
Future<void> pumpWrapper(
  WidgetTester tester, {
  LastLocationRecorder? recorder,
  List<AuthStrategy> strategies = const <AuthStrategy>[
    GoogleAuthStrategy(),
    AppleAuthStrategy(),
    FacebookAuthStrategy(),
  ],
  Locale locale = const Locale('en'),
}) async {
  final mockAuth = _FakeFirebaseAuth();
  when(
    mockAuth.authStateChanges,
  ).thenAnswer((_) => const Stream<fb.User?>.empty());
  when(() => mockAuth.currentUser).thenReturn(null);

  final mockRepo = _FakeAuthRepository();
  when(mockRepo.signInWithGoogle).thenAnswer((_) async => null);
  when(mockRepo.signInWithApple).thenAnswer((_) async => null);
  when(mockRepo.signInWithFacebook).thenAnswer((_) async => null);

  final router = GoRouter(
    initialLocation: AppRoutes.login,
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (_, _) => const LoginScreen(onLoginEvent: _ignoreLoginEvent),
      ),
      GoRoute(
        path: AppRoutes.emailLogin,
        builder: (_, state) {
          recorder?.lastPushedLocation = state.uri.toString();
          return const Scaffold(
            body: Center(child: Text('EMAIL_LOGIN_REACHED')),
          );
        },
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        isFirebaseInitializedProvider.overrideWithValue(false),
        firebaseAuthProvider.overrideWithValue(mockAuth),
        authRepositoryProvider.overrideWithValue(mockRepo),
        activeStrategiesProvider.overrideWithValue(strategies),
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

/// 킷 하네스의 로그인 이벤트 함수 — 아무것도 하지 않는다(사용자 파일의 함수가
/// 킷 시험에 섞이지 않게 한다).
void _ignoreLoginEvent(AppLoginEventInput input) {}

void main() {
  group('LoginScreen chooser 레이아웃 회귀 가드 (Phase 16.1 SC 1/2)', () {
    testWidgets('D-31/SC 1: SocialSignInSection 이 EmailAuthCta 보다 트리 상단에 위치', (
      tester,
    ) async {
      await pumpWrapper(tester);
      await tester.pumpAndSettle();

      final socialFinder = find.byType(SocialSignInSection);
      final ctaFinder = find.byType(EmailAuthCta);
      expect(socialFinder, findsOneWidget);
      expect(ctaFinder, findsOneWidget);

      final socialOffset = tester.getTopLeft(socialFinder);
      final ctaOffset = tester.getTopLeft(ctaFinder);
      expect(
        socialOffset.dy,
        lessThan(ctaOffset.dy),
        reason: 'D-31: 소셜 섹션이 이메일 CTA 보다 상단에 위치해야 함',
      );
    });

    testWidgets(
      'D-31: OrDivider 1개가 SocialSignInSection 내부에 렌더 (기본 showOrDivider=true)',
      (tester) async {
        await pumpWrapper(tester);
        await tester.pumpAndSettle();
        expect(find.byType(OrDivider), findsOneWidget);
      },
    );

    testWidgets('D-04/D-31: Google/Apple/Facebook 3 소셜 버튼 라벨이 모두 렌더', (
      tester,
    ) async {
      await pumpWrapper(tester);
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(LoginScreen)),
      );
      // Phase 13.1 Gap-1 X2 (2026-05-09 자상화) — Google 자상이 wide 자상
      // baked-in 패턴 (라벨이 SVG 내부에 통합) 이라 `find.text(authGoogleSignIn)`
      // 무효. 대신 SocialButton (strategy.providerId == kProviderIdGoogle) 의
      // 렌더 존재 검증으로 의도 변경. Apple/Facebook 은 자체 render
      // (`BrandedSocialButton` 의 공통 골격) 가 Logo-only 자상 위에
      // 라벨을 외부 텍스트 layer 로 주입하므로 라벨 finder 유효 — Phase 13.3
      // Wave 4 Step 2 이후 Apple 도 SDK 위임이 아니다.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SocialButton && w.strategy.providerId == kProviderIdGoogle,
        ),
        findsOneWidget,
      );
      expect(find.text(l10n.authAppleSignIn), findsOneWidget);
      expect(find.text(l10n.authFacebookSignIn), findsOneWidget);
    });

    testWidgets('SC 2: EmailAuthCta 탭 시 /login/email 로 push 된다', (
      tester,
    ) async {
      final recorder = LastLocationRecorder();
      await pumpWrapper(tester, recorder: recorder);
      await tester.pumpAndSettle();

      // form-tail CTA 는 default 800x600 viewport 밖 좌표가 될 수 있고
      // hit-test 가 조용히 실패한다 (RESEARCH Pitfall 6). enterText 우회가
      // 없는 경로이므로 명시적 ensureVisible 이 필수다.
      final ctaFinder = find.byType(EmailAuthCta);
      await tester.ensureVisible(ctaFinder);
      await tester.pumpAndSettle();
      await tester.tap(ctaFinder);
      await tester.pumpAndSettle();

      expect(recorder.lastPushedLocation, isNotNull);
      expect(
        recorder.lastPushedLocation,
        contains(AppRoutes.emailLogin),
        reason: 'SC 2: 이메일 CTA 는 /login/email 로 push 해야 함',
      );
      expect(find.text('EMAIL_LOGIN_REACHED'), findsOneWidget);
    });

    testWidgets('SC 1: chooser 에 EmailField 가 렌더되지 않는다', (tester) async {
      await pumpWrapper(tester);
      await tester.pumpAndSettle();
      expect(find.byType(EmailField), findsNothing);
    });

    testWidgets('SC 1: chooser 에 PasswordField 가 렌더되지 않는다', (tester) async {
      await pumpWrapper(tester);
      await tester.pumpAndSettle();
      expect(find.byType(PasswordField), findsNothing);
    });
  });

  group('Phase 17.3 소셜 0개 로그인 화면 (D-17)', () {
    testWidgets('T-173-NOSOCIAL-02: 소셜 0개면 또는 구분선 없이 이메일로 계속 · 가입 링크만 (D-17)', (
      tester,
    ) async {
      await pumpWrapper(tester, strategies: const <AuthStrategy>[]);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(LoginScreen)),
      );
      // 구분선은 「소셜 버튼 또는 이메일」 을 가르는 것이라 버튼이 없으면
      // 그리지 않는다. 화면 구조(섹션 · CTA · 가입 링크)는 그대로다.
      expect(find.byType(SocialButton), findsNothing);
      expect(
        find.byType(OrDivider),
        findsNothing,
        reason: 'D-17: 표시할 소셜이 0개면 「또는」 구분선이 없어야 함',
      );
      expect(find.byType(EmailAuthCta), findsOneWidget);
      expect(
        find.widgetWithText(TextButton, l10n.authLoginNoAccount),
        findsOneWidget,
      );
    });
  });

  group('큰 글자 · 좁은 화면의 소셜 버튼 라벨', () {
    for (final locale in kBrandScaleLocales) {
      testWidgets('T-177-SCALE-01 (${locale.languageCode}): 글자 배율 2.0 · 폭 280 '
          '에서 버튼 6개의 라벨만 상한에서 멈춘다', (tester) async {
        applyLargeTextNarrowView(tester);

        final errors = await collectBrandScaleErrors(() async {
          await pumpWrapper(tester, strategies: _sixStrategies, locale: locale);
          await tester.pumpAndSettle();
        });

        expectBrandButtonLabelsCapped(
          tester,
          errors,
          surface: 'login',
          locale: locale,
          minButtons: 6,
        );

        // 상한은 버튼 라벨에만 걸린다 — 버튼 밖 글자는 기기 배율을 그대로
        // 따른다.
        final l10n = lookupAppLocalizations(locale);
        final cta = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: findKeepHangulWordsText(l10n.authContinueWithEmail),
            matching: find.byType(RichText),
          ),
        );
        expect(cta.textScaler.scale(14), 28);
      });
    }

    testWidgets('글자 배율 1.0 에서는 버튼 라벨이 제 크기(16)로 그려진다', (tester) async {
      applyLargeTextNarrowView(tester, textScaleFactor: 1);

      await pumpWrapper(tester, strategies: _sixStrategies);
      await tester.pumpAndSettle();

      final sizes = readBrandButtonLabelSizes(tester);
      expect(sizes, hasLength(6));
      expect(sizes, everyElement(16));
    });
  });
}
