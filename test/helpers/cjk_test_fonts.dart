// 킷 시험의 바이트 비교에 쓰는 한국어 시험 글꼴 공용 헬퍼.
//
// 저장소의 시험 글꼴 파일(`assets/test_fonts/` Noto Sans CJK subset)만 올리고
// 앱 글꼴 · 테마 글꼴에 기대지 않는다. 그래서 앱 글꼴을 바꾸거나 뺀 저장소에서도
// 같은 결과가 나온다. 이 글꼴에는 이음 문자(U+2060) 글리프가 없지만, 같은 조각의
// `Text.rich` 와 줄 위치가 같은 조건에서 바이트가 달라진 칸이 실측에서 없었다.
//
// `loadCjkTestFonts` 는 `setUpAll` 에서 부른다.

import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 킷 시험이 바이트 비교에 쓰는 한국어 시험 글꼴 family 이름.
const String kCjkKrTestFontFamily = 'MockCjkKR';

/// 일본어 시험 글꼴 family 이름 — 대체 글꼴(`fontFamilyFallback`) 시험에 쓴다.
const String kCjkJpTestFontFamily = 'MockCjkJP';

/// [kCjkKrTestFontFamily] 글꼴 파일 경로(ASCII · 완성형 한글 전부).
const String _cjkKrTestFontPath =
    'assets/test_fonts/NotoSansCJKKR-Regular-Subset.otf';

/// [kCjkJpTestFontFamily] 글꼴 파일 경로.
const String _cjkJpTestFontPath =
    'assets/test_fonts/NotoSansCJKJP-Regular-Subset.otf';

/// 한국어 · 일본어 시험 글꼴을 [FontLoader] 에 올린다.
///
/// flutter_tester 는 pubspec `fonts:` 를 자동으로 올리지 않고 글꼴 대체도 하지
/// 않는다. 파일이 없으면 경로를 담은 [TestFailure] 를 던진다 — 조용히 상자
/// 글꼴로 떨어져 비교가 뜻을 잃는 일을 막는다.
Future<void> loadCjkTestFonts() async {
  await _loadTestFont(kCjkKrTestFontFamily, _cjkKrTestFontPath);
  await _loadTestFont(kCjkJpTestFontFamily, _cjkJpTestFontPath);
}

/// [path] 파일을 [family] 이름으로 올린다.
Future<void> _loadTestFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) {
    throw TestFailure(
      '$family 시험 글꼴 파일 부재 ($path) — 저장소의 assets/test_fonts 를 '
      '확인한다.',
    );
  }
  final bytes = await file.readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}

/// 바이트 비교 시험의 글자 스타일 — [kCjkKrTestFontFamily] 하나로만 그린다.
///
/// 기하는 Flutter Material 3 englishLike `bodyMedium` 과 같다(크기 14 · 굵기 400 ·
/// 글자 간격 0.25 · 줄 높이 1.43). `inherit: false` 라 `DefaultTextStyle` · 테마의
/// 글꼴 · 대체 글꼴이 섞이지 않는다.
const TextStyle kCjkKrTestTextStyle = TextStyle(
  inherit: false,
  fontFamily: kCjkKrTestFontFamily,
  fontSize: 14,
  fontWeight: FontWeight.w400,
  letterSpacing: 0.25,
  height: 1.43,
  textBaseline: TextBaseline.alphabetic,
  leadingDistribution: TextLeadingDistribution.even,
  color: Color(0xFF000000),
);
