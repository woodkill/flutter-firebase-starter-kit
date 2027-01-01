// 한국어 낱말 줄바꿈 감싸개의 rich 생성자 `KeepHangulWordsText.rich` 성질 시험.
//
// 시험 ID: T-36-RICH-01 굵은 조각이 어절에 걸친 글 — 평문 · 이음 문자 자리 ·
// 원문 낭독 · 같은 조각의 Text.rich 와 바이트 같음 · T-36-RICH-02 기본 생성자
// 그대로(const · const 하위 클래스 · span 꼴) · T-36-RICH-03 평문 · 받은 조각 ·
// T-36-RICH-04 재구성 나무 꼴 · T-36-RICH-05 조각 경계에 걸친 글자의 이음 문자
// 자리 · T-36-RICH-06 서로게이트 갈림 · T-36-RICH-07 갈래 · 인자 전달 ·
// T-36-RICH-08 낭독 · T-36-RICH-09 처리하지 않는 조각 · T-36-RICH-10 처리하는
// 조각 · T-36-RICH-11 출시 빌드 갈래 · T-36-RICH-12 출시 빌드 판정(직계 ·
// 손자 조각 · 대조 행) · T-36-RICH-13 가이드 오류 요약 인용(유지보수자
// 트리 전용).
//
// span 꼴: 이음 문자 조각 = `J` · 그 밖 `TextSpan` = 스타일 이름(null `-` · 표
// 이름 · 표 밖 `s`) + `"글자"` + `[자식 …]` · `TextSpan` 이 아닌 조각 = `?` +
// 타입 이름 · 안쪽 `Text` 의 조각이 없으면 `D"글자"`.
//
// 표본은 이 파일 안 리터럴 — 킷 문구에 기대지 않는다. 보이지 않는 문자는
// `String.fromCharCode` · `\u{…}` 이스케이프로만 적고, 실패 문구에는 `<WJ>` 로
// 바꿔 보인다.
//
// 바이트 비교는 시험 글꼴 하나(`kCjkKrTestTextStyle`)로 그린다 — 앱 글꼴 · 테마
// 글꼴에 기대지 않는다.

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter_starter_kit/core/theme/app_theme.dart';
import 'package:flutter_starter_kit/l10n/generated/app_localizations.dart';
import 'package:flutter_starter_kit/shared/widgets/keep_hangul_words_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/cjk_test_fonts.dart';
import '../../helpers/keep_hangul_words_render_probe.dart';
import '../../helpers/planning_docs.dart';
import '../../helpers/source_text.dart';

/// 굵은 조각 스타일.
const TextStyle _bold = TextStyle(fontWeight: FontWeight.w700);

/// 기울임 조각 스타일.
const TextStyle _italic = TextStyle(fontStyle: FontStyle.italic);

/// 글자 간격 조각 스타일.
const TextStyle _spaced = TextStyle(letterSpacing: 1.5);

/// span 꼴의 스타일 표 — 조각 스타일 객체를 `identical` 로 찾는다.
const List<(TextStyle, String)> _styleNames = <(TextStyle, String)>[
  (_bold, 'b'),
  (_italic, 'i'),
  (_spaced, 'ls'),
];

/// 굵은 조각이 어절에 걸친 글.
const TextSpan _boldSample = TextSpan(
  children: <InlineSpan>[
    TextSpan(text: '서울'),
    TextSpan(text: '숲', style: _bold),
    TextSpan(text: ' 공원'),
  ],
);

/// 굵은 조각 안에 기울임 조각이 든 중첩 글.
const TextSpan _nestedSample = TextSpan(
  children: <InlineSpan>[
    TextSpan(text: '서울'),
    TextSpan(
      style: _bold,
      children: <InlineSpan>[
        TextSpan(text: '숲', style: _italic),
        TextSpan(text: ' 공원'),
      ],
    ),
  ],
);

/// 맨 위 조각이 글자와 자식을 함께 가진 글.
const TextSpan _textAndChildrenSample = TextSpan(
  text: '서울',
  style: _bold,
  children: <InlineSpan>[TextSpan(text: '숲 공원')],
);

/// 글자 간격 조각이 어절에 걸친 글.
const TextSpan _spacedSample = TextSpan(
  children: <InlineSpan>[
    TextSpan(text: '서울'),
    TextSpan(text: '숲 공원', style: _spaced),
  ],
);

