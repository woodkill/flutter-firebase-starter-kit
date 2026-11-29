// 약관 문서 자리의 값 · 입력 객체 · 함수 꼴 — 킷 파일이다
// (내 문서 주소는 app_terms_documents.dart 에 둔다).
import 'package:flutter/widgets.dart';

import 'terms_detail_screen.dart';

/// 두 약관의 웹 문서 주소를 정하는 함수 꼴이다.
typedef AppTermsDocumentsBuilder =
    AppTermsDocuments Function(AppTermsDocumentsInput input);

/// 약관 문서 주소를 정하는 함수가 받는 값이다.
///
/// 지금은 [context] 하나다. 킷이 나중에 더하는 값은 기본값이 있는 선택 인자로
/// 더한다 — 이 객체를 받는 내 함수는 그대로 컴파일된다. 언어는
/// `Localizations.localeOf(context)` 로, flavor 는 `AppConfig.flavor` 로 골라
/// 주소를 다르게 둘 수 있다.
@immutable
class AppTermsDocumentsInput {
  /// [AppTermsDocumentsInput] 을 생성한다.
  const AppTermsDocumentsInput({required this.context});

  /// 약관 문서를 여는 자리의 context — 언어를 읽는 데 쓴다.
  final BuildContext context;
}

/// 두 약관의 웹 문서 주소다.
///
/// - 주소가 null 인 약관은 앱 안 약관 화면이 열린다(킷 판은 둘 다 null).
/// - 두 약관은 따로 정한다 — 하나만 웹 문서로 열어도 된다.
/// - 킷이 나중에 필드를 더할 때는 기본값 있는 선택 인자로 더한다 — 이 값을
///   만드는 내 코드는 그대로 컴파일된다.
@immutable
class AppTermsDocuments {
  /// [AppTermsDocuments] 를 생성한다.
  const AppTermsDocuments({this.service, this.privacy});

  /// 이용약관 웹 문서 주소 — null 이면 앱 안 화면이다.
  final Uri? service;

  /// 개인정보처리방침 웹 문서 주소 — null 이면 앱 안 화면이다.
  final Uri? privacy;

  /// [type] 약관의 웹 문서 주소를 돌려준다 — null 이면 앱 안 화면이다.
  Uri? resolveUrl(TermsType type) => switch (type) {
    TermsType.service => service,
    TermsType.privacy => privacy,
  };
}
