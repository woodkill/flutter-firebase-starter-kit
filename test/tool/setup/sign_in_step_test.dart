import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

import '../../../tool/setup/command_runner.dart';
import '../../../tool/setup/config_files.dart';
import '../../../tool/setup/confirm.dart';
import '../../../tool/setup/redactor.dart';
import '../../../tool/setup/rest_client.dart';
import '../../../tool/setup/step.dart';
import '../../../tool/setup/steps/dev_steps.dart';
import '../../../tool/setup/steps/sign_in_step.dart';
import '../../../tool/setup/steps/user_files_step.dart';
import '../../../tool/setup/terminal.dart';
import '../../../tool/setup/wizard.dart';
import 'fake_rest_client.dart';
import 'fakes.dart';

/// 테스트 프로젝트 ID.
const String projectId = 'p';

/// 로그인 설정 주소.
const String configUrl =
    'https://identitytoolkit.googleapis.com/admin/v2/projects/$projectId/config';

/// 이메일 · 비밀번호 · 익명을 함께 켜는 PATCH 주소.
const String patchUrl =
    '$configUrl?updateMask=signIn.email.enabled,'
    'signIn.email.passwordRequired,signIn.anonymous.enabled';

/// PATCH 본문.
const String patchBody =
    '{"signIn":{"email":{"enabled":true,"passwordRequired":true},'
    '"anonymous":{"enabled":true}}}';

/// 임시 auth 설정 파일 내용.
const String authConfigJson =
    '{"auth":{"providers":{"emailPassword":true,"anonymous":true}}}';

/// 초기화 실행 명령 키.
const String deployKey =
    'firebase deploy --only auth --config .setup/auth-config.json '
    '--project $projectId --non-interactive';

/// 초기화되지 않은 프로젝트의 GET 응답.
const RestResponse notInitialized = RestResponse(
  404,
  '{"error":{"code":404,"message":"CONFIGURATION_NOT_FOUND",'
  '"status":"NOT_FOUND"}}',
);

const CommandResult _ok = CommandResult(0, '', '');

/// 로그인 설정 GET 응답을 만든다.
///
/// [subtype] · [autodeleteAnonymousUsers] 가 null 이면 그 키를 응답에 싣지 않고,
/// 값이 있으면 실제 응답처럼 최상위 키로 싣는다.
RestResponse buildConfig({
  bool isEmailEnabled = true,
  bool isPasswordRequired = true,
  bool isAnonymousEnabled = true,
  String? subtype,
  Object? autodeleteAnonymousUsers,
}) => RestResponse(
  200,
  jsonEncode(<String, Object?>{
    'name': 'projects/$projectId/config',
    'signIn': <String, Object?>{
      'email': <String, Object?>{
        'enabled': isEmailEnabled,
        'passwordRequired': isPasswordRequired,
      },
      'anonymous': <String, Object?>{'enabled': isAnonymousEnabled},
    },
    'subtype': ?subtype,
    'autodeleteAnonymousUsers': ?autodeleteAnonymousUsers,
  }),
);

/// [terminal] 출력에서 [prefix] 로 시작하는 줄을 중복 없이 모은다.
Set<String> collectLines(ScriptedTerminal terminal, String prefix) => terminal
    .output
    .toString()
    .split('\n')
    .where((String line) => line.startsWith(prefix))
    .toSet();

/// 이미 끝난 앞 단계 — 로그인 수단 단계의 의존 단계를 대신한다.
final class _FinishedStep implements Step {
  _FinishedStep(this.id, this.title);

  @override
  final String id;

  @override
  final String title;

  @override
  List<String> get dependsOn => const <String>[];

  @override
  bool get isCostlyOrIrreversible => false;

  @override
  Future<CheckResult> check(WizardContext context) async => const Done('준비됨');

  @override
  List<String> plannedCommandLines(WizardContext context) => const <String>[];

  @override
  Future<StepOutcome> apply(WizardContext context) async => const Applied();
}

/// 가짜 실행기에 넘기면서, 초기화 명령이 실행되는 순간의 임시 설정 파일 내용을
/// 기록하는 실행기.
final class _DeploySnapshotRunner implements CommandRunner {
  _DeploySnapshotRunner(this.inner, this.authConfig);

  /// 결과를 돌려주는 가짜 실행기.
  final FakeCommandRunner inner;

  /// 임시 설정 파일.
  final File authConfig;

