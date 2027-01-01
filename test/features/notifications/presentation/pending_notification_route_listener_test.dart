// Phase 17 Plan 17-16 — 홈 리스너 · 탭 이동 관통 (T-17-PUSH-03).
//
// 로컬 알림 탭 응답 → 탭 핸들러 → pending(허용 목록) → 홈에 mount 된
// [PendingNotificationRouteListener] 가 소비 → `context.go(route)`.
// 이동은 홈이 그려진 뒤에만 일어난다 — 인증 redirect 를 통과해 홈에 도달한
// 뒤라는 뜻이다(D-04 · Phase 10.2 invariant).
//
// 리뷰 WR-04 회귀 잠금 (T-17-PUSH-08): 홈이 다른 화면 아래(offstage ·
// TickerMode 꺼짐)에 있어도 `ref.listen` 은 pause 되지 않아 탭 경로를 즉시
// 소비한다. flutter_riverpod 3.3.1 `consumer.dart` 의 TickerMode pause 는
// `watch` 의존성에만 걸린다(`_updateTickerMode` :394-414 · `watch` 의
// `_applyTickerMode` :479 — `listen` 의 `_listeners.add` :510-531 은 대상
// 밖). flutter_riverpod 을 올려 이 동작이 바뀌면 이 테스트가 먼저 깨진다.
//
// Phase 17.2 — 테스트 라우터를 production 과 같은 홈 하위 중첩으로 바꾸고 알림
// 이동 뒤 스택을 단언한다(이번 버그 — 알림으로 연 화면 스택 1장 — 가 여기 안 걸렸던 이유).

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/providers/locale_provider.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/features/notifications/application/notification_tap_handler.dart';
import 'package:flutter_starter_kit/features/notifications/application/pending_notification_route.dart';
import 'package:flutter_starter_kit/features/notifications/data/local_notifications_service.dart';
import 'package:flutter_starter_kit/features/notifications/data/messaging_service.dart';
import 'package:flutter_starter_kit/features/notifications/presentation/pending_notification_route_listener.dart';
import 'package:flutter_starter_kit/features/terms/presentation/app_terms_document_slot.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/keep_hangul_words_finder.dart';
import '../../../helpers/route_tree.dart' show readMatchedLocations;
import '../../../helpers/terms_document_fakes.dart';
import '../notification_test_fakes.dart';

/// 테스트 라우터 · 탭 핸들러를 띄운 앱 한 벌.
typedef _App = ({
  ProviderContainer container,
  GoRouter router,
  FakeLocalNotificationsService local,
});

/// 개인정보처리방침 화면 표지 문구 (약관 웹 문서 시험 라우터).
const String _kTestTermsPrivacyLabel = 'terms-privacy-screen';

/// 문서 자리에 적는 개인정보처리방침 웹 문서 주소.
final Uri _privacyUrl = Uri.parse('https://example.com/privacy');

/// 문서 자리에 적는 이용약관 웹 문서 주소.
final Uri _serviceUrl = Uri.parse('https://example.com/service');

/// 개인정보처리방침만 웹 문서인 문서 자리.
AppTermsDocuments _privacyOnly(AppTermsDocumentsInput input) =>
    AppTermsDocuments(privacy: _privacyUrl);

/// 이용약관만 웹 문서인 문서 자리.
AppTermsDocuments _serviceOnly(AppTermsDocumentsInput input) =>
    AppTermsDocuments(service: _serviceUrl);

/// 두 약관 모두 웹 문서인 문서 자리.
AppTermsDocuments _bothDocuments(AppTermsDocumentsInput input) =>
    AppTermsDocuments(service: _serviceUrl, privacy: _privacyUrl);

/// 약관 웹 문서 시험 라우터 — [buildNotificationTestRouter] 에 개인정보처리방침
/// 화면을 더한 모양이다.
///
/// 설정 · 두 약관은 홈의 하위 route 라 `go` 로 열어도 홈이 스택 아래에 남는다.
GoRouter _buildTermsDocumentTestRouter() => GoRouter(
  initialLocation: AppRoutes.home,
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const Scaffold(
        body: Column(
          children: [PendingNotificationRouteListener(), Text(kTestHomeLabel)],
        ),
      ),
      routes: [
        GoRoute(
          path: AppRoutes.settingsSegment,
          builder: (context, state) =>
              const Scaffold(body: Text(kTestSettingsLabel)),
        ),
        GoRoute(
          path: AppRoutes.termsServiceSegment,
          builder: (context, state) =>
              const Scaffold(body: Text(kTestTermsServiceLabel)),
        ),
        GoRoute(
          path: AppRoutes.termsPrivacySegment,
          builder: (context, state) =>
              const Scaffold(body: Text(_kTestTermsPrivacyLabel)),
        ),
      ],
    ),
  ],
);

