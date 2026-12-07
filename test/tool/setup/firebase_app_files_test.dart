import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../../tool/setup/firebase_app_files.dart';
import '../../../tool/setup/flavor.dart';
import 'firebase_options_fixture.dart';

/// 저장소에 tracked 된 dev Dart 설정 자리표시 본문의 바이트 사본(저장소 상대 경로).
const String placeholderFixturePath =
    'test/tool/setup/fixtures/firebase_options_dev_placeholder.txt';

/// 생성본 커밋을 막는 커밋 훅(저장소 상대 경로).
const String preCommitHookPath = 'scripts/git-hooks/pre-commit';

/// 테스트 프로젝트 ID.
const String projectId = 'p';

/// 실행 시점에 조립한 가짜 API 키 — 소스에 완형을 두지 않는다.
final String fakeApiKey = 'AIza${'x' * 35}';

/// 저장소 상대 경로 [path] 의 git index(커밋 기준) 바이트를 그대로 돌려준다.
///
/// 작업 트리 대신 index 를 읽는 까닭: 설정 위저드는 그 flavor 의 설정 파일에 내
/// 프로젝트 값을 쓰고 skip-worktree 로 커밋에서 빼 두므로, 작업 트리를 읽으면
/// 자리표시 대신 실값을 읽는다. index 는 커밋 훅 가드가 보는 기준과 같다.
/// `:./` 는 [workingDirectory] 기준 경로라 저장소 하위 디렉터리에 놓인
/// 프로젝트도 맞게 읽는다.
///
/// git 을 쓸 수 없을 때만 작업 트리 파일을 읽는다 — git 실행 파일이 없거나
/// [workingDirectory] 가 git 작업 트리가 아닐 때다. git 작업 트리인데 index 에
/// 경로가 없으면 조용히 작업 트리로 넘어가지 않고 시험을 실패시킨다. git 저장소
/// 안에 놓인 git 아닌 사본은 상위 저장소의 작업 트리로 보이므로 실패로 알린다.
List<int> readIndexBytes(String path, {String workingDirectory = '.'}) {
  final ProcessResult probe;
  try {
    probe = Process.runSync('git', <String>[
      'rev-parse',
      '--is-inside-work-tree',
    ], workingDirectory: workingDirectory);
  } on ProcessException {
    return File('$workingDirectory/$path').readAsBytesSync();
  }
  final bool isWorkTree =
      probe.exitCode == 0 && (probe.stdout as String).trim() == 'true';
  if (!isWorkTree) {
    return File('$workingDirectory/$path').readAsBytesSync();
  }
  final ProcessResult shown = Process.runSync(
    'git',
    <String>['show', ':./$path'],
    workingDirectory: workingDirectory,
    stdoutEncoding: null,
    stderrEncoding: utf8,
  );
  if (shown.exitCode != 0) {
    final String detail = (shown.stderr as String).trim().split('\n').first;
    fail('git index 에서 $path 를 읽지 못했다($workingDirectory): $detail');
  }
  return shown.stdout as List<int>;
}

