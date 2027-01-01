/// `flutter/material.dart` 를 쓰는 외부 패키지가 앱의 테마를 받게 하는 호환 장치.
///
/// **왜** — 이 앱의 화면은 `package:material_ui` 로 그린다. 아직
/// `package:flutter/material.dart` 를 쓰는 패키지의 위젯은 다른 `Theme` 를 읽어,
/// 그대로 두면 앱의 색 · 글꼴 대신 기본 밝은 테마로 그려지고 다이얼로그 · 시트를 여는
/// 순간 오류가 난다. 앱 맨 바깥에 한 번 두면 어느 화면에서든 앱의 값이 그 패키지까지
/// 간다.
///
/// **자리** — `lib/app.dart` 의 `builder` 가장 바깥이다. 막는 화면과 로그아웃 · 회원탈퇴
/// 진행 오버레이까지 장치 안에 들어, 그 화면이 쓰는 패키지도 앱의 값을 받는다.
///
/// **주지 않는 것** — 컴포넌트 테마(`cardTheme` 등) · 킷의 토큰
/// (`context.appColors` 등) · 조상 `Material` · `Scaffold` · `ScaffoldMessenger`.
/// 푸는 법은 `docs/guide.md` 「디자인 토큰 바꾸기」 8 에 있다.
///
/// **언제 빼나** — 앱이 쓰는 패키지가 모두 `material_ui` 로 옮긴 뒤다. 빼는 차례도
/// 같은 절에 있다.
library;

import 'package:material_ui/material_ui.dart';

/// 앱 맨 바깥에서 `flutter/material.dart` 쪽 위젯에 앱의 테마 · 기본 문구를 넘긴다.
///
/// [child] 가 `material_ui` 쪽에서 받는 값은 그대로다 — 장치가 아이콘 테마를
/// 기본값으로 되돌리므로 바로 안쪽에서 앱 테마의 `iconTheme` 를 다시 건다. 이 한 겹이
/// 없으면 색을 정하지 않은 [IconButton] 이 검정(밝은 테마) · 흰색(어두운 테마)이
/// 되고, 바꾼 `iconTheme` 도 듣지 않는다.
class LegacyMaterialBridge extends StatelessWidget {
  /// [LegacyMaterialBridge] 를 생성한다.
  const LegacyMaterialBridge({required this.child, super.key});

  /// 장치 안에 그릴 위젯.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // 전환 기간에만 두는 임시 API 라 처음부터 사용 중단 표시가 붙어 있다.
    // ignore: deprecated_member_use
    return MaterialUiCompatibilityBridge(
      child: IconTheme(data: Theme.of(context).iconTheme, child: child),
    );
  }
}
