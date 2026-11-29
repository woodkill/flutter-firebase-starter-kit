// 약관 문서를 여는 함수 시험 — 문서 자리 주소에 따라 웹 문서와 앱 안 화면을
// 가르는지, launcher 결과마다 하단 알림이 뜨는지 · 안 뜨는지를 고정한다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/router/app_routes.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/features/terms/presentation/app_terms_document_slot.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_detail_screen.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_document_opener.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/keep_hangul_words_finder.dart';
import '../../helpers/terms_document_fakes.dart';

/// 개인정보처리방침 웹 문서 주소(시험 값).
final Uri _privacyUrl = Uri.parse('https://example.com/privacy');

/// 이용약관 웹 문서 주소(시험 값).
final Uri _serviceUrl = Uri.parse('https://example.com/service');

/// 개인정보처리방침만 웹 문서로 여는 문서 자리.
AppTermsDocuments _privacyOnly(AppTermsDocumentsInput input) =>
    AppTermsDocuments(privacy: _privacyUrl);

/// 두 약관 모두 웹 문서로 여는 문서 자리 — 두 주소가 다르다.
AppTermsDocuments _both(AppTermsDocumentsInput input) =>
    AppTermsDocuments(service: _serviceUrl, privacy: _privacyUrl);

/// 앱 안 화면 stub 문구.
const String _serviceStub = 'SERVICE_DETAIL';
const String _privacyStub = 'PRIVACY_DETAIL';

/// `openTermsDocumentUrl` 단추가 받은 결과 — 끝나지 않았으면 [done] 이 false 다.
class _UrlOutcome {
  bool done = false;
  Object? error;
}

