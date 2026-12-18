// 모든 화면 위에 덮을 막는 화면 — 내 앱의 파일이다(킷 판은 막지 않는다).
import 'package:flutter/widgets.dart';

import 'app_block_slot.dart';

/// 지금 막을 화면을 돌려준다 — 막지 않으면 null 이다.
///
/// - 킷은 앱 시작 · 백그라운드 복귀 때와, `input.watch` 로 지켜본 값이 바뀔
///   때마다 이 함수를 다시 부른다. 화면만 돌려주고 다른 일을 하지 않는다.
/// - 킷 판은 막지 않는다(늘 null).
/// - 돌려준 화면은 Navigator 밖에서 그려진다 — 그 안에서 대화상자 · 시트 ·
///   다른 화면을 열 수 없고(`showDialog` · `Navigator.of` · `context.go` 가
///   던진다) `PopScope` 는 듣지 않는다(Android 뒤로 가기는 앱 밖으로 나간다).
/// - 이 함수가 던지면 킷은 막지 않고 오류 보고에 한 번 남긴다.
/// - 킷은 이 파일을 고치지 않는다. `App` 을 그리는 킷 시험은 이 함수 대신
///   「없음」 함수를 넘긴다(`App.appBlockScreenBuilder`).
/// - 안내: `docs/guide.md` 「막는 화면 끼우기」.
Widget? buildAppBlockScreen(AppBlockScreenInput input) => null;
