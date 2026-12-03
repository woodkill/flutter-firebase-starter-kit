// 한국어 낱말 줄바꿈 감싸개의 rich 판 시험 두 파일이 함께 쓰는 렌더 · 이음 문자
// 판정 헬퍼.
//
// 두 파일은 렌더 바이트를 비교하고 이음 문자(U+2060) 자리를 세며, 그 캡처 ·
// 이음 문자 정의를 이 파일 한 곳에서 import 한다. 기본 생성자 시험
// (`keep_hangul_words_text_test.dart`)은 자기 이음 문자 정의 `_wj` 를 그대로 둔다.
//
// **왜 따로 두나:** 캡처 방식(배율 · 바이트 형식)이나 이음 문자 표기가 두 파일에
// 사본으로 갈라지면, 같은 이름의 「바이트 같음」 · 「이음 문자 자리」 판정이
// 두 파일에서 다른 것을 재게 된다.
//
// 부르는 곳: `test/shared/widgets/keep_hangul_words_text_rich_test.dart` ·
// `test/shared/widgets/keep_hangul_words_text_rich_pixel_test.dart`.

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 이음 문자(U+2060 WORD JOINER).
///
/// 보이지 않는 문자라 원문 글자로 적지 않고 코드 포인트로 만든다.
final String wordJoiner = String.fromCharCode(0x2060);

/// [text] 의 이음 문자를 `<WJ>` 로 바꿔 실패 문구에 보이게 한다.
String escapeWordJoiner(String text) => text.replaceAll(wordJoiner, '<WJ>');

/// [key] 가 달린 [RepaintBoundary] 를 배율 3 으로 찍은 rawRgba 바이트와 상자
/// 높이를 돌려준다.
///
/// 바이트를 얻지 못하면 시험을 실패시킨다.
Future<({List<int> bytes, double height})> captureRawRgba(
  WidgetTester tester,
  GlobalKey key,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  List<int>? bytes;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    // 바이트 비교 형식을 rawRgba 로 못 박는다 — 기본값에 기대지 않는다.
    // ignore: avoid_redundant_argument_values
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data?.buffer.asUint8List();
    image.dispose();
  });
  expect(bytes, isNotNull);
  return (bytes: bytes!, height: boundary.size.height);
}