/// 여는 함수를 부르는 단추 셋을 `/` 에 둔 앱을 그리고 라우터를 돌려준다.
///
/// - 「이용약관」 · 「개인정보」 단추는 `openTermsDocument` 를 부른다.
/// - 「주소」 단추는 [directUrl] 로 `openTermsDocumentUrl` 을 부르고 결과를
///   [outcome] 에 적는다.
/// - `/terms/service` · `/terms/privacy` 는 문구 stub 이다.
Future<GoRouter> _pumpOpenerApp(
  WidgetTester tester, {
  AppTermsDocumentsBuilder build = buildKitTermsDocuments,
  FakeTermsDocumentLauncher? launcher,
  Uri? directUrl,
  _UrlOutcome? outcome,
  Locale locale = const Locale('ko'),
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () =>
                      openTermsDocument(context, TermsType.service),
                  child: const Text('open-service'),
                ),
                TextButton(
                  onPressed: () =>
                      openTermsDocument(context, TermsType.privacy),
                  child: const Text('open-privacy'),
                ),
                TextButton(
                  onPressed: () {
                    final url = directUrl;
                    if (url == null) return;
                    unawaited(
                      openTermsDocumentUrl(context, url).then(
                        (_) => outcome?.done = true,
                        onError: (Object error) {
                          outcome
                            ?..done = true
                            ..error = error;
                        },
                      ),
                    );
                  },
                  child: const Text('open-url'),
                ),
              ],
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: AppRoutes.termsServiceSegment,
            builder: (_, _) => const Scaffold(body: Text(_serviceStub)),
          ),
          GoRoute(
            path: AppRoutes.termsPrivacySegment,
            builder: (_, _) => const Scaffold(body: Text(_privacyStub)),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: termsDocumentOverrides(build: build, launcher: launcher),
      child: MaterialApp.router(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  group('약관 문서 여는 함수', () {
    testWidgets(
      'T-35-OPEN-01: 개인정보처리방침만 주소면 개인정보는 launcher 로 열고 이용약관은 앱 안 화면을 push 한다',
      (tester) async {
        final launcher = FakeTermsDocumentLauncher();
        final GoRouter router = await _pumpOpenerApp(
          tester,
          build: _privacyOnly,
          launcher: launcher,
        );

        await tester.tap(find.text('open-privacy'));
        await tester.pumpAndSettle();

        expect(launcher.calls, <Uri>[_privacyUrl]);
        expect(router.state.uri.path, '/');
        expect(find.text(_privacyStub), findsNothing);

        await tester.tap(find.text('open-service'));
        await tester.pumpAndSettle();

        expect(router.state.uri.path, AppRoutes.termsService);
        expect(find.text(_serviceStub), findsOneWidget);
        expect(launcher.calls, <Uri>[_privacyUrl]);
      },
    );

    for (final (name, Future<bool> Function() result) in [
      ('T-35-OPEN-02: launcher 가 true 를 돌려주면 하단 알림이 없다', () async => true),
      (
        'T-35-OPEN-03: launcher 가 false(iOS 첫 로드 전 닫기)를 돌려주면 하단 알림이 없다',
        () async => false,
      ),
    ]) {
      testWidgets(name, (tester) async {
        final launcher = FakeTermsDocumentLauncher(result: result);
        final outcome = _UrlOutcome();
        await _pumpOpenerApp(
          tester,
          launcher: launcher,
          directUrl: _privacyUrl,
          outcome: outcome,
        );

        await tester.tap(find.text('open-url'));
        await tester.pumpAndSettle();

        expect(launcher.calls, <Uri>[_privacyUrl], reason: name);
        expect(outcome.done, isTrue, reason: name);
        expect(outcome.error, isNull, reason: name);
        expect(find.byType(SnackBar), findsNothing, reason: name);
      });
    }

    for (final locale in const [Locale('ko'), Locale('en'), Locale('ja')]) {
      testWidgets(
        'T-35-OPEN-04: PlatformException(ACTIVITY_NOT_FOUND) 이면 그 언어 문구로 '
        '하단 알림 한 줄이 뜨고 단추가 없다 — ${locale.languageCode}',
        (tester) async {
          final launcher = FakeTermsDocumentLauncher(
            result: () async =>
                throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
          );
          final outcome = _UrlOutcome();
          await _pumpOpenerApp(
            tester,
            launcher: launcher,
            directUrl: _privacyUrl,
            outcome: outcome,
            locale: locale,
          );

          await tester.tap(find.text('open-url'));
          await tester.pumpAndSettle();

          final l10n = lookupAppLocalizations(locale);
          expect(find.byType(SnackBar), findsOneWidget);
          expect(
            findKeepHangulWordsText(l10n.termsDocumentOpenFailed),
            findsOneWidget,
          );
          expect(tester.widget<SnackBar>(find.byType(SnackBar)).action, isNull);
          expect(outcome.done, isTrue);
          expect(outcome.error, isNull);
        },
      );
    }

    testWidgets(
      'T-35-OPEN-05: PlatformException(Error) 로 두 번 실패하면 하단 알림은 한 줄만 남는다',
      (tester) async {
        final launcher = FakeTermsDocumentLauncher(
          result: () async => throw PlatformException(code: 'Error'),
        );
        await _pumpOpenerApp(
          tester,
          launcher: launcher,
          directUrl: _privacyUrl,
          outcome: _UrlOutcome(),
        );

        await tester.tap(find.text('open-url'));
        await tester.pump();
        await tester.tap(find.text('open-url'));
        await tester.pumpAndSettle();

        expect(launcher.calls, <Uri>[_privacyUrl, _privacyUrl]);
        expect(find.byType(SnackBar), findsOneWidget);

        // 표시 시간(기본 4초)이 지나면 남은 알림이 없어야 한다 — 직전 알림을
        // 닫지 않으면 큐에 쌓인 둘째 알림이 이어서 뜬다.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'T-35-OPEN-06: ArgumentError 는 openTermsDocumentUrl 의 Future 로 그대로 나오고 하단 알림이 없다',
      (tester) async {
        final launcher = FakeTermsDocumentLauncher(
          result: () async => throw ArgumentError.value('x', 'url'),
        );
        final outcome = _UrlOutcome();
        await _pumpOpenerApp(
          tester,
          launcher: launcher,
          directUrl: _privacyUrl,
          outcome: outcome,
        );

        await tester.tap(find.text('open-url'));
        await tester.pumpAndSettle();

        expect(outcome.done, isTrue);
        expect(outcome.error, isA<ArgumentError>());
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'T-35-OPEN-07: resolveTermsDocumentUrl 은 약관마다 문서 자리의 자기 값을 돌려준다',
      (tester) async {
        for (final (name, build, service, privacy)
            in <(String, AppTermsDocumentsBuilder, Uri?, Uri?)>[
              ('두 주소 다름', _both, _serviceUrl, _privacyUrl),
              ('개인정보만', _privacyOnly, null, _privacyUrl),
              ('둘 다 없음', buildKitTermsDocuments, null, null),
            ]) {
          late BuildContext captured;
          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey<String>(name),
              overrides: termsDocumentOverrides(build: build),
              child: Builder(
                builder: (context) {
                  captured = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          );

          expect(
            resolveTermsDocumentUrl(captured, TermsType.service),
            service,
            reason: name,
          );
          expect(
            resolveTermsDocumentUrl(captured, TermsType.privacy),
            privacy,
            reason: name,
          );
        }
      },
    );
  });

  group('실제 launcher — 플러그인 채널 (T-35-OPEN)', () {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');

    /// 채널 호출을 기록하는 가짜 처리기를 걸고 실제 launcher 함수를 읽는다.
    (TermsDocumentLauncher, List<MethodCall>) readRealLauncher() {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return true;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);
      return (container.read(termsDocumentLauncherProvider), calls);
    }

    // 채널 인자는 `inAppWebView` · `platformDefault`(https)와 같다 — 모드
    // 자체는 T-35-SLOT-04 가 고정한다.
    testWidgets('T-35-OPEN-08: https 주소는 인앱 브라우저 모드로 채널에 한 번 '
        '보내고 true 를 돌려준다', (tester) async {
      final (launcher, calls) = readRealLauncher();

      final bool result = await launcher(_privacyUrl);

      expect(result, isTrue);
      expect(calls, hasLength(1));
      expect(calls.single.method, 'launch');
      final args = calls.single.arguments as Map<Object?, Object?>;
      expect(args['url'], _privacyUrl.toString());
      expect(args['useSafariVC'], isTrue);
      expect(args['useWebView'], isTrue);
    });

    testWidgets('T-35-OPEN-09: http(s) 아닌 주소는 ArgumentError 로 끝나고 '
        '채널 호출은 0 이다', (tester) async {
      final (launcher, calls) = readRealLauncher();

      await expectLater(
        () => launcher(Uri.parse('mailto:a@example.com')),
        throwsA(isA<ArgumentError>()),
      );

      expect(calls, isEmpty);
    });
  });
}
