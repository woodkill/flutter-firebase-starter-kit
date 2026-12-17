// 킷 판 약관 버전 자리를 보는 유지보수자 전용 시험 — adopter 가 사용자 파일의
// 약관 버전을 올리면 NUU-KIT-01 · 02 는 실패하는 것이 맞고, adopter 의 코드는
// `TermsNotifier.currentVersion` 을 읽을 수 있어 NUU-KIT-03 의 lib 가드도 킷
// 트리에만 맞는다. 그래서 유지보수자 트리에서만 돈다.
import 'dart:io';

import 'package:flutter_starter_kit/features/terms/presentation/app_terms_version.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/planning_docs.dart';
import '../../helpers/source_text.dart';

/// 사용자 파일 경로.
const _userFilePath = 'lib/features/terms/presentation/app_terms_version.dart';

/// notifier 소스 경로.
const _notifierPath = 'lib/features/terms/presentation/terms_notifier.dart';

/// 사용자 파일의 머리 줄.
const _headLine = '// 앱이 정하는 약관 버전 — 내 앱의 파일이다(킷 판은 1).';

/// 사용자 파일 안내 줄이 가리키는 사용 가이드 절 제목.
const _guideSectionTitle = '「약관을 고친 뒤 동의 다시 받기」';

/// `lib/` 아래 손으로 쓴 Dart 파일(생성 파일 제외)의 경로를 모두 돌려준다.
List<String> _handWrittenLibDartPaths() {
  final paths = <String>[];
  for (final FileSystemEntity entity in Directory(
    'lib',
  ).listSync(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    final String path = entity.path.replaceAll(r'\', '/');
    if (!path.endsWith('.dart') ||
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart')) {
      continue;
    }
    paths.add(path);
  }
  paths.sort();
  return paths;
}

/// `lib/` 의 손으로 쓴 Dart 파일마다 주석을 걷은 코드에서 [pattern] 이 맞는
/// 수를 세어, 1 이상인 파일만 경로 → 수로 돌려준다.
Map<String, int> _countInLib(String pattern) {
  final regExp = RegExp(pattern);
  final counts = <String, int>{};
  for (final String path in _handWrittenLibDartPaths()) {
    final String code = stripBlockComments(
      stripSlashComments(File(path).readAsStringSync()),
    );
    final int count = regExp.allMatches(code).length;
    if (count > 0) {
      counts[path] = count;
    }
  }
  return counts;
}

void main() {
  group(
    '약관 버전 자리 — 킷 판',
    () {
      test('NUU-KIT-01: 킷 판 약관 버전은 1 이다', () {
        expect(appTermsVersion, 1);
      });

      test('NUU-KIT-02: 사용자 파일은 머리 줄 · 문서 주석 · 상수 한 줄이고 '
          '안내 줄이 사용 가이드 절을 가리킨다', () {
        final List<String> lines = readTrackedFile(_userFilePath).split('\n');

        expect(lines.first, _headLine);
        expect(
          lines.where((String line) => line.trimLeft().startsWith('import ')),
          isEmpty,
        );
        expect(
          lines
              .where(
                (String line) =>
                    line.trim().isNotEmpty && !line.trimLeft().startsWith('//'),
              )
              .toList(),
          <String>['const int appTermsVersion = 1;'],
        );
        expect(
          lines
              .where(
                (String line) =>
                    line.contains('안내:') && line.contains(_guideSectionTitle),
              )
              .length,
          1,
        );
      });

      test('NUU-KIT-03: lib 에서 약관 버전을 직접 읽는 자리는 provider 정의 · '
          'currentVersion 정의뿐이다', () {
        expect(_countInLib(r'\bappTermsVersion\b'), <String, int>{
          _userFilePath: 1,
          _notifierPath: 1,
        }, reason: 'appTermsVersion 은 사용자 파일 정의와 currentVersion 정의에서만 쓴다');
        expect(_countInLib(r'TermsNotifier\.currentVersion\b'), <String, int>{
          _notifierPath: 1,
        }, reason: 'TermsNotifier.currentVersion 은 provider 정의에서만 읽는다');
      });
    },
    // adopter 가 바꾸는 사용자 파일 값 · adopter 코드가 읽을 수 있는 이름을 보는
    // 킷 시험이라 유지보수자 트리에서만 본다(skip 은 group 에 건다).
    skip: skipUnlessMaintainerTree(),
  );
}