  /// 초기화 명령 시점의 파일 내용(없으면 null) — 실행 순서대로.
  final List<String?> snapshots = <String?>[];

  @override
  Future<CommandResult> capture(Command command) => inner.capture(command);

  @override
  Future<int> interactive(Command command) => inner.interactive(command);

  @override
  Future<CommandResult> stream(Command command) {
    if (FakeCommandRunner.buildKey(command) == deployKey) {
      snapshots.add(
        authConfig.existsSync() ? authConfig.readAsStringSync() : null,
      );
    }
    return inner.stream(command);
  }
}

/// [method] · [url] 응답 큐를 [responses] 순서로 등록한다.
void registerResponses(
  FakeRestClient rest,
  String method,
  String url,
  List<RestResponse> responses,
) {
  for (final response in responses) {
    rest.on(method, url, response);
  }
}

void main() {
  late Directory tempDir;
  late String root;
  late File authConfig;
  late File firebaseJson;
  late List<int> firebaseJsonBefore;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('sign_in_step_test_');
    root = tempDir.path;
    final config = File('$root/${UserFilesStep.jsonUserPath}')
      ..parent.createSync(recursive: true);
    File(UserFilesStep.jsonExamplePath).copySync(config.path);
    replaceJsonString(config.path, 'firebaseProjectId', projectId);
    firebaseJson = File('firebase.json').copySync('$root/firebase.json');
    firebaseJsonBefore = firebaseJson.readAsBytesSync();
    authConfig = File('$root/${SignInStep.authConfigPath}');
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  /// API(끝남) · 로그인 수단 단계로 위저드를 돌린다.
  Future<int> runSignInStep(
    CommandRunner runner,
    FakeRestClient rest,
    ScriptedTerminal terminal, {
    SignInStep? step,
  }) {
    final redactor = Redactor();
    final log = MemoryLogSink(redactor);
    final context = WizardContext(
      projectRoot: root,
      runner: runner,
      terminal: RedactingTerminal(terminal, redactor, log),
      redactor: redactor,
      log: log,
      rest: rest,
      random: Random(fixedTestRandomSeed),
      now: () => fixedTestNow,
    );
    return runWizard(context, <Step>[
      _FinishedStep('apis', '필요한 Google Cloud API'),
      step ?? SignInStep(),
    ]);
  }

  /// PATCH 요청만 모은다.
  List<RestRequest> listPatches(FakeRestClient rest) => rest.requests
      .where((RestRequest request) => request.method == 'PATCH')
      .toList();

  test(
    'T-19-SIGNIN-01 이메일 · 비밀번호 · 익명이 모두 켜져 있으면 ✓ · PATCH 0 · 초기화 0',
    () async {
      final rest = FakeRestClient()..on('GET', configUrl, buildConfig());
      final runner = FakeCommandRunner();
      final terminal = ScriptedTerminal(const <String?>[]);

      final int code = await runSignInStep(runner, rest, terminal);

      expect(code, wizardExitDone);
      expect(
        terminal.output.toString(),
        contains('  ✓ ${SignInStep.stepTitle} — '),
      );
      expect(terminal.asks, isEmpty);
      expect(listPatches(rest), isEmpty);
      expect(runner.countMode(RunMode.stream), 0);
      expect(rest.requests.first.quotaProject, projectId);
    },
  );

  test(
    'T-19-SIGNIN-02 익명만 꺼져 있으면 사유에 익명 · y 뒤 updateMask PATCH 1회 · 재검사 ✓',
    () async {
      expect(Uri.parse(patchUrl).toString(), patchUrl);
      final rest = FakeRestClient()..on('PATCH', patchUrl, buildConfig());
      registerResponses(rest, 'GET', configUrl, <RestResponse>[
        buildConfig(isAnonymousEnabled: false),
        buildConfig(isAnonymousEnabled: false),
        buildConfig(),
      ]);
      final runner = FakeCommandRunner();
      final terminal = ScriptedTerminal(const <String?>['y']);

      final int code = await runSignInStep(runner, rest, terminal);

      final output = terminal.output.toString();
      final String checklistLine = output
          .split('\n')
          .firstWhere(
            (String line) => line.startsWith('  ✗ ${SignInStep.stepTitle}'),
          );
      expect(code, wizardExitDone);
      final String reason = checklistLine.split(' — ').last;
      expect(reason, contains('익명'));
      expect(reason, isNot(contains('이메일')));
      final List<RestRequest> patches = listPatches(rest);
      expect(patches, hasLength(1));
      expect(patches.single.url.toString(), patchUrl);
      expect(patches.single.body, patchBody);
      expect(patches.single.quotaProject, projectId);
      expect(output, contains('curl -s -X PATCH "$patchUrl"'));
      expect(runner.countMode(RunMode.stream), 0);
      expect(output, contains('  ✓ ${SignInStep.stepTitle} — '));
      expect(output.split('\n'), isNot(contains('    $costlyStepNotice')));
    },
  );

  test(
    'T-19-SIGNIN-03 404 CONFIGURATION_NOT_FOUND 면 Web 앱 안내 뒤 임시 설정으로 초기화하고 파일을 지운 다음 재검사 ✓',
    () async {
      final rest = FakeRestClient();
      registerResponses(rest, 'GET', configUrl, <RestResponse>[
        notInitialized,
        notInitialized,
        buildConfig(
          subtype: 'IDENTITY_PLATFORM',
          autodeleteAnonymousUsers: true,
        ),
      ]);
      final runner = _DeploySnapshotRunner(
        FakeCommandRunner()..on(deployKey, _ok),
        authConfig,
      );
      final terminal = ScriptedTerminal(const <String?>['y', 'y']);

      final int code = await runSignInStep(runner, rest, terminal);

      final output = terminal.output.toString();
      expect(code, wizardExitDone);
      expect(output, contains('초기화되지 않았습니다'));
      expect(
        SignInStep.defaultWebAppNotice,
        '프로젝트에 Web 앱이 없으면 Firebase CLI 가 「Default Web App」 을 하나 만듭니다.',
      );
      final int noticeAt = output.indexOf(SignInStep.defaultWebAppNotice);
      final int deployAt = output.indexOf('\$ $deployKey');
      expect(noticeAt, greaterThanOrEqualTo(0));
      expect(deployAt, greaterThan(noticeAt));
      expect(runner.inner.countCalls(RunMode.stream, deployKey), 1);
      expect(runner.snapshots, <String?>[authConfigJson]);
      expect(SignInStep.authConfigContent, authConfigJson);
      expect(authConfig.existsSync(), isFalse);
      expect(listPatches(rest), isEmpty);
      // 초기화 뒤 재검사의 ✓ 줄이 응답의 등급 · 익명 자동 정리를 보인다.
      expect(collectLines(terminal, '  ✓ ${SignInStep.stepTitle} — '), <String>{
        '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Identity Platform · 익명 자동 정리 켜짐',
      });
      expect(terminal.asks, <String>[
        stepConfirmQuestion,
        summaryConfirmQuestion,
      ]);
      // 확인 표 뒤에 임시 파일을 썼으므로 그 디렉터리가 남는다(T-19-SIGNIN-10 의 양성 대조).
      expect(authConfig.parent.existsSync(), isTrue);
    },
  );

  test('T-19-SIGNIN-04 초기화 명령이 실패해도 원문을 보이고 임시 파일을 지운다', () async {
    const deployError = 'Error: Failed to provision Firebase app.\n';
    final rest = FakeRestClient()..on('GET', configUrl, notInitialized);
    final runner = _DeploySnapshotRunner(
      FakeCommandRunner()
        ..on(deployKey, const CommandResult(1, '', deployError)),
      authConfig,
    );
    final terminal = ScriptedTerminal(const <String?>['y', 'y']);

    final int code = await runSignInStep(runner, rest, terminal);

    final output = terminal.output.toString();
    expect(code, wizardExitStopped);
    expect(output, contains('  실패 — '));
    expect(output, contains(deployError));
    expect(runner.snapshots, <String?>[authConfigJson]);
    expect(authConfig.existsSync(), isFalse);
    expect(File('${authConfig.path}.setup-tmp').existsSync(), isFalse);
  });

  test('T-19-SIGNIN-05 초기화 뒤 익명이 꺼져 있으면 PATCH 1회로 마무리한다', () async {
    final rest = FakeRestClient()..on('PATCH', patchUrl, buildConfig());
    registerResponses(rest, 'GET', configUrl, <RestResponse>[
      notInitialized,
      notInitialized,
      buildConfig(isAnonymousEnabled: false),
      buildConfig(),
    ]);
    final runner = _DeploySnapshotRunner(
      FakeCommandRunner()..on(deployKey, _ok),
      authConfig,
    );
    final terminal = ScriptedTerminal(const <String?>['y', 'y']);

    final int code = await runSignInStep(runner, rest, terminal);

    expect(code, wizardExitDone);
    expect(runner.inner.countCalls(RunMode.stream, deployKey), 1);
    expect(rest.countRequests('PATCH', patchUrl), 1);
    expect(listPatches(rest).single.body, patchBody);
    expect(authConfig.existsSync(), isFalse);
    expect(
      terminal.output.toString(),
      contains('  ✓ ${SignInStep.stepTitle} — '),
    );
  });

  test('T-19-SIGNIN-06 GET 이 403 이면 사유 HTTP 403 · y 뒤 실패 · 초기화 경로 0', () async {
    const denied =
        '{"error":{"code":403,"message":"The caller does not have permission","status":"PERMISSION_DENIED"}}';
    final rest = FakeRestClient()
      ..on('GET', configUrl, const RestResponse(403, denied));
    final runner = FakeCommandRunner();
    final terminal = ScriptedTerminal(const <String?>['y']);

    final int code = await runSignInStep(runner, rest, terminal);

    final output = terminal.output.toString();
    expect(code, wizardExitStopped);
    expect(output, contains('  ✗ ${SignInStep.stepTitle} — '));
    expect(output, contains('HTTP 403'));
    expect(output, contains('  실패 — '));
    expect(output, contains(denied));
    expect(output, isNot(contains(SignInStep.defaultWebAppNotice)));
    expect(output, isNot(contains(SignInStep.upgradeNotice)));
    expect(output.split('\n'), isNot(contains('    $costlyStepNotice')));
    expect(runner.countMode(RunMode.stream), 0);
    expect(listPatches(rest), isEmpty);
    expect(authConfig.existsSync(), isFalse);
  });

  test(
    'T-19-SIGNIN-07 어느 경로에서도 로그인 설정 주소 밖 요청 0 · 초기화 API 요청 0 · firebase.json 바이트 불변',
    () async {
      final allRequests = <RestRequest>[];

      // 켜기 경로.
      final patchRest = FakeRestClient()..on('PATCH', patchUrl, buildConfig());
      registerResponses(patchRest, 'GET', configUrl, <RestResponse>[
        buildConfig(isEmailEnabled: false, isAnonymousEnabled: false),
        buildConfig(isEmailEnabled: false, isAnonymousEnabled: false),
        buildConfig(),
      ]);
      await runSignInStep(
        FakeCommandRunner(),
        patchRest,
        ScriptedTerminal(const <String?>['y']),
      );
      allRequests.addAll(patchRest.requests);

      // 초기화 경로(성공 · 실패).
      for (final deployResult in <CommandResult>[
        _ok,
        const CommandResult(1, '', 'Error: deploy failed\n'),
      ]) {
        final initRest = FakeRestClient();
        registerResponses(initRest, 'GET', configUrl, <RestResponse>[
          notInitialized,
          notInitialized,
          buildConfig(),
        ]);
        await runSignInStep(
          FakeCommandRunner()..on(deployKey, deployResult),
          initRest,
          ScriptedTerminal(const <String?>['y', 'y']),
        );
        allRequests.addAll(initRest.requests);
      }

      expect(allRequests, isNotEmpty);
      for (final request in allRequests) {
        final url = request.url.toString();
        expect(url, startsWith(configUrl));
        expect(url, isNot(contains('initializeAuth')));
        expect(url, isNot(contains('identityPlatform')));
      }
      expect(firebaseJson.readAsBytesSync(), firebaseJsonBefore);
      expect(authConfig.existsSync(), isFalse);
      expect(File(SignInStep.authConfigPath).existsSync(), isFalse);
    },
  );

  test(
    'T-19-SIGNIN-08 초기화 계획 줄 맨 앞에 업그레이드 안내 · 그 뒤 Web 앱 안내 · 명령 · 확인 표 안내 · 확인 표',
    () async {
      final rest = FakeRestClient();
      registerResponses(rest, 'GET', configUrl, <RestResponse>[
        notInitialized,
        notInitialized,
        buildConfig(),
      ]);
      final runner = _DeploySnapshotRunner(
        FakeCommandRunner()..on(deployKey, _ok),
        authConfig,
      );
      final terminal = ScriptedTerminal(const <String?>['y', 'y']);

      final int code = await runSignInStep(runner, rest, terminal);

      expect(code, wizardExitDone);
      expect(
        SignInStep.upgradeNotice,
        '이 초기화에서 Firebase 가 프로젝트를 Identity Platform 으로 업그레이드하고 익명 계정 자동 정리를 켭니다',
      );
      final List<String> lines = terminal.output.toString().split('\n');
      final int upgradeAt = lines.indexOf('    (${SignInStep.upgradeNotice})');
      final int webAppAt = lines.indexOf(
        '    (${SignInStep.defaultWebAppNotice})',
      );
      final int deployAt = lines.indexOf('  \$ $deployKey');
      final int costlyAt = lines.indexOf('    $costlyStepNotice');
      final int titleAt = lines.indexOf('── ${SignInStep.confirmTitle} ──');
      expect(upgradeAt, greaterThanOrEqualTo(0));
      expect(webAppAt, upgradeAt + 1);
      expect(deployAt, greaterThan(webAppAt));
      expect(costlyAt, greaterThan(deployAt));
      expect(titleAt, greaterThan(costlyAt));
    },
  );

  test(
    'T-19-SIGNIN-09 확인 표는 제목 · 행 셋 · 경고 셋을 순서대로 보이고 단계 질문 뒤에 한 번 더 묻는다',
    () async {
      final rest = FakeRestClient();
      registerResponses(rest, 'GET', configUrl, <RestResponse>[
        notInitialized,
        notInitialized,
        buildConfig(),
      ]);
      final runner = _DeploySnapshotRunner(
        FakeCommandRunner()..on(deployKey, _ok),
        authConfig,
      );
      final terminal = ScriptedTerminal(const <String?>['y', 'y']);

      final int code = await runSignInStep(runner, rest, terminal);

      expect(code, wizardExitDone);
      expect(SignInStep.confirmTitle, '로그인 설정 초기화 — 확인');
      expect(SignInStep.projectIdRowLabel, '프로젝트 ID');
      expect(SignInStep.tierRowLabel, '인증 등급');
      expect(SignInStep.tierRowValue, 'Identity Platform 으로 업그레이드');
      expect(SignInStep.autodeleteRowLabel, '익명 계정 자동 정리');
      expect(SignInStep.autodeleteRowValue, '켜짐 — 만든 지 30일 지난 익명 계정을 지웁니다');
      expect(
        SignInStep.serverDependentWarning,
        'Firebase 서버가 하는 일이라 달라질 수 있습니다 — 끝난 뒤 점검표에 실제 상태가 보입니다',
      );
      expect(
        SignInStep.pricingWarning,
        '업그레이드하면 요금 체계가 바뀝니다 — Blaze 요금제는 월 활성 사용자 50,000명을 넘는 사용량부터 요금을 냅니다',
      );
      expect(
        SignInStep.cleanupGuideWarning,
        '자동 정리를 끄는 법 · 되돌릴 수 있는지는 docs/guide.md 「익명 계정 정리」 에 있습니다',
      );
      expect(SignInStep.anonymousCleanupDocRef.file, 'docs/guide.md');
      expect(SignInStep.anonymousCleanupDocRef.heading, '### 익명 계정 정리');

      final List<String> lines = terminal.output.toString().split('\n');
      final int titleAt = lines.indexOf('── ${SignInStep.confirmTitle} ──');
      expect(titleAt, greaterThanOrEqualTo(0));
      final rows = <(String, String)>[
        (SignInStep.projectIdRowLabel, projectId),
        (SignInStep.tierRowLabel, SignInStep.tierRowValue),
        (SignInStep.autodeleteRowLabel, SignInStep.autodeleteRowValue),
      ];
      for (var i = 0; i < rows.length; i++) {
        final (String label, String value) = rows[i];
        expect(
          lines[titleAt + 1 + i],
          matches(
            RegExp('^  ${RegExp.escape(label)} {2,}${RegExp.escape(value)}\$'),
          ),
        );
      }
      expect(lines.sublist(titleAt + 4, titleAt + 7), <String>[
        '  ! ${SignInStep.serverDependentWarning}',
        '  ! ${SignInStep.pricingWarning}',
        '  ! ${SignInStep.cleanupGuideWarning}',
      ]);
      expect(terminal.asks, <String>[
        stepConfirmQuestion,
        summaryConfirmQuestion,
      ]);
    },
  );

  test('T-19-SIGNIN-10 확인 표에서 N 이면 임시 파일 · 초기화 명령 · PATCH 없이 멈춘다', () async {
    final rest = FakeRestClient()..on('PATCH', patchUrl, buildConfig());
    registerResponses(rest, 'GET', configUrl, <RestResponse>[
      notInitialized,
      notInitialized,
      buildConfig(),
    ]);
    final runner = _DeploySnapshotRunner(
      FakeCommandRunner()..on(deployKey, _ok),
      authConfig,
    );
    final terminal = ScriptedTerminal(const <String?>['y', 'n']);

    final int code = await runSignInStep(runner, rest, terminal);

    final output = terminal.output.toString();
    final List<String> lines = output.split('\n');
    expect(code, wizardExitStopped);
    expect(lines, contains('── ${SignInStep.confirmTitle} ──'));
    expect(lines, contains(stopLine));
    expect(authConfig.parent.existsSync(), isFalse);
    expect(authConfig.existsSync(), isFalse);
    expect(runner.inner.countCalls(RunMode.stream, deployKey), 0);
    expect(runner.snapshots, isEmpty);
    expect(listPatches(rest), isEmpty);
    expect(rest.countRequests('GET', configUrl), 2);
    expect(output, isNot(contains('  실패 — ')));
    expect(
      lines.where(
        (String line) => line.startsWith('  ✓ ${SignInStep.stepTitle} — '),
      ),
      isEmpty,
    );
  });

  group('T-19-SIGNIN-11 isCostlyOrIrreversible 은 초기화 판정에서만 true 다', () {
    const denied =
        '{"error":{"code":403,"message":"The caller does not have permission","status":"PERMISSION_DENIED"}}';
    final cases =
        <({String name, List<RestResponse> gets, bool isCostly, String probe})>[
          (
            name: 'initialize',
            gets: <RestResponse>[notInitialized],
            isCostly: true,
            probe: '초기화되지 않았습니다',
          ),
          (
            name: 'done',
            gets: <RestResponse>[buildConfig()],
            isCostly: false,
            probe: '  ✓ ${SignInStep.stepTitle} — ',
          ),
          (
            name: 'enable',
            gets: <RestResponse>[buildConfig(isAnonymousEnabled: false)],
            isCostly: false,
            probe: '꺼진 로그인 수단:',
          ),
          (
            name: 'requestFailed',
            gets: <RestResponse>[const RestResponse(403, denied)],
            isCostly: false,
            probe: 'HTTP 403',
          ),
          (
            name: 'unreadable',
            gets: <RestResponse>[],
            isCostly: false,
            probe: '프로젝트 ID 를 읽지 못했습니다',
          ),
        ];
    for (final c in cases) {
      test('${c.name} → ${c.isCostly}', () async {
        if (c.name == 'unreadable') {
          File('$root/${UserFilesStep.jsonUserPath}').deleteSync();
        }
        final rest = FakeRestClient();
        registerResponses(rest, 'GET', configUrl, c.gets);
        final step = SignInStep();
        final terminal = ScriptedTerminal(const <String?>['n']);

        await runSignInStep(FakeCommandRunner(), rest, terminal, step: step);

        final output = terminal.output.toString();
        expect(output, contains(c.probe));
        expect(step.isCostlyOrIrreversible, c.isCostly);
        expect(
          output.split('\n').contains('    $costlyStepNotice'),
          c.isCostly,
        );
      });
    }
  });

  group('T-19-SIGNIN-12 다 켜져 있으면 ✓ 줄 끝에 응답의 등급 · 익명 자동 정리를 보인다', () {
    test('바탕 · 등급 · 자동 정리 상수는 승인 문구와 같다', () {
      expect(SignInStep.doneSummary, '이메일/비밀번호 · 익명 로그인 켜짐');
      expect(SignInStep.identityPlatformSubtype, 'IDENTITY_PLATFORM');
      expect(SignInStep.firebaseAuthSubtype, 'FIREBASE_AUTH');
      expect(SignInStep.identityPlatformTierLabel, 'Identity Platform');
      expect(
        SignInStep.firebaseAuthTierLabel,
        'Firebase Authentication(업그레이드 안 됨)',
      );
      expect(SignInStep.autodeleteOnLabel, '익명 자동 정리 켜짐');
      expect(SignInStep.autodeleteOffLabel, '익명 자동 정리 꺼짐');
    });

    final cases = <({String name, String? subtype, Object? autodelete, String line})>[
      (
        name: 'IDENTITY_PLATFORM · true',
        subtype: 'IDENTITY_PLATFORM',
        autodelete: true,
        line:
            '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Identity Platform · 익명 자동 정리 켜짐',
      ),
      (
        name: 'IDENTITY_PLATFORM · false',
        subtype: 'IDENTITY_PLATFORM',
        autodelete: false,
        line:
            '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Identity Platform · 익명 자동 정리 꺼짐',
      ),
      (
        name: 'IDENTITY_PLATFORM · 키 없음',
        subtype: 'IDENTITY_PLATFORM',
        autodelete: null,
        line:
            '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Identity Platform · 익명 자동 정리 꺼짐',
      ),
      (
        name: 'IDENTITY_PLATFORM · 문자열',
        subtype: 'IDENTITY_PLATFORM',
        autodelete: 'true',
        line:
            '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Identity Platform · 익명 자동 정리 꺼짐',
      ),
      (
        name: 'FIREBASE_AUTH · true',
        subtype: 'FIREBASE_AUTH',
        autodelete: true,
        line:
            '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Firebase Authentication(업그레이드 안 됨)',
      ),
      (
        name: 'subtype 없음 · true',
        subtype: null,
        autodelete: true,
        line: '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐',
      ),
      (
        name: 'SUBTYPE_UNSPECIFIED · true',
        subtype: 'SUBTYPE_UNSPECIFIED',
        autodelete: true,
        line: '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐',
      ),
    ];
    for (final c in cases) {
      test(c.name, () async {
        final rest = FakeRestClient()
          ..on(
            'GET',
            configUrl,
            buildConfig(
              subtype: c.subtype,
              autodeleteAnonymousUsers: c.autodelete,
            ),
          );
        final terminal = ScriptedTerminal(const <String?>[]);

        final int code = await runSignInStep(
          FakeCommandRunner(),
          rest,
          terminal,
        );

        expect(code, wizardExitDone);
        expect(
          collectLines(terminal, '  ✓ ${SignInStep.stepTitle} — '),
          <String>{c.line},
        );
        expect(listPatches(rest), isEmpty);
      });
    }
  });

  test('T-19-SIGNIN-13 꺼진 수단 사유 줄에는 꼬리가 없고 PATCH 뒤 ✓ 줄에만 붙는다', () async {
    final rest = FakeRestClient()..on('PATCH', patchUrl, buildConfig());
    registerResponses(rest, 'GET', configUrl, <RestResponse>[
      buildConfig(
        isAnonymousEnabled: false,
        subtype: 'IDENTITY_PLATFORM',
        autodeleteAnonymousUsers: true,
      ),
      buildConfig(
        isAnonymousEnabled: false,
        subtype: 'IDENTITY_PLATFORM',
        autodeleteAnonymousUsers: true,
      ),
      buildConfig(subtype: 'IDENTITY_PLATFORM', autodeleteAnonymousUsers: true),
    ]);
    final terminal = ScriptedTerminal(const <String?>['y']);

    final int code = await runSignInStep(FakeCommandRunner(), rest, terminal);

    expect(code, wizardExitDone);
    expect(collectLines(terminal, '  ✗ ${SignInStep.stepTitle} — '), <String>{
      '  ✗ 로그인 수단 (이메일 · 익명) — 꺼진 로그인 수단: 익명',
    });
    final List<String> lines = terminal.output.toString().split('\n');
    final int headAt = lines.indexOf('▶ ${SignInStep.stepTitle}');
    expect(headAt, greaterThanOrEqualTo(0));
    expect(lines[headAt + 1], '  꺼진 로그인 수단: 익명');
    expect(rest.countRequests('PATCH', patchUrl), 1);
    expect(collectLines(terminal, '  ✓ ${SignInStep.stepTitle} — '), <String>{
      '  ✓ 로그인 수단 (이메일 · 익명) — 이메일/비밀번호 · 익명 로그인 켜짐 · Identity Platform · 익명 자동 정리 켜짐',
    });
  });

  test('buildDevSteps 는 기본 bucket 다음에 로그인 수단 단계를 둔다', () {
    final List<String> ids = buildDevSteps()
        .map((Step step) => step.id)
        .toList();

    expect(ids.indexOf('sign_in'), ids.indexOf('storage') + 1);
  });
}