/// 빈 조각이 섞인 글.
const TextSpan _emptyPiecesSample = TextSpan(
  children: <InlineSpan>[
    TextSpan(text: '서'),
    TextSpan(text: ''),
    TextSpan(),
    TextSpan(children: <InlineSpan>[]),
    TextSpan(text: '울숲'),
  ],
);

/// 한글 없는 글.
const TextSpan _latinSample = TextSpan(
  children: <InlineSpan>[
    TextSpan(text: 'Seoul '),
    TextSpan(text: 'Forest', style: _bold),
  ],
);

/// 감싸개를 상속한 시험용 위젯 — 기본 생성자가 const 그대로인지 본다.
class _SubclassedKeepHangulWordsText extends KeepHangulWordsText {
  const _SubclassedKeepHangulWordsText(super.data);
}

/// [TextSpan] 을 상속한 시험용 조각 — 처리하지 않는 조각이다.
class _CustomSpan extends TextSpan {
  const _CustomSpan({super.text});
}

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

/// span 꼴에 넣을 글자 — 보이지 않는 문자 · 구분 문자를 표기로 바꾼다.
String _escapeForm(String text) => escapeWordJoiner(text)
    .replaceAll('\r', '<CR>')
    .replaceAll('\n', '<LF>')
    .replaceAll('\t', '<TAB>')
    .replaceAll('"', '<Q>');

/// [style] 의 스타일 표 이름 — null 은 `-` · 표에 없으면 `s`.
String _styleName(TextStyle? style) {
  if (style == null) {
    return '-';
  }
  for (final (value, name) in _styleNames) {
    if (identical(value, style)) {
      return name;
    }
  }
  return 's';
}

/// [span] 나무를 span 꼴 문자열로 적는다 — [span] 이 null 이면 [data] 를
/// `D"글자"` 로 적는다.
String _describeSpanTree(InlineSpan? span, {String data = ''}) {
  if (span == null) {
    return 'D"${_escapeForm(data)}"';
  }
  if (span is! TextSpan || span.runtimeType != TextSpan) {
    return '?${span.runtimeType}';
  }
  final text = span.text;
  final children = span.children;
  if (text == wordJoiner &&
      children == null &&
      span.style == const TextStyle(letterSpacing: 0)) {
    return 'J';
  }
  final out = StringBuffer(_styleName(span.style));
  if (text != null) {
    out.write('"${_escapeForm(text)}"');
  }
  if (children != null) {
    out.write('[${children.map(_describeSpanTree).join(' ')}]');
  }
  return out.toString();
}

