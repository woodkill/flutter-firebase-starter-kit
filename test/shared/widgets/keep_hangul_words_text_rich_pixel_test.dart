// 한국어 낱말 줄바꿈 감싸개 rich 생성자의 렌더 바이트 성질 시험(시험 글꼴).
//
// 시험 ID: T-36-PIX-01 사례 행렬(사례 15 × 폭 3 × 배율 2) · T-36-PIX-02 말줄임
// 훑기(2줄 · 말줄임 문구 4 × 폭 6 × 배율 3) · T-36-PIX-03 어절 안 줄바꿈 0.
//
// 바이트 같음은 시험 글꼴 MockCjkKR 하나로만 단언한다 — 앱 글꼴 · 테마 글꼴에
// 기대지 않아 앱 글꼴을 바꾸거나 뺀 저장소에서도 결과가 같다. 버튼 golden 의
// Roboto 묶음은 줄이 같아도 바이트가 다를 수 있는 알려진 예외라 쓰지 않는다.
//
// 분류: a = 바이트 같음 · b = 줄 시작(이음 문자 뺀 원문 offset)이 다름 ·
// c = 줄 시작 같음 · 바이트 또는 높이 다름(있으면 실패).
//
// 칸 열쇠는 `<이름>@<폭>@<배율 소수 한 자리>` 다. 이음 문자는 원문 글자로 적지
// 않고 `String.fromCharCode` 로 만들며, 실패 문구에는 `<WJ>` 로 바꿔 보인다.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_starter_kit/shared/widgets/keep_hangul_words_text.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/cjk_test_fonts.dart';

/// 이음 문자(U+2060 WORD JOINER).
final String _wj = String.fromCharCode(0x2060);

/// 픽셀 캡처 대상 [RepaintBoundary] 의 key.
final GlobalKey _boxKey = GlobalKey();

/// 여러 사례가 함께 쓰는 뒤쪽 글.
const String _rest = ' 공원 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다';

/// 굵은 조각 스타일.
const TextStyle _bold = TextStyle(fontWeight: FontWeight.w700);

/// 기울임 조각 스타일.
const TextStyle _italic = TextStyle(fontStyle: FontStyle.italic);

/// 말줄임 훑기의 굵은 조각 스타일.
const TextStyle _w600 = TextStyle(fontWeight: FontWeight.w600);

/// 사례 행렬의 사례 하나 — 이름 · 조각 · 위젯 인자.
class _Case {
  const _Case(
    this.name,
    this.build, {
    this.widgetStyle,
    this.maxLines,
    this.overflow,
    this.semanticsLabel,
  });

  /// 칸 열쇠의 이름.
  final String name;

  /// 기준 글자 스타일을 받아 조각 나무를 만든다.
  final TextSpan Function(TextStyle font) build;

  /// 위젯 `style` 을 기준 스타일에서 바꾼다(없으면 기준 그대로).
  final TextStyle Function(TextStyle base)? widgetStyle;

  /// 위젯 `maxLines`.
  final int? maxLines;

  /// 위젯 `overflow`.
  final TextOverflow? overflow;

  /// 위젯 `semanticsLabel`.
  final String? semanticsLabel;
}