void main() {
  late Directory tempDir;
  late String root;

  /// 임시 저장소의 Dart 설정 파일 자리에 [content] 를 쓴다.
  void writeOptions(String content) {
    File('$root/${FirebaseAppFiles.optionsPath}')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  /// 공용 빌더로 생성본 모양 본문을 만든다.
  String buildGenerated() => buildGeneratedOptionsSource(
    projectId: projectId,
    apiKey: fakeApiKey,
    androidAppId: '1:000:android:fake',
    iosAppId: '1:000:ios:fake',
  );

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('firebase_app_files_test_');
    root = tempDir.path;
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  test('T-19-OPTS-01 저장소 자리표시 본문 사본은 자리표시로 본다 · 프로젝트 ID 없음', () {
    final String placeholder = File(placeholderFixturePath).readAsStringSync();
    // 빈 파일 · 엉뚱한 파일이 아님을 먼저 확인한다.
    expect(placeholder, contains('DefaultFirebaseOptions'));
    expect(placeholder, contains('UnsupportedError'));
    writeOptions(placeholder);

    final files = FirebaseAppFiles.read(root);

    expect(files.isOptionsPlaceholder, isTrue);
    expect(files.optionsProjectId, isNull);
  });

  test(
    'T-19-OPTS-02 생성본 모양(예외 throw 5곳)은 끝난 파일로 보고 프로젝트 ID 를 읽는다 · 파일 없음은 자리표시',
    () {
      expect(FirebaseAppFiles.read(root).isOptionsPlaceholder, isTrue);
      final String generated = buildGenerated();
      expect('throw UnsupportedError('.allMatches(generated), hasLength(5));
      writeOptions(generated);

      final files = FirebaseAppFiles.read(root);

      expect(files.isOptionsPlaceholder, isFalse);
      expect(files.optionsProjectId, projectId);
    },
  );

  test('T-19-OPTS-03 생성 마커 상수 = 커밋 훅의 MARKER 값 · 생성본 첫 줄이 그 값을 담는다', () {
    final List<String> markerLines = File(preCommitHookPath)
        .readAsLinesSync()
        .where((String line) => line.startsWith('MARKER='))
        .toList();
    expect(markerLines, hasLength(1));
    final RegExpMatch? match = RegExp(
      r"^MARKER='([^']+)'$",
    ).firstMatch(markerLines.single);
    expect(match, isNotNull);

    expect(match?.group(1), FirebaseAppFiles.optionsGeneratedMarker);
    expect(
      buildGenerated().split('\n').first,
      contains(FirebaseAppFiles.optionsGeneratedMarker),
    );
  });

  test(
    'T-20-STG-01: 저장소의 stg · prod 자리표시 설정 파일은 그 flavor 경로에서 읽혀 미등록(옵션 자리표시 · 프로젝트 불일치)으로 본다',
    () {
      for (final flavor in <Flavor>[Flavor.stg, Flavor.prod]) {
        final paths = FlavorPaths(flavor);
        // index(커밋 기준)의 자리표시 바이트를 쓴다 — 작업 트리가 위저드 실값이어도
        // 같다. 값을 소스에 박지 않는다.
        for (final path in <String>[
          paths.dartOptions,
          paths.iosPlist,
          paths.androidJson,
        ]) {
          File('$root/$path')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(readIndexBytes(path));
        }

        final files = FirebaseAppFiles.read(root, flavor: flavor);

        expect(files.isOptionsPlaceholder, isTrue, reason: flavor.name);
        expect(files.optionsProjectId, isNull, reason: flavor.name);
        // 자리표시 파일이 그 flavor 경로에서 읽혔다 — 비어 있지 않고 설정 프로젝트와 다르다.
        expect(files.iosProjectId, isNotNull, reason: flavor.name);
        expect(files.iosProjectId, isNot(projectId), reason: flavor.name);
        expect(files.androidProjectId, isNotNull, reason: flavor.name);
        expect(files.androidProjectId, isNot(projectId), reason: flavor.name);
        // stg 는 `.stg` 접미사 · prod 는 접미사 없음.
        expect(
          files.iosBundleId,
          flavor == Flavor.prod
              ? allOf(
                  isNot(endsWith(Flavor.dev.suffix)),
                  isNot(endsWith(Flavor.stg.suffix)),
                )
              : endsWith(flavor.suffix),
          reason: flavor.name,
        );
      }

      // dev 경로에는 아무 파일도 없다 — stg · prod 파일을 dev 로 읽지 않는다.
      final devFiles = FirebaseAppFiles.read(root);
      expect(devFiles.iosProjectId, isNull);
      expect(devFiles.androidProjectId, isNull);
    },
  );

  /// 임시 [root] 에서 전역 · 시스템 설정을 막고 git 을 돌려 rc 0 을 단언한다.
  void runGitChecked(List<String> args) {
    final ProcessResult result = Process.runSync(
      'git',
      args,
      workingDirectory: root,
      environment: <String, String>{
        'GIT_CONFIG_GLOBAL': '/dev/null',
        'GIT_CONFIG_NOSYSTEM': '1',
      },
    );
    expect(
      result.exitCode,
      0,
      reason: 'git ${args.join(' ')}: ${result.stderr}',
    );
  }

  test(
    'T-20-STG-15: git 저장소에서는 skip-worktree 로 작업 트리가 달라도 index 의 바이트를 그대로 읽는다',
    () {
      // UTF-8 이 아닌 바이트를 넣어 문자열 변환 없이 바이트 그대로인지 본다.
      const indexBytes = <int>[0xff, 0x00, 0x41, 0x0a];
      const workTreeBytes = <int>[0x59, 0x0a];
      runGitChecked(<String>['init', '-q']);
      File('$root/a/b.txt')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(indexBytes);
      runGitChecked(<String>['add', 'a/b.txt']);
      runGitChecked(<String>['update-index', '--skip-worktree', 'a/b.txt']);
      File('$root/a/b.txt').writeAsBytesSync(workTreeBytes);

      expect(readIndexBytes('a/b.txt', workingDirectory: root), indexBytes);
    },
  );

  test('T-20-STG-16: git 작업 트리가 아닌 디렉터리에서는 작업 트리 파일 바이트를 읽는다', () {
    final ProcessResult probe = Process.runSync('git', <String>[
      'rev-parse',
      '--is-inside-work-tree',
    ], workingDirectory: root);
    expect(probe.exitCode, isNot(0), reason: '임시 디렉터리가 git 저장소 안에 있다');
    const workTreeBytes = <int>[0x00, 0xfe, 0x5a];
    File('$root/z.bin').writeAsBytesSync(workTreeBytes);

    expect(readIndexBytes('z.bin', workingDirectory: root), workTreeBytes);
  });

  test('T-20-STG-17: git 저장소에서 index 에 없는 경로는 작업 트리로 넘어가지 않고 실패한다', () {
    runGitChecked(<String>['init', '-q']);
    File('$root/c.txt').writeAsStringSync('untracked\n');

    expect(
      () => readIndexBytes('c.txt', workingDirectory: root),
      throwsA(isA<TestFailure>()),
    );
  });
}
