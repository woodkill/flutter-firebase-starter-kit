// 한국어 낱말 줄바꿈 감싸개의 rich 생성자 `KeepHangulWordsText.rich` 성질 시험.
//
// 시험 ID: T-36-RICH-01 굵은 조각이 어절에 걸친 글 — 평문 · 이음 문자 자리 ·
// 원문 낭독 · 같은 조각의 Text.rich 와 바이트 같음.
//
// 표본은 이 파일 안 리터럴 — 킷 문구에 기대지 않는다. 보이지 않는 문자는
// `String.fromCharCode` · `\u{…}` 이스케이프로만 적고, 실패 문구에는 `<WJ>` 로
// 바꿔 보인다.
//
// 바이트 비교는 시험 글꼴 하나(`kCjkKrTestTextStyle`)로 그린다 — 앱 글꼴 · 테마
// 글꼴에 기대지 않는다.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_starter_kit/shared/widgets/keep_hangul_words_text.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/cjk_test_fonts.dart';

/// 이음 문자(U+2060 WORD JOINER).
final String _wj = String.fromCharCode(0x2060);

/// 굵은 조각 스타일.
const TextStyle _bold = TextStyle(fontWeight: FontWeight.w700);

/// 픽셀 캡처 대상 [RepaintBoundary] 의 key.
final GlobalKey _boundaryKey = GlobalKey();

/// [child] 를 앱 테마 · [locale] 로 폭 [width] 상자 안에 pump 한다.
Future<void> _pumpBox(
  WidgetTester tester,
  Widget child, {
  double width = 360,
  Locale locale = const Locale('ko'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: _boundaryKey,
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

/// [_boundaryKey] 상자를 배율 3 으로 찍은 rawRgba 바이트와 상자 높이.
Future<({List<int> bytes, double height})> _capture(WidgetTester tester) async {
  final boundary =
      _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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

/// 감싸개 아래 [Text] 위젯을 찾는다.
Text _innerText(WidgetTester tester) {
  return tester.widget<Text>(
    find.descendant(
      of: find.byType(KeepHangulWordsText),
      matching: find.byType(Text),
    ),
  );
}

/// 감싸개 아래 [Text] 의 평문(이음 문자 포함 · 조각 낭독 문구 제외).
String _innerPlain(WidgetTester tester) {
  final inner = _innerText(tester);
  return inner.data ??
      inner.textSpan!.toPlainText(includeSemanticsLabels: false);
}

/// 이음 문자를 `<WJ>` 로 바꿔 실패 문구에 보이게 한다.
String _escape(String text) => text.replaceAll(_wj, '<WJ>');

void main() {
  setUpAll(loadCjkTestFonts);

  group('KeepHangulWordsText.rich 관통', () {
    testWidgets(
      'T-36-RICH-01 굵은 조각이 어절에 걸친 글 — 평문 · 이음 문자 자리 · 원문 낭독 · Text.rich 와 바이트 같음',
      (tester) async {
        const plain = '서울숲 공원';
        const span = TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '서울'),
            TextSpan(text: '숲', style: _bold),
            TextSpan(text: ' 공원'),
          ],
        );

        // ① 평문은 조각을 이은 원문이다.
        final widget = KeepHangulWordsText.rich(
          span,
          style: kCjkKrTestTextStyle,
        );
        expect(widget.data, plain);

        // ② 이음 문자 자리는 같은 평문의 기본 생성자와 같다.
        await _pumpBox(
          tester,
          const KeepHangulWordsText(plain, style: kCjkKrTestTextStyle),
        );
        final basePlain = _innerPlain(tester);
        await _pumpBox(tester, widget);
        final richPlain = _innerPlain(tester);
        expect(_escape(richPlain), _escape(basePlain));
        expect(_wj.allMatches(richPlain).length, 3, reason: _escape(richPlain));

        // ③ 낭독은 원문이다.
        final handle = tester.ensureSemantics();
        await _pumpBox(tester, widget);
        expect(
          tester.getSemantics(find.byType(KeepHangulWordsText)).label,
          plain,
        );
        handle.dispose();

        // ④ 한 줄 글이라 줄 위치가 같다 — 같은 조각의 Text.rich 와 바이트가 같다.
        await _pumpBox(
          tester,
          const Text.rich(span, style: kCjkKrTestTextStyle),
        );
        final expected = await _capture(tester);
        await _pumpBox(tester, widget);
        final actual = await _capture(tester);
        expect(actual.height, expected.height);
        expect(listEquals(actual.bytes, expected.bytes), isTrue);
      },
    );
  });
}