/// 사례 행렬의 사례 15.
final List<_Case> _cases = <_Case>[
  _Case(
    'uniform',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(text: '숲'),
        TextSpan(text: _rest),
      ],
    ),
  ),
  _Case(
    'bold',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(text: '숲', style: _bold),
        TextSpan(text: _rest),
      ],
    ),
  ),
  _Case(
    'bold_mid',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '가볍게 산책할 수 있는 서울'),
        TextSpan(text: '숲 공', style: _bold),
        TextSpan(text: '원 근처의 장소를 찾아봅니다 강남역'),
      ],
    ),
  ),
  _Case(
    'nested',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(
          style: _bold,
          children: <InlineSpan>[
            TextSpan(text: '숲', style: _italic),
            TextSpan(text: ' 공원'),
          ],
        ),
        TextSpan(text: ' 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다'),
      ],
    ),
  ),
  _Case(
    'letterspacing',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(text: '숲 공원', style: TextStyle(letterSpacing: 1.5)),
        TextSpan(text: ' 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다'),
      ],
    ),
  ),
  _Case(
    'fontsize_adjacent',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울', style: TextStyle(fontSize: 14)),
        TextSpan(text: '숲', style: TextStyle(fontSize: 22)),
        TextSpan(text: _rest, style: TextStyle(fontSize: 14)),
      ],
    ),
  ),
  _Case(
    'fontsize_big_then_small',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울', style: TextStyle(fontSize: 14)),
        TextSpan(text: '숲', style: TextStyle(fontSize: 22)),
        TextSpan(
          text: '공원 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다',
          style: TextStyle(fontSize: 14),
        ),
      ],
    ),
  ),
  _Case(
    'fontsize_small_then_big',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울', style: TextStyle(fontSize: 22)),
        TextSpan(text: '숲', style: TextStyle(fontSize: 12)),
        TextSpan(
          text: '공원 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다',
          style: TextStyle(fontSize: 22),
        ),
      ],
    ),
  ),
  _Case(
    'parent_bigger',
    (_) => const TextSpan(
      style: TextStyle(fontSize: 30),
      children: <InlineSpan>[
        TextSpan(text: '서울', style: TextStyle(fontSize: 12)),
        TextSpan(text: '숲', style: TextStyle(fontSize: 20)),
        TextSpan(text: _rest, style: TextStyle(fontSize: 12)),
      ],
    ),
  ),
  _Case(
    'parent_height',
    (_) => const TextSpan(
      style: TextStyle(height: 2.5),
      children: <InlineSpan>[
        TextSpan(text: '서울', style: TextStyle(height: 1)),
        TextSpan(
          text: '숲',
          style: TextStyle(height: 1, fontWeight: FontWeight.w700),
        ),
        TextSpan(text: _rest, style: TextStyle(height: 1)),
      ],
    ),
  ),
  _Case(
    'toplevel_widget',
    (_) => const TextSpan(
      style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF1E40AF)),
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(text: '숲', style: _italic),
        TextSpan(text: _rest),
      ],
    ),
    widgetStyle: (b) => b.copyWith(fontSize: 16),
  ),
  _Case(
    'inherit_false',
    (f) => TextSpan(
      children: <InlineSpan>[
        const TextSpan(text: '서울'),
        TextSpan(
          text: '숲',
          style: TextStyle(
            inherit: false,
            fontFamily: f.fontFamily,
            fontFamilyFallback: f.fontFamilyFallback,
            fontSize: 18,
            color: const Color(0xFFB91C1C),
          ),
        ),
        const TextSpan(text: _rest),
      ],
    ),
  ),
  _Case(
    'fallback_debuglabel',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(
          text: '숲 공원',
          style: TextStyle(
            debugLabel: 'probe',
            fontFamilyFallback: <String>['MockCjkJP'],
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(text: ' 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다'),
      ],
    ),
  ),
  _Case(
    'latin_kern',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: 'Wi-'),
        TextSpan(text: 'Fi로', style: _bold),
        TextSpan(text: ' 연결합니다 AVATAR 검색 결과를 가볍게 찾아봅니다'),
      ],
    ),
  ),
  _Case(
    'adopter',
    (_) => const TextSpan(
      children: <InlineSpan>[
        TextSpan(text: '서울'),
        TextSpan(
          text: '숲',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        TextSpan(text: _rest),
      ],
    ),
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    semanticsLabel: '서울숲 공원 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다',
  ),
];

/// 말줄임 훑기 문구 4 — (이름, 앞, 굵게, 뒤) · 굵은 조각이 어절에 걸친다.
const List<(String, String, String, String)> _texts =
    <(String, String, String, String)>[
      ('park', '서울', '숲', ' 공원 근처에서 가볍게 산책할 수 있는 장소를 찾아봅니다'),
      ('station', '강남', '역 2번', ' 출구 앞 커피전문점 리저브 강남대로점 매장 안내'),
      ('museum', '국립중앙', '박물관', ' 어린이박물관 체험관 입구 안내데스크 바로 옆 휴게실'),
      ('mixed', 'Wi-Fi 되는 ', '스터디', '카페 성수동 24시간 영업점 주차 가능 매장'),
    ];

/// 이음 문자를 `<WJ>` 로 바꿔 실패 문구에 보이게 한다.
String _escape(String text) => text.replaceAll(_wj, '<WJ>');

/// 칸 열쇠 `<이름>@<폭>@<배율 소수 한 자리>`.
String _cellKey(String name, String width, double scale) =>
    '$name@$width@${scale.toStringAsFixed(1)}';