/// fake 를 주입하고 탭 핸들러를 깨운 앱을 그린다.
///
/// 약관 문서 자리 · launcher override 는 [termsOverrides] 다 — 주지 않으면
/// 킷 판 기본값(두 약관 앱 안 화면 · 늘 `true` 인 가짜)이다. 그 밖의
/// override 는 [extraOverrides] 로 주고 늘 뒤에 붙는다. [router] 가 없으면
/// [buildNotificationTestRouter] 다.
Future<_App> _pumpApp(
  WidgetTester tester, {
  List<Override>? termsOverrides,
  List<Override> extraOverrides = const <Override>[],
  GoRouter? router,
}) async {
  final messaging = FakeMessagingService();
  final local = FakeLocalNotificationsService();
  final container = ProviderContainer(
    overrides: [
      isFirebaseInitializedProvider.overrideWithValue(true),
      messagingServiceProvider.overrideWithValue(messaging),
      localNotificationsServiceProvider.overrideWithValue(local),
      localeProvider.overrideWith(
        () => FixedLocaleNotifier(const Locale('ko')),
      ),
      ...(termsOverrides ?? kitTermsDocumentOverrides),
      ...extraOverrides,
    ],
  );
  addTearDown(container.dispose);
  addTearDown(messaging.close);
  final GoRouter appRouter = router ?? buildNotificationTestRouter();
  addTearDown(appRouter.dispose);
  container.listen(notificationTapHandlerProvider, (previous, next) {});

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: appRouter,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (container: container, router: appRouter, local: local);
}

