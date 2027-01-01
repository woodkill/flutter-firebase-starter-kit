// 약관 「상세 보기」 가 웹 문서를 여는 함수 — 킷 파일이다(내 앱의 약관 진입점도 이 함수를 부른다).
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n_extensions.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/keep_hangul_words_text.dart';
import 'app_terms_document_slot.dart';
import 'app_terms_documents.dart';
import 'terms_detail_screen.dart';

part 'terms_document_opener.g.dart';

/// 웹 문서 [url] 을 여는 함수 꼴이다.
///
/// `true` · `false` 는 launcher 결과다 — iOS 는 첫 로드 전에 닫으면 `false` 를
/// 돌려준다. 열기 실패는 `PlatformException` 으로 끝난다.
typedef TermsDocumentLauncher = Future<bool> Function(Uri url);

/// 약관 문서 주소를 정하는 함수 — 사용자 파일의 [buildAppTermsDocuments] 다.
///
/// 반환형을 적어 사용자 함수를 묶는다 — 사용자 함수의 꼴이
/// [AppTermsDocumentsBuilder] 와 어긋나면 이 줄에서 컴파일 오류가 난다. 킷
/// 시험은 `overrideWithValue` 로 킷 판 함수를 넣는다.
@Riverpod(keepAlive: true)
AppTermsDocumentsBuilder appTermsDocumentsBuilder(Ref ref) =>
    buildAppTermsDocuments;

/// 웹 문서를 인앱 브라우저(iOS Safari 보기 · Android Custom Tabs)로 여는 함수.
///
/// Android 는 https 주소를 열 앱이 없으면 앱 안 WebView 화면으로 연다
/// (`url_launcher_android` 6.3.33). http(s) 아닌 주소는 `ArgumentError` 로
/// 끝나 외부 앱으로 넘어가지 않는다. 시험은 가짜 함수로 바꾼다.
@Riverpod(keepAlive: true)
TermsDocumentLauncher termsDocumentLauncher(Ref ref) =>
    (url) => launchUrl(url, mode: LaunchMode.inAppBrowserView);

/// 문서 자리에서 [type] 약관의 웹 문서 주소를 읽는다 — null 이면 앱 안 화면이다.
Uri? resolveTermsDocumentUrl(BuildContext context, TermsType type) {
  final AppTermsDocumentsBuilder buildDocuments = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(appTermsDocumentsBuilderProvider);
  return buildDocuments(
    AppTermsDocumentsInput(context: context),
  ).resolveUrl(type);
}

/// [type] 약관을 연다 — 킷 온보딩과 내 앱의 약관 진입점이 함께 부르는 함수다.
///
/// 문서 자리에 주소가 있으면 [openTermsDocumentUrl] 로 웹 문서를 열고, 없으면
/// 그 약관의 앱 안 화면을 push 한다. 예: 설정 화면의 「개인정보처리방침」 탭은
/// `onTap: () => openTermsDocument(context, TermsType.privacy)` 다.
Future<void> openTermsDocument(BuildContext context, TermsType type) async {
  final Uri? url = resolveTermsDocumentUrl(context, type);
  if (url == null) {
    unawaited(context.push(_inAppRouteOf(type)));
    return;
  }
  await openTermsDocumentUrl(context, url);
}

/// 웹 문서 [url] 을 인앱 브라우저로 연다.
///
/// - 열기가 실패했다고 알 때(`PlatformException`)만 직전 하단 알림을 닫고
///   하단 알림 한 줄을 띄운다. `true` · `false` 는 안내가 없다. 오프라인은
///   브라우저 화면이 알린다. 체크 · 진행은 그대로다.
/// - 플랫폼 분기 없이 한 규칙이다. `url_launcher_android` 6.3.33 은 열 화면이
///   없을 때 `false` 대신 `PlatformException` 을 던지고, `url_launcher_ios`
///   6.4.2 는 첫 로드 실패를 예외로 · 첫 로드 전 닫기를 `false` 로 돌려준다 —
///   판을 올릴 때 이 판정을 다시 본다.
Future<void> openTermsDocumentUrl(BuildContext context, Uri url) async {
  final TermsDocumentLauncher launch = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(termsDocumentLauncherProvider);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final String message = context.l10n.termsDocumentOpenFailed;
  try {
    await launch(url);
  } on PlatformException {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: KeepHangulWordsText(message)));
  }
}

/// [type] 약관의 앱 안 화면 경로.
String _inAppRouteOf(TermsType type) => switch (type) {
  TermsType.service => AppRoutes.termsService,
  TermsType.privacy => AppRoutes.termsPrivacy,
};
