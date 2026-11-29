// 약관 동의 묶음 필수 확인 행 자리의 행 타입 · 입력 객체 · builder 꼴 — 킷 파일이다
// (내 행은 app_terms_confirmations.dart 에 둔다).
import 'package:flutter/widgets.dart';

/// 약관 동의 묶음에 더할 필수 확인 행 목록을 만드는 함수 꼴이다.
///
/// 행 문구는 [AppTermsConfirmationsInput.context] 로 내 ARB 문구
/// (`input.context.l10n`)를 읽어 만든다.
typedef AppTermsConfirmationsBuilder =
    List<AppTermsConfirmation> Function(AppTermsConfirmationsInput input);

/// 필수 확인 행 목록을 만드는 함수가 받는 값이다.
///
/// 지금은 [context] 하나다. 킷이 나중에 더하는 값은 기본값이 있는 선택 인자로
/// 더한다 — 이 객체를 받는 내 함수는 그대로 컴파일된다.
@immutable
class AppTermsConfirmationsInput {
  /// [AppTermsConfirmationsInput] 을 생성한다.
  const AppTermsConfirmationsInput({required this.context});

  /// 약관 슬라이드를 그리는 자리의 context — 내 ARB 문구를 읽는 데 쓴다.
  final BuildContext context;
}

/// 약관 동의 묶음의 필수 확인 행 하나 — 행 문구와 체크하지 않았을 때의 안내다.
///
/// - 행은 개인정보처리방침 아래 · 마케팅 위에 [필수] 배지와 함께 그려진다.
///   [detailUrl] 을 준 행은 제목이 링크다(킷 두 약관 행과 같은 모양) — 주지
///   않으면 제목은 링크가 아니다. 행이 여럿이면 목록 순서대로 그린다.
/// - 이 행을 모두 체크해야 「시작하기」 로 진행한다. 「전체 동의」 가 이 행도
///   함께 켜고 끈다.
/// - 킷이 나중에 필드를 더할 때는 기본값 있는 선택 인자로 더한다 — 이 행을
///   만드는 내 코드는 그대로 컴파일된다.
@immutable
class AppTermsConfirmation {
  /// [AppTermsConfirmation] 을 생성한다.
  const AppTermsConfirmation({
    required this.label,
    this.missingHint,
    this.detailUrl,
  });

  /// 행 문구 — 내 ARB 키로 만든 문구다.
  final String label;

  /// 이 행을 체크하지 않고 「시작하기」 를 눌렀을 때 행 아래에 오류 색으로 보일
  /// 안내다.
  ///
  /// null 이면 행 안내 없이 묶음 아래 공통 문구만 보인다.
  final String? missingHint;

  /// 제목 링크가 열 웹 문서 주소 — null 이면 링크 없는 행이다(지금 행 그대로).
  ///
  /// 주면 제목이 킷 두 약관 행과 같은 밑줄 링크가 되고, 누르면 인앱 브라우저로
  /// 열린다 — 체크는 바뀌지 않는다.
  ///
  /// 주소는 `http:` · `https:` 만 쓴다 — 어길 때 동작은 `docs/guide.md`
  /// 「약관 문서를 웹 주소로 열기」 의 「알아 둘 동작」 끝 줄에 있다.
  final Uri? detailUrl;
}
