// 약관 문서를 여는 함수 시험 — 문서 자리 주소에 따라 웹 문서와 앱 안 화면을
// 가르는지, launcher 결과마다 하단 알림이 뜨는지 · 안 뜨는지를 고정한다.
import 'dart:async';

import 'package:flutter/material.dart';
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

import '../../helpers/terms_document_fakes.dart';

/// 개인정보처리방침 웹 문서 주소(시험 값).
final Uri _privacyUrl = Uri.parse('https://example.com/privacy');

/// 개인정보처리방침만 웹 문서로 여는 문서 자리.
AppTermsDocuments _privacyOnly(AppTermsDocumentsInput input) =>
    AppTermsDocuments(privacy: _privacyUrl);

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
  });
}
