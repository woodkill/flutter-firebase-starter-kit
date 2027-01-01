// LoginPromptSheet 레이아웃 회귀 가드 (Phase 16.1 SC 4).
//
// 이 파일이 지키는 계약은 둘이다.
//
// ① **sheet 본문이 스크롤 가능하다.** 스크롤 뷰 1겹을 되돌리면 default
// 800x600 viewport 에서 7 provider 는
// `A RenderFlex overflowed by 218 pixels on the bottom.`, 8 provider 는
// `282 pixels` 로 재현된다 (RED 실측 2026-09-10 — 당시 7/8 provider 실측).
// 같은 시점 실측에서 CTA
// 중심 좌표는 `Offset(400.0, 778.0)` 로 viewport 밖 178px 였다.
//
// ② **CTA 가 스크롤 없이 첫 화면에 있다** (quick 260911-0t3). CTA 는 스크롤
// 영역 밖 고정 footer 이고 provider 목록만 스크롤된다. CTA 를 스크롤 영역
// 안으로 되돌리면 7 provider 는 `bottom 814.0`, 8 provider 는 `878.0` 으로
// fold(600) 아래로 밀린다 (RED 실측 2026-09-11 — 당시 7/8 provider 실측,
// 구현 전 사전 캡처).
//
// 회귀 조건 자체가 좁은 viewport 이므로 테스트에서 화면 크기를 인위적으로
// 넓히지 않는다 — 넓히면 코드를 되돌려도 통과하는 위조 가드가 된다.
// 같은 이유로 기존 `login_prompt_sheet_test.dart` 의 3 provider harness 를
// 재사용하지 않고 6/7 provider 를 명시 override 하는 별도 harness 를 둔다.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategies_registry.dart';
import 'package:flutter_starter_kit/core/auth/auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/apple_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/facebook_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/google_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/kakao_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/line_auth_strategy.dart';
import 'package:flutter_starter_kit/core/auth/strategies/naver_auth_strategy.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/auth/data/auth_repository.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/branded_social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/email_auth_cta.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/login_prompt_sheet.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_button.dart';
import 'package:flutter_starter_kit/features/auth/presentation/_widgets/social_sign_in_section.dart';
import 'package:flutter_starter_kit/features/auth/presentation/app_login_event_slot.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/brand_button_text_scale.dart';
import '../../../helpers/keep_hangul_words_finder.dart';

/// [AuthRepository] 를 mocktail 로 대체하기 위한 Mock.
class _MockAuthRepository extends Mock implements AuthRepository {}

/// 마지막으로 push 된 URL 을 기록하기 위한 단순 recorder.
class LastLocationRecorder {
  /// 마지막으로 GoRouter 가 진입한 location (query 포함 URL) .
  String? lastPushedLocation;
}

/// 현행 활성 provider 6종 — `_allStrategies` 선언 순서 verbatim.
const List<AuthStrategy> _sixStrategies = <AuthStrategy>[
  GoogleAuthStrategy(),
  AppleAuthStrategy(),
  FacebookAuthStrategy(),
  KakaoAuthStrategy(),
  NaverAuthStrategy(),
  LineAuthStrategy(),
];

/// 미래 provider 추가 시뮬 7종.
///
/// 새 `providerId` 를 가진 대체 구현을 만들지 않고 기존 const 를 1개
/// 중복시킨다 — 미지 provider 는 버튼 렌더 시점에 `UnsupportedError` 를
/// throw 해서 `takeException()` 이 overflow 가 아닌 이유로 non-null 이 된다.
const List<AuthStrategy> _sevenStrategies = <AuthStrategy>[
  ..._sixStrategies,
  GoogleAuthStrategy(),
];

