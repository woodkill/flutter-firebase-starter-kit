import 'package:flutter/widgets.dart';

/// 이음 문자(U+2060 WORD JOINER) — 앞뒤 글자 사이에서 줄을 바꾸지 않게 한다.
final String _wordJoiner = String.fromCharCode(0x2060);

/// 한글 음절(가 ~ 힣) 하나.
final RegExp _hangulSyllable = RegExp('[가-힣]');

/// [grapheme] 이 덩어리를 나누는 공백(띄어쓰기 · 줄바꿈 · 탭)인지 본다.
///
/// 줄바꿈은 LF · CR, 그리고 한 글자로 묶이는 CRLF 다.
bool _isSpace(String grapheme) =>
    grapheme == ' ' ||
    grapheme == '\n' ||
    grapheme == '\r\n' ||
    grapheme == '\r' ||
    grapheme == '\t';

/// [codePoint] 가 아래 코드 포인트 범위 가운데 하나에 드는지 본다.
///
/// 감싸개가 묶지 않는 예외 경계의 범위는 이 목록 한 곳에서 정한다 — CJK
/// 문장부호 · 가나 · 한자 · 전각 기호의 범위를 담지만, 같은 범주라도 이 목록 밖
/// 코드 포인트는 예외가 아니다.
bool _isCjkNonHangul(int codePoint) =>
    (codePoint >= 0x3000 && codePoint <= 0x303F) ||
    (codePoint >= 0x3040 && codePoint <= 0x30FF) ||
    (codePoint >= 0x3400 && codePoint <= 0x4DBF) ||
    (codePoint >= 0x4E00 && codePoint <= 0x9FFF) ||
    (codePoint >= 0xF900 && codePoint <= 0xFAFF) ||
    (codePoint >= 0xFF01 && codePoint <= 0xFF9F) ||
    (codePoint >= 0x20000 && codePoint <= 0x3FFFF);

/// 맞닿은 두 글자 [before] · [after] 사이를 원래 줄바꿈 규칙에 맡길지 본다.
///
/// 둘 가운데 하나라도 [_isCjkNonHangul] 의 범위 안 코드 포인트를 담으면 참이다.
bool _isExceptionBoundary(String before, String after) {
  return before.runes.any(_isCjkNonHangul) || after.runes.any(_isCjkNonHangul);
}

/// [text] 의 글자(grapheme)를 차례로 [onGrapheme] 에 넘기고, 이음 문자를 넣을
/// 자리마다 그 글자 앞에서 [onJoiner] 를 부른다.
///
/// 공백으로 나뉜 덩어리에 한글 음절이 하나라도 있으면 그 덩어리 안 글자
/// 사이마다 이음 문자 자리를 둔다. 예외 경계와 한글이 없는 덩어리는 그대로다.
void _visitJoinedGraphemes(
  String text, {
  required void Function() onJoiner,
  required void Function(String grapheme) onGrapheme,
}) {
  final chunk = <String>[];

  void flushChunk() {
    final hasHangul = chunk.any(_hangulSyllable.hasMatch);
    for (var i = 0; i < chunk.length; i++) {
      if (hasHangul && i > 0 && !_isExceptionBoundary(chunk[i - 1], chunk[i])) {
        onJoiner();
      }
      onGrapheme(chunk[i]);
    }
    chunk.clear();
  }

  for (final grapheme in text.characters) {
    if (_isSpace(grapheme)) {
      flushChunk();
      onGrapheme(grapheme);
    } else {
      chunk.add(grapheme);
    }
  }
  flushChunk();
}

/// [text] 를 글자(grapheme) 조각 목록으로 나누고 이음 문자 조각을 끼운다.
List<String> _splitWithJoiners(String text) {
  final pieces = <String>[];
  _visitJoinedGraphemes(
    text,
    onJoiner: () => pieces.add(_wordJoiner),
    onGrapheme: pieces.add,
  );
  return pieces;
}