void main() {
  test('T-172-FAKE-01: buildNotificationTestRouter 의 설정 · 약관은 홈 하위 '
      'route 다 (production 모양 · Pitfall 3)', () {
    final router = buildNotificationTestRouter();
    addTearDown(router.dispose);

    for (final String path in [AppRoutes.settings, AppRoutes.termsService]) {
      final RouteMatchList matchList = router.configuration.findMatch(
        Uri.parse(path),
      );
      expect(matchList.isError, isFalse, reason: '테스트 라우터에 $path 가 없다');
      expect(
        matchList.matches,
        hasLength(2),
        reason: '테스트 라우터의 $path 는 홈 위에 쌓인다 (홈 + 대상 2장)',
      );
      final RouteMatchBase first = matchList.matches.first;
      expect(first, isA<RouteMatch>());
      expect(
        (first as RouteMatch).route.path,
        AppRoutes.home,
        reason:
            '테스트 라우터의 $path 가 홈 하위 route 가 아니다 — production '
            '(lib/core/router/app_router.dart)과 같이 홈 GoRoute routes 안에 둔다',
      );
    }
  });

  group('Phase 17 알림 수신 · 탭 (T-17-PUSH)', () {
    testWidgets('T-17-PUSH-03: 관통 — 로컬 알림 탭(payload /settings) → pending → '
        '홈 리스너 consume → /settings 이동 · pending 비움', (tester) async {
      final app = await _pumpApp(tester);
      expect(find.text(kTestHomeLabel), findsOneWidget);

      app.local.onTap!('/settings');
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, '/settings');
      expect(
        readMatchedLocations(app.router.routerDelegate.currentConfiguration),
        <String>['/', AppRoutes.settings],
        reason: '알림으로 연 설정 아래에 홈이 남는다 (Phase 17.2 · ← 로 홈 복귀)',
      );
      expect(find.text(kTestSettingsLabel), findsOneWidget);
      expect(app.container.read(pendingNotificationRouteProvider), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-17-PUSH-03: 허용 밖 payload(/settings/withdraw) → 이동 0 · '
        '홈 유지 · pending 비움', (tester) async {
      final app = await _pumpApp(tester);

      app.local.onTap!('/settings/withdraw');
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, '/');
      expect(find.text(kTestHomeLabel), findsOneWidget);
      expect(app.container.read(pendingNotificationRouteProvider), isNull);
    });

    testWidgets('T-17-PUSH-08: 홈 위에 다른 화면이 push 된 상태(홈 TickerMode '
        '꺼짐)에서 탭 → 홈 복귀 없이 즉시 대상 경로로 이동 · pending 비움', (tester) async {
      final app = await _pumpApp(tester);
      unawaited(app.router.push(AppRoutes.settings));
      await tester.pumpAndSettle();
      expect(find.text(kTestSettingsLabel), findsOneWidget);

      // 전제 — 홈 리스너는 트리에 남아 있지만 TickerMode 가 꺼져 있다.
      final listener = find.byType(
        PendingNotificationRouteListener,
        skipOffstage: false,
      );
      expect(listener, findsOneWidget);
      expect(TickerMode.valuesOf(tester.element(listener)).enabled, isFalse);

      app.container
          .read(pendingNotificationRouteProvider.notifier)
          .set(AppRoutes.termsService);
      await tester.pump();
      await tester.pump();

      expect(app.router.state.uri.path, AppRoutes.termsService);
      expect(app.container.read(pendingNotificationRouteProvider), isNull);
      await tester.pumpAndSettle();
      expect(
        readMatchedLocations(app.router.routerDelegate.currentConfiguration),
        <String>['/', AppRoutes.termsService],
        reason: '홈 위 push 설정은 go 로 대체되고 홈은 스택 맨 아래에 남는다 (Phase 17.2)',
      );
      expect(find.text(kTestTermsServiceLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-17-PUSH-03: 홈 mount 전에 쌓인 pending → 홈 첫 프레임 뒤 '
        '소비해 이동한다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container
          .read(pendingNotificationRouteProvider.notifier)
          .set('/settings');
      final router = buildNotificationTestRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/settings');
      expect(
        readMatchedLocations(router.routerDelegate.currentConfiguration),
        <String>['/', '/settings'],
        reason: '홈 mount 전 pending 으로 연 설정 아래에도 홈이 남는다 (Phase 17.2)',
      );
      expect(container.read(pendingNotificationRouteProvider), isNull);
    });
  });

  group('약관 웹 문서 알림 (T-35-PUSH)', () {
    testWidgets('T-35-PUSH-01: 설정 화면 위에서 웹 문서를 정한 약관 알림 탭 → '
        '홈으로 간 뒤 그 주소를 연다 · 설정 화면 안 보임', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _privacyOnly,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );
      unawaited(app.router.push(AppRoutes.settings));
      await tester.pumpAndSettle();
      expect(find.text(kTestSettingsLabel), findsOneWidget);

      app.local.onTap!(AppRoutes.termsPrivacy);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.home);
      expect(
        readMatchedLocations(app.router.routerDelegate.currentConfiguration),
        <String>[AppRoutes.home],
        reason: '웹 문서를 닫으면 홈이다 — 설정 화면이 아래에 남지 않는다',
      );
      expect(find.text(kTestSettingsLabel, skipOffstage: false), findsNothing);
      expect(find.text(kTestHomeLabel), findsOneWidget);
      expect(launcher.calls, <Uri>[_privacyUrl]);
      expect(app.container.read(pendingNotificationRouteProvider), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-02: 웹 문서 주소가 없는 약관(킷 판) 알림 탭 → '
        '지금처럼 약관 화면으로 간다 · 홈이 아래에 남는다 · launcher 0', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(launcher: launcher),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.termsPrivacy);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.termsPrivacy);
      expect(
        readMatchedLocations(app.router.routerDelegate.currentConfiguration),
        <String>[AppRoutes.home, AppRoutes.termsPrivacy],
        reason: '주소가 없는 약관은 지금처럼 go — 홈이 스택 아래에 남는다',
      );
      expect(find.text(_kTestTermsPrivacyLabel), findsOneWidget);
      expect(launcher.calls, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-03: 홈(위 화면 없음)에서 웹 문서를 정한 약관 알림 탭 → '
        '홈 그대로 · 그 주소를 한 번 연다', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _privacyOnly,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.termsPrivacy);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.home);
      expect(find.text(kTestHomeLabel), findsOneWidget);
      expect(find.text(_kTestTermsPrivacyLabel), findsNothing);
      expect(launcher.calls, <Uri>[_privacyUrl]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-04: 웹 문서 열기가 PlatformException 으로 실패 → '
        '홈에 하단 알림 한 줄', (tester) async {
      final launcher = FakeTermsDocumentLauncher(
        result: () async => throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
      );
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _privacyOnly,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.termsPrivacy);
      await tester.pumpAndSettle();

      final AppLocalizations l10n = AppLocalizations.of(
        tester.element(find.text(kTestHomeLabel)),
      );
      expect(app.router.state.uri.path, AppRoutes.home);
      expect(launcher.calls, <Uri>[_privacyUrl]);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        findKeepHangulWordsText(l10n.termsDocumentOpenFailed),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-05: 허용 목록 밖 · 외부 주소 payload 는 두 약관이 '
        '웹 문서여도 홈 그대로 · launcher 0', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _bothDocuments,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      for (final payload in <String>[
        '/settings/withdraw',
        'https://example.com/x',
      ]) {
        app.local.onTap!(payload);
        await tester.pumpAndSettle();

        expect(app.router.state.uri.path, AppRoutes.home, reason: payload);
        expect(find.text(kTestHomeLabel), findsOneWidget, reason: payload);
        expect(
          app.container.read(pendingNotificationRouteProvider),
          isNull,
          reason: payload,
        );
      }
      expect(launcher.calls, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-06: 이용약관만 웹 문서인 자리에서 개인정보처리방침 '
        '알림 탭 → 약관 화면 · launcher 0 (두 약관 따로)', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _serviceOnly,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.termsPrivacy);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.termsPrivacy);
      expect(find.text(_kTestTermsPrivacyLabel), findsOneWidget);
      expect(launcher.calls, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-07: 이용약관만 웹 문서인 자리에서 이용약관 알림 탭 → '
        '홈 그대로 · 이용약관 주소를 연다', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _serviceOnly,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.termsService);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.home);
      expect(launcher.calls, <Uri>[_serviceUrl]);
      expect(app.container.read(pendingNotificationRouteProvider), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-08: 개인정보처리방침만 웹 문서인 자리에서 이용약관 '
        '알림 탭 → 약관 화면 · launcher 0', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _privacyOnly,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.termsService);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.termsService);
      expect(find.text(kTestTermsServiceLabel), findsOneWidget);
      expect(launcher.calls, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-09: 두 약관이 웹 문서여도 설정 알림 탭 → 설정 화면 · '
        'launcher 0', (tester) async {
      final launcher = FakeTermsDocumentLauncher();
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _bothDocuments,
          launcher: launcher,
        ),
        router: _buildTermsDocumentTestRouter(),
      );

      app.local.onTap!(AppRoutes.settings);
      await tester.pumpAndSettle();

      expect(app.router.state.uri.path, AppRoutes.settings);
      expect(find.text(kTestSettingsLabel), findsOneWidget);
      expect(launcher.calls, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('T-35-PUSH-10: 설정 화면 위에서 웹 문서 알림 탭 → 주소를 여는 '
        '순간 이미 홈이다', (tester) async {
      final router = _buildTermsDocumentTestRouter();
      List<String>? locationsAtLaunch;
      final launcher = FakeTermsDocumentLauncher(
        result: () async {
          locationsAtLaunch = readMatchedLocations(
            router.routerDelegate.currentConfiguration,
          );
          return true;
        },
      );
      final app = await _pumpApp(
        tester,
        termsOverrides: termsDocumentOverrides(
          build: _privacyOnly,
          launcher: launcher,
        ),
        router: router,
      );
      unawaited(app.router.push(AppRoutes.settings));
      await tester.pumpAndSettle();
      expect(find.text(kTestSettingsLabel), findsOneWidget);

      app.local.onTap!(AppRoutes.termsPrivacy);
      await tester.pumpAndSettle();

      expect(locationsAtLaunch, <String>[
        AppRoutes.home,
      ], reason: '여는 순간 스택은 홈 한 장이다 — 설정 화면이 아래에 남지 않는다');
      expect(launcher.calls, <Uri>[_privacyUrl]);
      expect(tester.takeException(), isNull);
    });
  });
}