/// [showLoginPromptSheet] 을 [strategies] 개수로 pump 하는 harness.
///
/// WR-09 (Phase 7 review) 이후 `activeStrategiesProvider` 는 family 가
/// 아니므로 locale 일치 제약이 없다 — override 는 provider 자체에 건다.
///
/// [locale] 기본값은 en 이다 (quick 261003-0fp 가로 점검이 ko · ja 로 바꾼다).
Future<LastLocationRecorder> pumpOverflowHarness(
  WidgetTester tester,
  List<AuthStrategy> strategies, {
  Locale locale = const Locale('en'),
}) async {
  final recorder = LastLocationRecorder();
  final mockRepo = _MockAuthRepository();

  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showLoginPromptSheet(
                  context,
                  onLoginEvent: _ignoreLoginEvent,
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.emailLogin,
        builder: (_, state) {
          recorder.lastPushedLocation = state.uri.toString();
          return const Scaffold(body: Center(child: Text('EmailLoginStub')));
        },
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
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
  await tester.pumpAndSettle();
  await tester.tap(find.text('Trigger'));
  await tester.pumpAndSettle();
  return recorder;
}

/// 킷 하네스의 로그인 이벤트 함수 — 아무것도 하지 않는다(사용자 파일의 함수가
/// 킷 시험에 섞이지 않게 한다).
void _ignoreLoginEvent(AppLoginEventInput input) {}

void main() {
  group('LoginPromptSheet overflow 회귀 가드 (Phase 16.1 SC 4)', () {
    testWidgets('6 provider — default viewport 에서 overflow 예외가 없다', (
      tester,
    ) async {
      await pumpOverflowHarness(tester, _sixStrategies);

      // settle 이 끝난 뒤에 확인한다 — entrance 애니메이션 중에는 레이아웃이
      // 확정되지 않아 위음성이 난다.
      expect(
        tester.takeException(),
        isNull,
        reason:
            '스크롤 wrap 이 없으면 218px RenderFlex overflow 가 재현된다 '
            '(당시 7 provider 실측)',
      );
      expect(find.byType(SocialButton), findsNWidgets(6));
    });

    testWidgets('6 provider — CTA 가 스크롤로 도달 가능하고 /login/email 로 push 된다', (
      tester,
    ) async {
      final recorder = await pumpOverflowHarness(tester, _sixStrategies);

      final ctaFinder = find.byType(EmailAuthCta);
      expect(ctaFinder, findsOneWidget);
      // viewport 밖 좌표에서는 tap 이 조용히 실패하므로 명시 스크롤이 필수다.
      await tester.ensureVisible(ctaFinder);
      await tester.tap(ctaFinder);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.lastPushedLocation, isNotNull);
      expect(recorder.lastPushedLocation, contains(AppRoutes.emailLogin));
      expect(
        recorder.lastPushedLocation,
        isNot(contains('?')),
        reason: '전용 route 로 직행하므로 쿼리 문자열이 없어야 함',
      );
    });

    testWidgets('7 provider — default viewport 에서 overflow 예외가 없다', (
      tester,
    ) async {
      await pumpOverflowHarness(tester, _sevenStrategies);

      expect(
        tester.takeException(),
        isNull,
        reason:
            '스크롤 wrap 이 없으면 282px RenderFlex overflow 가 재현된다 '
            '(당시 8 provider 실측)',
      );
      expect(find.byType(SocialButton), findsNWidgets(7));
    });

    testWidgets('7 provider — CTA 가 스크롤로 도달 가능하고 tap 이 성공한다', (tester) async {
      final recorder = await pumpOverflowHarness(tester, _sevenStrategies);

      final ctaFinder = find.byType(EmailAuthCta);
      expect(ctaFinder, findsOneWidget);
      await tester.ensureVisible(ctaFinder);
      await tester.tap(ctaFinder);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.lastPushedLocation, contains(AppRoutes.emailLogin));
    });
  });

  group('LoginPromptSheet CTA 첫 화면 노출 가드 (quick 260911-0t3)', () {
    /// [strategies] 개수와 무관하게 성립해야 하는 4종 단언.
    ///
    /// (a) CTA 하단이 fold 안 · (b) provider 섹션은 스크롤 영역 안 ·
    /// (c) CTA 는 스크롤 영역 밖 · (d) `ensureVisible` 없이 바로 tap 해도
    /// sheet 가 닫히고 `/login/email` 로 push 된다.
    Future<void> expectCtaAboveFold(
      WidgetTester tester,
      List<AuthStrategy> strategies,
    ) async {
      final recorder = await pumpOverflowHarness(tester, strategies);

      final ctaFinder = find.byType(EmailAuthCta);
      expect(ctaFinder, findsOneWidget);
      expect(
        tester.getRect(ctaFinder).bottom,
        lessThanOrEqualTo(600.0),
        reason:
            'default 800x600 viewport 에서 CTA 하단이 fold 안에 있어야 한다 — '
            'CTA 를 스크롤 영역 안으로 되돌리면 fold 아래로 밀린다',
      );
      expect(
        find.ancestor(
          of: find.byType(SocialSignInSection),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
        reason: 'provider 섹션만 스크롤 영역 안에 있다',
      );
      expect(
        find.ancestor(
          of: ctaFinder,
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
        reason: 'CTA 는 스크롤 영역 밖 고정 footer 다',
      );

      // ensureVisible 없이 바로 tap — "첫 화면에 있다" 계약의 실사용 증명.
      await tester.tap(ctaFinder);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPromptSheet), findsNothing);
      expect(recorder.lastPushedLocation, isNotNull);
      expect(recorder.lastPushedLocation, contains(AppRoutes.emailLogin));
    }

    testWidgets('6 provider — CTA 가 스크롤 없이 첫 화면에 있고 바로 tap 된다', (tester) async {
      await expectCtaAboveFold(tester, _sixStrategies);
    });

    testWidgets('7 provider — provider 가 늘어도 CTA 첫 화면 노출이 유지된다', (
      tester,
    ) async {
      await expectCtaAboveFold(tester, _sevenStrategies);
    });
  });

  group('LoginPromptSheet 가로 모드 (Phase 3 D-09 · quick 261003-0fp)', () {
    for (final size in _landscapeSizes) {
      for (final locale in _sweepLocales) {
        final label =
            '${_formatSize(size)} · ${locale.languageCode} · 6 provider';
        // 사용자 sign-off 선택지 1 (2026-10-03): 고정 헤더 · footer 사이 목록
        // 창이 버튼 1개보다 낮을 때만 전체 스크롤. 560x280 은 창 4~24px →
        // 전체 스크롤, 780x360 은 창 96px → 지금처럼 고정.
        final expectAllScroll = size == _allScrollSize;

        testWidgets('LP ($label): 시트 넘침 0 · CTA · 마지막 버튼 도달 · '
            '${expectAllScroll ? '전체 스크롤' : '고정 헤더 · footer'} · '
            '261003-0fp', (tester) async {
          _setLogicalViewport(tester, size);
          await pumpOverflowHarness(tester, _sixStrategies, locale: locale);
          final sheet = find.byType(LoginPromptSheet);
          expect(sheet, findsOneWidget);
          expect(tester.takeException(), isNull, reason: '$label 시트');

          final l10n = lookupAppLocalizations(locale);
          final title = findKeepHangulWordsText(l10n.authPromptSheetTitle);
          final cta = find.byType(EmailAuthCta);
          final scrollView = find.descendant(
            of: sheet,
            matching: find.byType(SingleChildScrollView),
          );
          Finder inScroll(Finder target) =>
              find.descendant(of: scrollView, matching: target);

          // 스크롤 맨 위에서 제목이 보인다 (두 모드 공통).
          expect(
            title.hitTestable(),
            findsOneWidget,
            reason: '$label 제목이 첫 화면에 보임',
          );
          if (expectAllScroll) {
            expect(
              inScroll(title),
              findsOneWidget,
              reason: '$label 제목이 스크롤 안 (전체 스크롤)',
            );
            expect(
              inScroll(cta),
              findsOneWidget,
              reason: '$label CTA 가 스크롤 안 (전체 스크롤)',
            );
          } else {
            expect(
              inScroll(title),
              findsNothing,
              reason: '$label 제목은 고정 헤더 (스크롤 밖)',
            );
            expect(
              inScroll(cta),
              findsNothing,
              reason: '$label CTA 는 고정 footer (스크롤 밖)',
            );
            expect(
              cta.hitTestable(),
              findsOneWidget,
              reason: '$label 고정 footer CTA 가 스크롤 없이 도달',
            );
          }

          final lastButton = find.byType(BrandedSocialButton).last;
          await tester.ensureVisible(lastButton);
          await tester.pumpAndSettle();
          expect(
            lastButton.hitTestable(),
            findsOneWidget,
            reason: '$label 마지막 provider 버튼 도달',
          );
          await tester.ensureVisible(cta);
          await tester.pumpAndSettle();
          expect(cta.hitTestable(), findsOneWidget, reason: '$label CTA 도달');
          expect(tester.takeException(), isNull, reason: '$label 마지막');
        });
      }
    }
  });

  group('큰 글자 · 좁은 화면의 소셜 버튼 라벨', () {
    for (final locale in kBrandScaleLocales) {
      testWidgets('T-177-SCALE-03 (${locale.languageCode}): 글자 배율 2.0 · 폭 280 '
          '에서 로그인 유도 시트의 버튼 라벨만 상한에서 멈춘다', (tester) async {
        applyLargeTextNarrowView(tester);

        final errors = await collectBrandScaleErrors(() async {
          await pumpOverflowHarness(tester, _sixStrategies, locale: locale);
          // 목록이 스크롤 영역이다 — 마지막 버튼까지 스크롤해 그려진 뒤에
          // 잰다.
          await tester.ensureVisible(find.byType(BrandedSocialButton).last);
          await tester.pumpAndSettle();
        });

        expect(find.byType(LoginPromptSheet), findsOneWidget);
        expect(
          find.byType(BrandedSocialButton).last.hitTestable(),
          findsOneWidget,
        );
        expectBrandButtonLabelsCapped(
          tester,
          errors,
          surface: 'prompt_sheet',
          locale: locale,
          minButtons: 6,
        );
      });
    }
  });
}

/// 가로 모드 점검 크기 (logical px).
///
/// - 780x360: SM-S942N 가로 실측 w780dp h360dp.
/// - 560x280: 지원 최소 폭 280dp 의 가로 — 최악.
const _landscapeSizes = <Size>[Size(780, 360), Size(560, 280)];

/// 점검 언어 — ko 먼저(R2), en, ja.
const _sweepLocales = <Locale>[Locale('ko'), Locale('en'), Locale('ja')];

/// 테스트 view 를 logical [size] 로 맞춘다 (DPR 1.0 · pump 전에 호출).
///
/// `setSurfaceSize` 는 MediaQuery 를 갱신하지 않으므로 쓰지 않는다
/// (quick 260929-pze 선례).
void _setLogicalViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// [size] 를 테스트 이름용 `WxH` 문자열로 만든다.
String _formatSize(Size size) => '${size.width.toInt()}x${size.height.toInt()}';

/// 전체 스크롤로 바뀌어야 하는 크기 — 560x280 은 고정 헤더 · footer 사이
/// 목록 창이 버튼 1개보다 낮다 (quick 261003-0fp 실측 · 사용자 sign-off
/// 선택지 1).
const _allScrollSize = Size(560, 280);