/// [text] 안에서 이음 문자를 넣을 UTF-16 위치(그 앞에 넣음)를 오름차순으로 돌려준다.
List<int> _joinerOffsets(String text) {
  final offsets = <int>[];
  var offset = 0;
  _visitJoinedGraphemes(
    text,
    onJoiner: () => offsets.add(offset),
    onGrapheme: (grapheme) => offset += grapheme.length,
  );
  return offsets;
}

/// 이음 문자 span 을 만든다 — 글자 간격만 0 이고 나머지 글꼴은 감싼 조각을 따른다.
TextSpan _buildJoinerSpan() {
  return TextSpan(
    text: _wordJoiner,
    // design-literal: 이음 문자에 부모 글자 간격이 더해지지 않게 0 으로 끊는다
    style: const TextStyle(letterSpacing: 0),
  );
}

/// [text] 를 이음 문자만 글자 간격 0 인 자식 span 으로 끼운 [TextSpan] 으로 만든다.
///
/// 나머지 글자는 스타일 없는 자식 span 이라 부모 스타일을 그대로 받는다.
TextSpan _buildJoinedSpan(String text) {
  final children = <InlineSpan>[];
  final buffer = StringBuffer();
  for (final piece in _splitWithJoiners(text)) {
    if (piece == _wordJoiner) {
      if (buffer.isNotEmpty) {
        children.add(TextSpan(text: buffer.toString()));
        buffer.clear();
      }
      children.add(_buildJoinerSpan());
    } else {
      buffer.write(piece);
    }
  }
  if (buffer.isNotEmpty) {
    children.add(TextSpan(text: buffer.toString()));
  }
  return TextSpan(children: children);
}

/// 조각 [span] 하나가 처리하지 않는 조각이면 그 항목 이름을, 처리하는 조각이면
/// null 을 돌려준다(자식은 보지 않는다).
///
/// 처리하는 조각은 정확히 [TextSpan] 이고 `text` · `style` · `children` 말고는
/// 기본값인 조각이다. 정확히 [TextSpan] 이 아니면 `'runtimeType'` 이다. 처리하는
/// 조각의 규칙은 이 함수 한 곳에서 정한다.
String? _unsupportedFieldOf(InlineSpan span) {
  if (span.runtimeType != TextSpan) {
    return 'runtimeType';
  }
  return switch (span) {
    TextSpan(recognizer: != null) => 'recognizer',
    TextSpan(mouseCursor: final cursor) when cursor != MouseCursor.defer =>
      'mouseCursor',
    TextSpan(onEnter: != null) => 'onEnter',
    TextSpan(onExit: != null) => 'onExit',
    TextSpan(semanticsLabel: != null) => 'semanticsLabel',
    TextSpan(semanticsIdentifier: != null) => 'semanticsIdentifier',
    TextSpan(locale: != null) => 'locale',
    TextSpan(spellOut: != null) => 'spellOut',
    _ => null,
  };
}

/// [span] 나무의 조각이 모두 처리하는 조각인지 본다.
bool _isSupportedSpan(InlineSpan span) =>
    span is TextSpan &&
    _unsupportedFieldOf(span) == null &&
    (span.children?.every(_isSupportedSpan) ?? true);

/// [span] 나무에서 처리하지 않는 첫 조각을 찾아 설명을 돌려준다(없으면 null).
///
/// [path] 는 맨 위 조각에서 그 조각까지의 위치 표기다.
String? _describeUnsupportedSpan(InlineSpan span, [String path = 'textSpan']) {
  final field = _unsupportedFieldOf(span);
  if (field == 'runtimeType') {
    return '$path 이 ${span.runtimeType} 이다';
  }
  if (field != null) {
    return '$path 의 $field 가 기본값이 아니다';
  }
  final children = span is TextSpan ? span.children : null;
  if (children == null) {
    return null;
  }
  for (var i = 0; i < children.length; i++) {
    final reason = _describeUnsupportedSpan(children[i], '$path.children[$i]');
    if (reason != null) {
      return reason;
    }
  }
  return null;
}

