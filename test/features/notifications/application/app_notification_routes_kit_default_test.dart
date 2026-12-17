// 킷 판 알림 허용 경로 자리를 보는 유지보수자 전용 시험 — adopter 가 사용자
// 파일에 경로를 더하면 TVY-KIT-01 · 02 는 실패하는 것이 맞고, adopter 의 코드는
// `appNotificationRoutes` 를 읽을 수 있어 TVY-KIT-03 의 lib 가드도 킷 트리에만
// 맞는다. 그래서 유지보수자 트리에서만 돈다.
import 'dart:io';

import 'package:flutter_starter_kit/features/notifications/application/app_notification_routes.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/planning_docs.dart';
import '../../../helpers/source_text.dart';

/// 사용자 파일 경로.
const _userFilePath =
    'lib/features/notifications/application/app_notification_routes.dart';

/// 킷 허용 목록 파일 경로.
const _kitFilePath =
    'lib/features/notifications/application/notification_route.dart';

/// 사용자 파일의 머리 줄.
const _headLine = '// 알림 탭으로 열 화면에 앱이 더하는 경로 — 내 앱의 파일이다(킷 판은 빈 목록).';

/// 사용자 파일 안내 줄이 가리키는 사용 가이드 절.
const _guideSection = '「홈 화면 바꾸기」 ④';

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
    '알림 허용 경로 자리 — 킷 판',
    () {
      test('TVY-KIT-01: 킷 판 사용자 목록은 비어 있다', () {
        expect(appNotificationRoutes, isEmpty);
      });

      test('TVY-KIT-02: 사용자 파일은 머리 줄 · 문서 주석 · 상수 한 줄이고 '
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
          <String>['const Set<String> appNotificationRoutes = <String>{};'],
        );
        expect(
          lines
              .where(
                (String line) =>
                    line.contains('안내:') && line.contains(_guideSection),
              )
              .length,
          1,
        );
      });

      test('TVY-KIT-03: lib 에서 사용자 목록을 읽는 자리는 정의 · 합치는 한 줄뿐이다', () {
        expect(_countInLib(r'\bappNotificationRoutes\b'), <String, int>{
          _userFilePath: 1,
          _kitFilePath: 1,
        }, reason: 'appNotificationRoutes 는 사용자 파일 정의와 킷 파일 합치는 줄에서만 쓴다');
      });
    },
    // adopter 가 바꾸는 사용자 파일 값 · adopter 코드가 읽을 수 있는 이름을 보는
    // 킷 시험이라 유지보수자 트리에서만 본다(skip 은 group 에 건다).
    skip: skipUnlessMaintainerTree(),
  );
}