/// [child] 를 테마 없는 앱의 왼쪽 위에 폭 [width] 흰 상자로 pump 한다.
Future<void> _pumpTopLeft(
  WidgetTester tester,
  Widget child,
  double width,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _boxKey,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

/// [_boxKey] 상자를 배율 3 으로 찍은 rawRgba 바이트와 상자 높이.
Future<({List<int> bytes, double height})> _captureRaw(
  WidgetTester tester,
) async {
  final boundary =
      _boxKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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

/// 상자 안 [RichText] 의 줄 시작(이음 문자 뺀 원문 offset) · 줄 수 초과 여부 ·
/// 이음 문자 수.
({List<int> starts, bool exceeded, int joiners}) _lines(
  WidgetTester tester,
  double width,
) {
  final rt = tester.widget<RichText>(
    find.descendant(of: find.byKey(_boxKey), matching: find.byType(RichText)),
  );
  final painter = TextPainter(
    text: rt.text,
    textDirection: TextDirection.ltr,
    textAlign: rt.textAlign,
    textScaler: rt.textScaler,
    maxLines: rt.maxLines,
    ellipsis: rt.overflow == TextOverflow.ellipsis ? '…' : null,
    locale: rt.locale,
    strutStyle: rt.strutStyle,
    textWidthBasis: rt.textWidthBasis,
    textHeightBehavior: rt.textHeightBehavior,
  )..layout(maxWidth: width);
  final plain = rt.text.toPlainText(includeSemanticsLabels: false);
  final starts = <int>{};
  for (var i = 0; i < plain.length; i++) {
    final start = painter.getLineBoundary(TextPosition(offset: i)).start;
    if (start >= 0) {
      starts.add(start);
    }
  }
  final original = <int>[
    for (final start in starts)
      plain.substring(0, start).replaceAll(_wj, '').length,
  ]..sort();
  final exceeded = painter.didExceedMaxLines;
  painter.dispose();
  return (
    starts: original,
    exceeded: exceeded,
    joiners: _wj.allMatches(plain).length,
  );
}

/// 같은 조각 · 같은 인자로 그린 `Text.rich` 와 rich 판 한 칸의 결과.
typedef _PairResult = ({
  String cls,
  List<int> startsText,
  List<int> startsRich,
  double heightText,
  double heightRich,
  bool exceededText,
  int joinersRich,
});

/// [span] 을 같은 인자로 `Text.rich` 와 rich 판으로 차례로 그려 분류한다.
Future<_PairResult> _renderPair(
  WidgetTester tester, {
  required TextSpan span,
  required TextStyle style,
  required TextScaler textScaler,
  required double width,
  int? maxLines,
  TextOverflow? overflow,
  String? semanticsLabel,
}) async {
  await _pumpTopLeft(
    tester,
    Text.rich(
      span,
      style: style,
      textScaler: textScaler,
      maxLines: maxLines,
      overflow: overflow,
      semanticsLabel: semanticsLabel,
    ),
    width,
  );
  final text = await _captureRaw(tester);
  final textLines = _lines(tester, width);

  await _pumpTopLeft(
    tester,
    KeepHangulWordsText.rich(
      span,
      style: style,
      textScaler: textScaler,
      maxLines: maxLines,
      overflow: overflow,
      semanticsLabel: semanticsLabel,
    ),
    width,
  );
  final rich = await _captureRaw(tester);
  final richLines = _lines(tester, width);

  final String cls;
  if (text.height == rich.height && listEquals(text.bytes, rich.bytes)) {
    cls = 'a';
  } else if (!listEquals(textLines.starts, richLines.starts)) {
    cls = 'b';
  } else {
    cls = 'c';
  }
  return (
    cls: cls,
    startsText: textLines.starts,
    startsRich: richLines.starts,
    heightText: text.height,
    heightRich: rich.height,
    exceededText: textLines.exceeded,
    joinersRich: richLines.joiners,
  );
}

/// c 칸 실패 문구 — 칸 열쇠 · 줄 시작 · 높이.
String _describeCell(String key, _PairResult result) =>
    '$key starts=${result.startsText.join(',')} '
    'height=${result.heightText}/${result.heightRich}';

/// [plain] 에서 줄 시작 [starts] 가운데 공백 · 줄바꿈 바로 뒤가 아닌 것(0 제외).
List<int> _startsInsideWord(String plain, List<int> starts) => <int>[
  for (final start in starts)
    if (start > 0 && plain[start - 1] != ' ' && plain[start - 1] != '\n') start,
];

void main() {
  setUpAll(loadCjkTestFonts);

  testWidgets('T-36-PIX-01 사례 행렬 — 줄 시작이 같은 칸은 같은 조각의 Text.rich 와 바이트가 같다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2000 * 3, 3000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    const widths = <(String, double)>[
      ('wide', 1900),
      ('360', 360),
      ('280', 280),
    ];
    const scales = <double>[1, 2];
    final classes = <String, String>{};
    final cCells = <String>[];
    final noJoiner = <String>[];
    for (final c in _cases) {
      for (final (widthName, width) in widths) {
        for (final scale in scales) {
          const base = kCjkKrTestTextStyle;
          final key = _cellKey(c.name, widthName, scale);
          final result = await _renderPair(
            tester,
            span: c.build(base),
            style: c.widgetStyle?.call(base) ?? base,
            textScaler: TextScaler.linear(scale),
            width: width,
            maxLines: c.maxLines,
            overflow: c.overflow,
            semanticsLabel: c.semanticsLabel,
          );
          classes[key] = result.cls;
          if (result.cls == 'c') {
            cCells.add(_describeCell(key, result));
          }
          if (result.joinersRich == 0) {
            noJoiner.add(key);
          }
        }
      }
    }

    expect(classes.length, 90);
    expect(cCells, isEmpty, reason: '줄 시작이 같은데 바이트 · 높이가 다른 칸');
    expect(noJoiner, isEmpty, reason: '이음 문자가 없는 rich 판 칸');
    for (final key in const <String>[
      'parent_bigger@wide@1.0',
      'parent_height@wide@1.0',
      'bold@wide@1.0',
      'letterspacing@wide@1.0',
      'bold_mid@360@1.0',
    ]) {
      expect(classes[key], 'a', reason: key);
    }
    for (final key in const <String>['bold@280@1.0', 'bold_mid@280@1.0']) {
      expect(classes[key], 'b', reason: key);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('T-36-PIX-02 말줄임 훑기 — 2줄 · 말줄임 · 굵은 조각에서 줄 시작이 같은 칸은 바이트가 같다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800 * 3, 1200 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    const widths = <double>[120, 144, 168, 216, 240, 264];
    const scales = <double>[1, 1.3, 2];
    final classes = <String, String>{};
    final exceeded = <String, bool>{};
    final cCells = <String>[];
    for (final (name, before, bold, after) in _texts) {
      final span = TextSpan(
        children: <InlineSpan>[
          TextSpan(text: before),
          TextSpan(text: bold, style: _w600),
          TextSpan(text: after),
        ],
      );
      final plain = span.toPlainText();
      for (final width in widths) {
        for (final scale in scales) {
          final key = _cellKey(name, '${width.toInt()}', scale);
          final result = await _renderPair(
            tester,
            span: span,
            style: kCjkKrTestTextStyle,
            textScaler: TextScaler.linear(scale),
            width: width,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            semanticsLabel: plain,
          );
          classes[key] = result.cls;
          exceeded[key] = result.exceededText;
          if (result.cls == 'c') {
            cCells.add(_describeCell(key, result));
          }
        }
      }
    }

    expect(classes.length, 72);
    expect(cCells, isEmpty, reason: '줄 시작이 같은데 바이트 · 높이가 다른 칸');
    for (final key in const <String>[
      'park@168@1.0',
      'park@168@1.3',
      'park@264@2.0',
      'station@120@1.0',
      'station@144@2.0',
      'museum@120@1.3',
      'mixed@144@1.0',
    ]) {
      expect(exceeded[key], isTrue, reason: key);
      expect(classes[key], 'a', reason: key);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets(
    'T-36-PIX-03 어절 안 줄바꿈 0 — rich 판은 굵은 조각이 어절에 걸쳐도 어절 경계에서만 줄을 바꾼다',
    (tester) async {
      const widths = <double>[280, 360];
      const scales = <double>[1, 2];
      final insideWordRich = <String>[];
      final insideWordText = <String>[];
      for (final name in const <String>['bold', 'bold_mid']) {
        final c = _cases.firstWhere((c) => c.name == name);
        const base = kCjkKrTestTextStyle;
        final span = c.build(base);
        final plain = span.toPlainText();
        for (final width in widths) {
          for (final scale in scales) {
            final key = _cellKey(name, '${width.toInt()}', scale);
            final result = await _renderPair(
              tester,
              span: span,
              style: base,
              textScaler: TextScaler.linear(scale),
              width: width,
            );
            final richInside = _startsInsideWord(plain, result.startsRich);
            if (richInside.isNotEmpty) {
              insideWordRich.add(
                '$key ${richInside.join(',')} ${_escape(plain)}',
              );
            }
            if (_startsInsideWord(plain, result.startsText).isNotEmpty) {
              insideWordText.add(key);
            }
          }
        }
      }

      expect(insideWordRich, isEmpty, reason: '어절 안에서 줄을 바꾼 rich 판 칸');
      expect(
        insideWordText,
        isNotEmpty,
        reason: '같은 조각의 Text.rich 가 어절 안에서 줄을 바꾼 칸이 없다',
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