/// 처리하지 않는 조각이 있으면 개발 · 시험 중 멈추게 하는 [FlutterError] 를 던진다.
bool _debugAssertSupportedSpan(TextSpan textSpan) {
  final reason = _describeUnsupportedSpan(textSpan);
  if (reason != null) {
    throw FlutterError.fromParts(<DiagnosticsNode>[
      ErrorSummary('KeepHangulWordsText.rich 가 처리하지 않는 조각이 있다.'),
      ErrorDescription(reason),
      ErrorHint(
        '조각에는 글자 · style · children 만 둔다. 탭 링크 · 위젯 조각 · 조각별 '
        '낭독 문구가 있는 글은 Text.rich 로 그린다.',
      ),
    ]);
  }
  return true;
}

/// [textSpan] 나무 구조를 그대로 두고 각 조각 `text` 만 글자 조각과 이음 문자
/// span 으로 나눈 새 나무를 만든다.
///
/// [plain] 은 `textSpan.toPlainText()` 다. 이음 문자 자리는 [plain] 전체로
/// 정하고, 조각 경계에 걸린 자리는 앞 조각 끝에 둔다.
TextSpan _buildJoinedRichSpan(TextSpan textSpan, String plain) {
  final offsets = _joinerOffsets(plain).toSet();
  var offset = 0;

  List<InlineSpan> splitText(String text) {
    final start = offset;
    final end = start + text.length;
    final parts = <InlineSpan>[];
    var cursor = start;
    for (var b = start + 1; b < end; b++) {
      if (offsets.contains(b)) {
        parts
          ..add(TextSpan(text: text.substring(cursor - start, b - start)))
          ..add(_buildJoinerSpan());
        cursor = b;
      }
    }
    parts.add(TextSpan(text: text.substring(cursor - start)));
    if (offsets.contains(end)) {
      parts.add(_buildJoinerSpan());
    }
    offset = end;
    return parts;
  }

  TextSpan rebuild(TextSpan span) {
    final text = span.text;
    return TextSpan(
      style: span.style,
      children: <InlineSpan>[
        if (text != null && text.isNotEmpty) ...splitText(text),
        for (final child in span.children ?? const <InlineSpan>[])
          rebuild(child as TextSpan),
      ],
    );
  }

  return rebuild(textSpan);
}