/// 감싸개 아래 [Text] 의 span 꼴.
String _innerForm(WidgetTester tester) {
  final inner = _innerText(tester);
  return _describeSpanTree(inner.textSpan, data: inner.data ?? '');
}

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
        expect(escapeWordJoiner(richPlain), escapeWordJoiner(basePlain));
        expect(
          wordJoiner.allMatches(richPlain).length,
          3,
          reason: escapeWordJoiner(richPlain),
        );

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
        final expected = await captureRawRgba(tester, _boundaryKey);
        await _pumpBox(tester, widget);
        final actual = await captureRawRgba(tester, _boundaryKey);
        expect(actual.height, expected.height);
        expect(listEquals(actual.bytes, expected.bytes), isTrue);
      },
    );
  });

  group('KeepHangulWordsText.rich 구조', () {
    testWidgets(
      'T-36-RICH-02 기본 생성자 그대로 — const · const 하위 클래스 · span 꼴이 rich 생성자 전과 같다',
      (tester) async {
        const widget = KeepHangulWordsText('가나');
        expect(widget.textSpan, isNull);
        const subclassed = _SubclassedKeepHangulWordsText('가나');
        expect(subclassed.data, '가나');
        expect(subclassed.textSpan, isNull);

        const forms = <(String, String)>[
          ('서울숲 공원', '-[-"서" J -"울" J -"숲 공" J -"원"]'),
          ('ID가', '-[-"I" J -"D" J -"가"]'),
          ('김철수さんの', '-[-"김" J -"철" J -"수さんの"]'),
          ('Wi-Fi로', '-[-"W" J -"i" J -"-" J -"F" J -"i" J -"로"]'),
        ];
        for (final (input, form) in forms) {
          await _pumpBox(tester, KeepHangulWordsText(input));
          expect(_innerForm(tester), form, reason: input);
        }
      },
    );

    testWidgets('T-36-RICH-03 평문은 조각을 이은 글이고 받은 조각을 그대로 둔다', (tester) async {
      for (final span in const <TextSpan>[
        _boldSample,
        _nestedSample,
        _textAndChildrenSample,
        _emptyPiecesSample,
      ]) {
        final widget = KeepHangulWordsText.rich(span);
        expect(widget.data, span.toPlainText());
        expect(identical(widget.textSpan, span), isTrue);
      }
    });

    testWidgets(
      'T-36-RICH-04 재구성 나무는 조각 구조 · 스타일 객체를 그대로 두고 경계 이음 문자를 앞 조각 끝에 둔다',
      (tester) async {
        const cases = <(TextSpan, String)>[
          (_boldSample, '-[-[-"서" J -"울" J] b[-"숲"] -[-" 공" J -"원"]]'),
          (_nestedSample, '-[-[-"서" J -"울" J] b[i[-"숲"] -[-" 공" J -"원"]]]'),
          (_textAndChildrenSample, 'b[-"서" J -"울" J -[-"숲 공" J -"원"]]'),
          (_spacedSample, '-[-[-"서" J -"울" J] ls[-"숲 공" J -"원"]]'),
        ];
        for (final (span, form) in cases) {
          await _pumpBox(tester, KeepHangulWordsText.rich(span));
          expect(_innerForm(tester), form);
        }
      },
    );

    testWidgets('T-36-RICH-05 조각 경계에 걸친 글자에서도 이음 문자 자리가 같은 평문의 기본 생성자와 같다', (
      tester,
    ) async {
      final cases = <TextSpan>[
        _boldSample,
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '가볍게 산책할 수 있는 서울'),
            TextSpan(text: '숲 공', style: _bold),
            TextSpan(text: '원 근처의 장소를 찾아봅니다 강남역'),
          ],
        ),
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '서울\r'),
            TextSpan(text: '\n공원 숲길'),
          ],
        ),
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(text: 'Cafe'),
            TextSpan(text: '\u{0301}로'),
          ],
        ),
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '김\u{1F469}'),
            TextSpan(text: '\u{200D}\u{1F4BB}님'),
          ],
        ),
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '김'),
            TextSpan(text: '\u{20BB7}田さん'),
          ],
        ),
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '서\u{1100}'),
            TextSpan(text: '\u{1161}울'),
          ],
        ),
        _emptyPiecesSample,
        _textAndChildrenSample,
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '서$wordJoiner울'),
            const TextSpan(text: '숲', style: _bold),
          ],
        ),
      ];
      var joinerCount = 0;
      for (final span in cases) {
        final plain = span.toPlainText();
        await _pumpBox(tester, KeepHangulWordsText(plain));
        final basePlain = _innerPlain(tester);
        await _pumpBox(tester, KeepHangulWordsText.rich(span));
        final richPlain = _innerPlain(tester);
        expect(
          escapeWordJoiner(richPlain),
          escapeWordJoiner(basePlain),
          reason: _escapeForm(plain),
        );
        joinerCount += wordJoiner.allMatches(richPlain).length;
      }
      expect(joinerCount, greaterThan(0));
    });

    testWidgets(
      'T-36-RICH-06 서로게이트 짝이 조각 경계에서 갈린 글은 같은 조각의 Text.rich 와 같은 오류를 보고한다',
      (tester) async {
        const span = TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '김\uD842'),
            TextSpan(text: '\uDFB7님'),
          ],
        );
        final widget = KeepHangulWordsText.rich(span);
        expect(widget.data, '김\u{20BB7}님');

        // 두 pump 에서 보고된 예외를 하나하나 받아 두고 그 목록끼리 비교한다.
        Future<List<String>> pumpAndCollect(Widget child) async {
          final reports = <String>[];
          final handler = FlutterError.onError;
          FlutterError.onError = (details) {
            reports.add(
              '${details.exception.runtimeType}: ${details.exception}',
            );
            handler?.call(details);
          };
          try {
            await _pumpBox(tester, child);
          } finally {
            FlutterError.onError = handler;
          }
          return reports;
        }

        final expectedReports = await pumpAndCollect(const Text.rich(span));
        final expected = tester.takeException();
        final actualReports = await pumpAndCollect(widget);
        final actual = tester.takeException();
        expect(expected, isNotNull);
        expect(actual, isNotNull);
        // 예외 종류는 보고 목록 비교가 대조한다 — takeException 은 보고가 여럿이면
        // 첫 예외가 아니라 요약 문자열을 돌려준다.
        expect(expectedReports, isNotEmpty);
        expect(actualReports, expectedReports);
      },
    );

    testWidgets(
      'T-36-RICH-07 한글 있는 판은 재구성 · 원문 낭독, 한글 없는 판은 받은 조각 그대로 · 앱 낭독만이고 인자 여섯은 둘 다 넘어간다',
      (tester) async {
        const style = TextStyle(fontSize: 18);
        const scaler = TextScaler.linear(1.5);
        const cases = <(TextSpan, String?, bool, String?)>[
          (_boldSample, null, true, '서울숲 공원'),
          (_boldSample, '앱 낭독', true, '앱 낭독'),
          (_latinSample, null, false, null),
          (_latinSample, 'App', false, 'App'),
        ];
        for (final (span, label, isRebuilt, expectedLabel) in cases) {
          await _pumpBox(
            tester,
            KeepHangulWordsText.rich(
              span,
              style: style,
              textAlign: TextAlign.center,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              semanticsLabel: label,
              textScaler: scaler,
            ),
          );
          final inner = _innerText(tester);
          final reason = '${span.toPlainText()} · $label';
          expect(inner.style, style, reason: reason);
          expect(inner.textAlign, TextAlign.center, reason: reason);
          expect(inner.softWrap, isFalse, reason: reason);
          expect(inner.overflow, TextOverflow.ellipsis, reason: reason);
          expect(inner.maxLines, 2, reason: reason);
          expect(inner.textScaler, scaler, reason: reason);
          expect(identical(inner.textSpan, span), !isRebuilt, reason: reason);
          expect(inner.semanticsLabel, expectedLabel, reason: reason);
        }
      },
    );

    testWidgets(
      'T-36-RICH-08 낭독 — 한글 있는 판은 원문 · 라벨, 한글 없는 판은 Text.rich 와 같은 낭독 · 라벨',
      (tester) async {
        final handle = tester.ensureSemantics();
        const cases = <(TextSpan, String?, String)>[
          (_boldSample, null, '서울숲 공원'),
          (_boldSample, '덮어쓰기', '덮어쓰기'),
          (_latinSample, null, 'Seoul Forest'),
          (_latinSample, 'Over', 'Over'),
        ];
        for (final (span, label, expected) in cases) {
          await _pumpBox(
            tester,
            KeepHangulWordsText.rich(span, semanticsLabel: label),
          );
          final actual = tester
              .getSemantics(find.byType(KeepHangulWordsText))
              .label;
          expect(escapeWordJoiner(actual), expected, reason: '$label');
        }

        await _pumpBox(tester, const Text.rich(_latinSample));
        expect(tester.getSemantics(find.byType(Text)).label, 'Seoul Forest');
        handle.dispose();
      },
    );

    testWidgets(
      'T-36-RICH-09 처리하지 않는 조각 12꼴은 한글 유무와 무관하게 생성 때 위치 · 항목 · 안내를 담은 FlutterError 로 멈춘다',
      (tester) async {
        final recognizer = TapGestureRecognizer();
        addTearDown(recognizer.dispose);
        final rows = <(String, String, TextSpan Function(String))>[
          (
            'WidgetSpan',
            'textSpan.children[1]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text),
                const WidgetSpan(child: SizedBox()),
              ],
            ),
          ),
          (
            'recognizer',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text, recognizer: recognizer),
              ],
            ),
          ),
          (
            'mouseCursor',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text, mouseCursor: SystemMouseCursors.text),
              ],
            ),
          ),
          (
            'onEnter',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[TextSpan(text: text, onEnter: (_) {})],
            ),
          ),
          (
            'onExit',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[TextSpan(text: text, onExit: (_) {})],
            ),
          ),
          (
            'semanticsLabel',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text, semanticsLabel: '낭독'),
              ],
            ),
          ),
          (
            'semanticsIdentifier',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text, semanticsIdentifier: 'id'),
              ],
            ),
          ),
          (
            'locale',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text, locale: const Locale('ko')),
              ],
            ),
          ),
          (
            'spellOut',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[TextSpan(text: text, spellOut: true)],
            ),
          ),
          (
            'spellOut',
            'textSpan.children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[TextSpan(text: text, spellOut: false)],
            ),
          ),
          ('_CustomSpan', 'textSpan 이', (text) => _CustomSpan(text: text)),
          (
            '_CustomSpan',
            'textSpan.children[0].children[0]',
            (text) => TextSpan(
              children: <InlineSpan>[
                TextSpan(children: <InlineSpan>[_CustomSpan(text: text)]),
              ],
            ),
          ),
        ];
        for (final text in const <String>['서울숲', 'Seoul']) {
          for (final (field, path, buildSpan) in rows) {
            final span = buildSpan(text);
            expect(
              () => KeepHangulWordsText.rich(span),
              throwsA(
                isA<FlutterError>().having(
                  (error) => error.toString(),
                  'message',
                  allOf(
                    contains(field),
                    contains(path),
                    contains('Text.rich 로 그린다'),
                  ),
                ),
              ),
              reason: '$text · $field · $path',
            );
          }
        }
      },
    );

    testWidgets(
      'T-36-RICH-10 처리하는 조각(명시한 기본 커서 · 스타일 locale · 글자 간격 · 중첩 · 빈 조각)은 한글 유무와 무관하게 통과한다',
      (tester) async {
        for (final text in const <String>['서울숲', 'Seoul']) {
          final spans = <TextSpan>[
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text, mouseCursor: MouseCursor.defer),
              ],
            ),
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: text,
                  style: const TextStyle(locale: Locale('ko')),
                ),
              ],
            ),
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: text,
                  style: const TextStyle(
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(children: <InlineSpan>[TextSpan(text: text)]),
                  ],
                ),
              ],
            ),
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text),
                const TextSpan(),
              ],
            ),
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text),
                const TextSpan(children: <InlineSpan>[]),
              ],
            ),
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: text),
                const TextSpan(text: ''),
              ],
            ),
          ];
          for (final span in spans) {
            expect(
              () => KeepHangulWordsText.rich(span),
              returnsNormally,
              reason: _describeSpanTree(span),
            );
          }
        }
      },
    );

    // 시험에는 assert 를 끄는 옵션이 없어, 처리하는 조각으로 만든 뒤 조각
    // 목록을 바꿔(문서상 지원하지 않는 사용) 출시 빌드와 같은 build 갈래를 돈다.
    // 덮지 못하는 것: assert 가 빠진 생성자 경로 — 출시 빌드에서 처리하지 않는
    // 조각으로 만들면 `data` 에 자리표시 글자 · 조각 낭독 문구가 들어간다.
    testWidgets(
      'T-36-RICH-11 출시 빌드 갈래 — 처리하지 않는 조각이 섞인 글은 예외 없이 받은 조각 그대로 · 앱 낭독만으로 그린다',
      (tester) async {
        final kids = <InlineSpan>[const TextSpan(text: '서울숲 공원')];
        final span = TextSpan(children: kids);
        final widget = KeepHangulWordsText.rich(span);
        kids.add(const WidgetSpan(child: SizedBox(width: 10, height: 10)));
        await _pumpBox(tester, widget);
        expect(tester.takeException(), isNull);
        final inner = _innerText(tester);
        expect(identical(inner.textSpan, span), isTrue);
        expect(inner.semanticsLabel, isNull);
        expect(wordJoiner.allMatches(_innerPlain(tester)).length, 0);
        expect(widget.data, '서울숲 공원');

        final labeledKids = <InlineSpan>[const TextSpan(text: '서울숲 공원')];
        final labeled = KeepHangulWordsText.rich(
          TextSpan(children: labeledKids),
          semanticsLabel: '앱 낭독',
        );
        labeledKids.add(
          const WidgetSpan(child: SizedBox(width: 10, height: 10)),
        );
        await _pumpBox(tester, labeled);
        expect(tester.takeException(), isNull);
        expect(_innerText(tester).semanticsLabel, '앱 낭독');
      },
    );

    // T-36-RICH-11 과 같은 틈(만든 뒤 조각 목록을 바꾼다)으로 출시 빌드 판정을
    // 직접 조각 · 손자 조각 · 항목(recognizer) · 하위 클래스 양쪽 방향으로 본다.
    testWidgets(
      'T-36-RICH-12 출시 빌드 판정 — 직계 · 손자 조각의 처리하지 않는 항목은 받은 조각 그대로, 처리하는 손자 조각은 재구성',
      (tester) async {
        final recognizer = TapGestureRecognizer();
        addTearDown(recognizer.dispose);
        // (이름, 조각 목록에 더할 조각, 손자 자리에 더할지, 재구성 기대)
        final rows = <(String, InlineSpan, bool, bool)>[
          (
            '직계 recognizer',
            TextSpan(text: '탭', recognizer: recognizer),
            false,
            false,
          ),
          ('직계 하위 클래스', const _CustomSpan(text: '맞춤'), false, false),
          ('손자 WidgetSpan', const WidgetSpan(child: SizedBox()), true, false),
          (
            '손자 recognizer',
            TextSpan(text: '탭', recognizer: recognizer),
            true,
            false,
          ),
          ('손자 하위 클래스', const _CustomSpan(text: '맞춤'), true, false),
          (
            '처리하는 손자(대조)',
            const TextSpan(text: ' 공원', style: _bold),
            true,
            true,
          ),
        ];
        for (final (name, added, atGrandchild, isRebuilt) in rows) {
          final kids = <InlineSpan>[const TextSpan(text: '서울숲 공원')];
          final grandKids = <InlineSpan>[const TextSpan(text: '서울')];
          if (atGrandchild) {
            kids.add(TextSpan(children: grandKids));
          }
          final span = TextSpan(children: kids);
          final widget = KeepHangulWordsText.rich(span);
          (atGrandchild ? grandKids : kids).add(added);
          await _pumpBox(tester, widget);
          expect(tester.takeException(), isNull, reason: name);
          final inner = _innerText(tester);
          expect(identical(inner.textSpan, span), !isRebuilt, reason: name);
          expect(
            inner.semanticsLabel,
            isRebuilt ? widget.data : isNull,
            reason: name,
          );
          final joiners = wordJoiner.allMatches(_innerPlain(tester)).length;
          if (isRebuilt) {
            expect(joiners, greaterThan(0), reason: name);
          } else {
            expect(joiners, 0, reason: name);
          }
        }
      },
    );

    // 가이드 문제 해결 줄이 따옴표로 인용한 오류 요약이 실제 요약과 한 글자도
    // 다르지 않은지 본다 — 유지보수자 트리 전용.
    group('가이드 인용', skip: skipUnlessMaintainerTree(), () {
      test('T-36-RICH-13 가이드 문제 해결 줄이 인용한 문구가 rich 생성자 오류 요약과 같다', () {
        final guide = readTrackedFile('docs/guide.md');
        final section = sliceMarkdownSection(
          sliceMarkdownSection(guide, '## 한국어 문구 줄바꿈', maxLevel: 2),
          '### 문제 해결',
          maxLevel: 3,
        );
        final bullets = RegExp(
          r'^- \*\*시험이 `([^`]*)` 로 멈춘다\.\*\*$',
          multiLine: true,
        ).allMatches(section).map((m) => m.group(1)!).toList();
        final quotes = bullets
            .where((quote) => quote.contains('KeepHangulWordsText.rich'))
            .toList();
        expect(quotes, hasLength(1), reason: '$bullets');

        final quote = quotes.single;
        expect(
          () => KeepHangulWordsText.rich(
            const TextSpan(
              children: <InlineSpan>[
                TextSpan(text: '서울숲'),
                WidgetSpan(child: SizedBox()),
              ],
            ),
          ),
          throwsA(
            isA<FlutterError>()
                .having(
                  (error) => error.diagnostics.first.toString(),
                  'summary',
                  quote,
                )
                .having(
                  (error) => error.toString().split('\n').first,
                  'first line',
                  quote,
                ),
          ),
        );
      });
    });
  });
}