/// 한국어 문구가 낱말(어절) 가운데서 줄바뀌지 않게 그리는 [Text].
///
/// 여러 줄로 감길 수 있는 한국어 문구에 [Text] 대신 쓴다. 공백으로 나뉜
/// 덩어리에 한글 음절이 있으면 그 덩어리를 한 단위로 묶어, 줄이 모자랄 때
/// 덩어리째 다음 줄로 넘긴다. 덩어리가 한 줄보다 넓으면 그 안에서 줄을 바꾼다.
/// 이때 줄을 바꾸는 자리는 부호를 가리지 않아 닫는 부호(「?」 · 「)」 등)가
/// 줄 맨 앞에, 여는 괄호가 줄 끝에 올 수 있고, [Text] 로 그리면 이 꼴이
/// 없다. 덩어리가 한 줄보다 넓을 때만 생기며, 아주 큰 글자나 대화상자 제목
/// 같은 좁은 자리에서 그렇게 된다.
///
/// 이 파일의 `_isCjkNonHangul` 범위 목록에 든 글자(CJK 문장부호 · 가나 · 한자 ·
/// 전각 기호 가운데 일부)와 맞닿은 경계는 묶지 않고 원래 줄바꿈 규칙을 그대로
/// 따른다 — 일본어 문장 안의 한글 이름도 일본어 쪽 경계는 그대로다. 같은 범주라도
/// 목록 밖 글자는 다른 글자처럼 덩어리 안에서 묶인다.
///
/// 원문 [data] 는 바꾸지 않는다. 묶는 표시는 그릴 때만 더하므로 저장 · 비교 ·
/// 낭독에는 원문을 쓴다. 낭독 문구는 [semanticsLabel] 을 주지 않으면 원문이다.
///
/// `SelectionArea` 로 감싸 복사하면 묶는 표시(이음 문자)가 함께 복사된다 —
/// 복사할 문구는 감싸개 대신 [Text] 로 그린다.
///
/// [data] 에 한글 음절이 없으면 같은 인자로 만든 [Text] 를 그대로 돌려준다.
///
/// 글 일부만 글꼴이 다른 문구는 [KeepHangulWordsText.rich] 로 그린다. rich 판은
/// 평문에 한글 음절이 없거나 처리하지 않는 조각이 있으면 받은 조각 그대로의
/// [Text.rich] 를 돌려준다.
class KeepHangulWordsText extends StatelessWidget {
  /// [data] 를 낱말 단위로 줄바꿈하는 [KeepHangulWordsText] 를 만든다.
  const KeepHangulWordsText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
    this.semanticsLabel,
    this.textScaler,
  }) : textSpan = null;

  /// [textSpan] 조각마다 글꼴을 그대로 두고 낱말 단위로 줄바꿈하는
  /// [KeepHangulWordsText] 를 만든다.
  ///
  /// 조각에는 글자 · style · children 만 둔다. 처리하지 않는 조각(위젯 조각 ·
  /// 탭 인식기 · 조각별 낭독 문구 등)이 있으면 개발 · 시험 중에는 생성 때
  /// [FlutterError] 로 멈추고, 출시 빌드에서는 받은 조각 그대로 [Text.rich] 로
  /// 그린다.
  KeepHangulWordsText.rich(
    TextSpan this.textSpan, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
    this.semanticsLabel,
    this.textScaler,
  }) : assert(_debugAssertSupportedSpan(textSpan)),
       data = textSpan.toPlainText();

  /// 표시할 원문. rich 판이면 [textSpan] 의 평문이다.
  final String data;

  /// rich 판의 조각 나무. 기본 생성자로 만들면 null 이다.
  final TextSpan? textSpan;

  /// 글자 스타일. [Text.style] 과 같다.
  final TextStyle? style;

  /// 가로 정렬. [Text.textAlign] 과 같다.
  final TextAlign? textAlign;

  /// 줄 끝에서 감을지. [Text.softWrap] 과 같다.
  final bool? softWrap;

  /// 넘친 글자를 어떻게 보일지. [Text.overflow] 와 같다.
  final TextOverflow? overflow;

  /// 최대 줄 수. [Text.maxLines] 와 같다.
  final int? maxLines;

  /// 낭독 문구. 주지 않으면 원문 [data] 를 읽는다.
  final String? semanticsLabel;

  /// 글자 배율. [Text.textScaler] 와 같다.
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) {
    final span = textSpan;
    if (span != null) {
      if (!_isSupportedSpan(span) || !_hangulSyllable.hasMatch(data)) {
        return Text.rich(
          span,
          style: style,
          textAlign: textAlign,
          softWrap: softWrap,
          overflow: overflow,
          maxLines: maxLines,
          semanticsLabel: semanticsLabel,
          textScaler: textScaler,
        );
      }
      return Text.rich(
        _buildJoinedRichSpan(span, data),
        style: style,
        textAlign: textAlign,
        softWrap: softWrap,
        overflow: overflow,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel ?? data,
        textScaler: textScaler,
      );
    }
    if (!_hangulSyllable.hasMatch(data)) {
      return Text(
        data,
        style: style,
        textAlign: textAlign,
        softWrap: softWrap,
        overflow: overflow,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        textScaler: textScaler,
      );
    }
    return Text.rich(
      _buildJoinedSpan(data),
      style: style,
      textAlign: textAlign,
      softWrap: softWrap,
      overflow: overflow,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel ?? data,
      textScaler: textScaler,
    );
  }
}
