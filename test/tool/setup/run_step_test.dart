import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

import '../../../tool/setup/build_inputs.dart';
import '../../../tool/setup/command_runner.dart';
import '../../../tool/setup/config_files.dart';
import '../../../tool/setup/flavor.dart';
import '../../../tool/setup/providers/apple_key_input.dart';
import '../../../tool/setup/rebuild_markers.dart';
import '../../../tool/setup/redactor.dart';
import '../../../tool/setup/rest_client.dart';
import '../../../tool/setup/setup_entry.dart';
import '../../../tool/setup/step.dart';
import '../../../tool/setup/steps/apis_step.dart';
import '../../../tool/setup/steps/billing_step.dart';
import '../../../tool/setup/steps/dev_steps.dart';
import '../../../tool/setup/steps/flavor_steps.dart';
import '../../../tool/setup/steps/run_step.dart';
import '../../../tool/setup/steps/storage_step.dart';
import '../../../tool/setup/steps/user_files_step.dart';
import '../../../tool/setup/terminal.dart';
import '../../../tool/setup/wizard.dart';
import 'fake_rest_client.dart';
import 'fakes.dart';

/// 테스트 프로젝트 ID(가짜).
const String projectId = 'demo-p';

/// 가짜 iOS 시뮬레이터 id — UUID 모양(실제 시뮬레이터 UDID 와 같은 꼴).
const String simulatorId = '0A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D';

/// 가짜 Android 에뮬레이터 id.
const String androidEmulatorId = 'emulator-5554';

/// 가짜 iOS 실기기 id.
const String iosDeviceId = '00008140-0011223344556677';

/// 가짜 Android 실기기 id.
const String androidDeviceId = 'R5CX1234567';

/// 형식에 맞는 가짜 Apple Team ID(대문자 영숫자 10자).
const String fakeTeamId = 'TEAMID1234';

/// Team ID 를 정하는 함수가 묻기 전에 보이는 안내 줄의 조각.
const String teamIdPromptFragment = '의 DEVELOPMENT_TEAM 가 비어 있거나 형식에 맞지 않습니다';

/// [projectRoot] 아래 dev xcconfig 의 절대 경로를 만든다.
String buildTestXcconfigPath(String projectRoot) =>
    '$projectRoot/${UserFilesStep.xcconfigUserPath}';

/// [projectRoot] 아래 dev xcconfig 에 dev 예시 xcconfig 사본을 쓴다 — [teamId] 를
/// 주면 [developmentTeamVariable] 값으로 넣는다.
///
/// 예시 사본의 Team ID 는 비어 있다. 테스트 임시 디렉터리 아래에서만 부른다.
void writeTestXcconfig(String projectRoot, {String? teamId}) {
  final String path = buildTestXcconfigPath(projectRoot);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(
      File(const FlavorPaths(Flavor.dev).xcconfigExample).readAsStringSync(),
    );
  if (teamId != null) {
    replaceXcconfigValue(path, developmentTeamVariable, teamId);
  }
}

/// 화면이 Team ID 를 물은 횟수를 센다.
int countTeamIdAsks(ScriptedTerminal screen) => screen.asks
    .where((String question) => question == appleTeamIdQuestion)
    .length;

/// 가짜 iOS 실기기 항목.
Map<String, Object?> buildIosDevice() => buildDevice(
  name: 'Test iPhone',
  id: iosDeviceId,
  targetPlatform: 'ios',
  isEmulator: false,
);

/// 가짜 Android 실기기 항목.
Map<String, Object?> buildAndroidDevice() => buildDevice(
  name: 'Test Galaxy',
  id: androidDeviceId,
  targetPlatform: 'android-arm64',
  isEmulator: false,
);

/// 가짜 Android 에뮬레이터 항목.
Map<String, Object?> buildAndroidEmulator() => buildDevice(
  name: 'sdk gphone64 arm64',
  id: androidEmulatorId,
  targetPlatform: 'android-arm64',
  isEmulator: true,
);

/// [haystack] 에서 [needle] 이 나타나는 횟수를 센다.
int countText(String haystack, String needle) =>
    haystack.split(needle).length - 1;

/// 끝난 앞 단계 stub — 검사는 늘 끝남이다.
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

/// 할 일 앞 단계 stub — 처음 검사는 할 일이고, 실행하면 [onApply] 를 부른 뒤
/// [outcome] 을 돌려주고 끝남이 된다.
final class _WritingStep implements Step {
  _WritingStep(
    this.id,
    this.title, {
    required this.onApply,
    this.outcome = const Applied(),
  });

  @override
  final String id;

  @override
  final String title;

  /// 실행할 때 부르는 함수 — 빌드 입력 파일을 바꾼다.
  final void Function() onApply;

  /// 실행 결과.
  final StepOutcome outcome;

  /// 실행했으면 true.
  bool isApplied = false;

  @override
  List<String> get dependsOn => const <String>[];

  @override
  bool get isCostlyOrIrreversible => false;

  @override
  Future<CheckResult> check(WizardContext context) async =>
      isApplied ? const Done('바꿈') : const Todo('바꿀 것이 있습니다');

  @override
  List<String> plannedCommandLines(WizardContext context) => const <String>[];

  @override
  Future<StepOutcome> apply(WizardContext context) async {
    onApply();
    isApplied = true;
    return outcome;
  }
}

/// 시험 전용 가짜 비밀 문자열 — 화면 · 기록에 나오지 않아야 한다.
const String probeSecretMarker = 'p-시험용가짜비밀';

/// sha256 16진 지문 꼴.
final RegExp digestPattern = RegExp('[0-9a-f]{64}');

/// [steps] 에서 [id] 단계의 `dependsOn` 전이 닫힘을 모은다.
Set<String> collectDependencyClosure(List<Step> steps, String id) {
  final byId = <String, Step>{for (final Step step in steps) step.id: step};
  final closure = <String>{};
  final pending = <String>[...byId[id]!.dependsOn];
  while (pending.isNotEmpty) {
    final String next = pending.removeLast();
    if (closure.add(next)) pending.addAll(byId[next]?.dependsOn ?? <String>[]);
  }
  return closure;
}

/// `flutter devices --machine` 항목 하나를 만든다(키 구조는 Flutter 출력과 같다).
Map<String, Object?> buildDevice({
  required String name,
  required String id,
  required String targetPlatform,
  required bool isEmulator,
  bool isSupported = true,
}) => <String, Object?>{
  'name': name,
  'id': id,
  'isSupported': isSupported,
  'targetPlatform': targetPlatform,
  'emulator': isEmulator,
  'sdk': 'sdk',
  'capabilities': <String, Object?>{'hotReload': true},
};

/// iOS 시뮬레이터 항목.
Map<String, Object?> buildSimulator() => buildDevice(
  name: 'iPhone 17',
  id: simulatorId,
  targetPlatform: 'ios',
  isEmulator: true,
);

/// macOS 데스크톱 항목.
Map<String, Object?> buildMacOs() => buildDevice(
  name: 'macOS',
  id: 'macos',
  targetPlatform: 'darwin',
  isEmulator: false,
);

/// Chrome 항목.
Map<String, Object?> buildChrome() => buildDevice(
  name: 'Chrome',
  id: 'chrome',
  targetPlatform: 'web-javascript',
  isEmulator: false,
);

/// 기기 목록을 `devices --machine` 성공 출력으로 만든다.
CommandResult buildDevicesOutput(List<Map<String, Object?>> devices) =>
    CommandResult(0, jsonEncode(devices), '');

/// 가짜 iPhone 시뮬레이터 UDID — 대문자 UUID 모양(simctl 출력과 같은 꼴).
const String iphoneUdid = '1A2B3C4D-5E6F-4A7B-8C9D-0E1F2A3B4C5D';

/// 두 번째 가짜 iPhone 시뮬레이터 UDID.
const String otherIphoneUdid = '2B3C4D5E-6F70-4B8C-9DAE-1F2A3B4C5D6E';

/// 가짜 iPad 시뮬레이터 UDID.
const String ipadUdid = '3C4D5E6F-7081-4C9D-AEBF-2A3B4C5D6E7F';

/// [n] 번째 가짜 시뮬레이터 UDID — 대문자 UUID 모양.
String buildUdid(int n) =>
    'ABCDEF01-2345-4678-9ABC-${n.toString().padLeft(12, '0')}';

/// simctl iOS 런타임 키를 만든다(`…SimRuntime.iOS-<주>-<부>`).
String buildIosRuntimeKey(int major, int minor) =>
    'com.apple.CoreSimulator.SimRuntime.iOS-$major-$minor';

/// simctl watchOS 런타임 키를 만든다.
String buildWatchRuntimeKey(int major, int minor) =>
    'com.apple.CoreSimulator.SimRuntime.watchOS-$major-$minor';

/// `simctl list devices available -j` 기기 항목 하나를 만든다(키 구조는 simctl
/// 출력과 같다).
Map<String, Object?> buildSimDevice({
  required String name,
  required String udid,
  String deviceType = 'iPhone-17',
  String state = 'Shutdown',
  bool isAvailable = true,
}) => <String, Object?>{
  'dataPath': '/sim/$udid/data',
  'dataPathSize': 0,
  'deviceTypeIdentifier': 'com.apple.CoreSimulator.SimDeviceType.$deviceType',
  'isAvailable': isAvailable,
  'logPath': '/sim/$udid/log',
  'name': name,
  'state': state,
  'udid': udid,
};

/// simctl 기기 목록 출력(런타임 키 → 기기 배열)을 문자열로 만든다.
String buildSimctlJson(Map<String, List<Map<String, Object?>>> runtimes) =>
    const JsonEncoder.withIndent(
      '  ',
    ).convert(<String, Object?>{'devices': runtimes});

/// simctl 기기 목록을 성공 출력으로 만든다.
CommandResult buildSimctlOutput(
  Map<String, List<Map<String, Object?>>> runtimes,
) => CommandResult(0, buildSimctlJson(runtimes), '');

/// [base] 아래 가짜 Xcode 의 개발자 디렉터리(`xcode-select -p` 가 돌려주는 꼴).
String buildDeveloperDir(String base) => '$base/Xcode.app/Contents/Developer';

/// [base] 아래 가짜 Xcode 의 DeviceHub 화면 앱 경로.
String buildDeviceHubPath(String base) =>
    '$base/Xcode.app/Contents/Applications/DeviceHub.app';

/// [base] 아래 가짜 Xcode 의 Simulator 화면 앱 경로(이전 Xcode 의 위치).
String buildSimulatorAppPath(String base) =>
    '${buildDeveloperDir(base)}/Applications/Simulator.app';

/// 시뮬레이터 켜기 경로의 명령(simctl · xcode-select · open) 호출 수를 센다.
int countSimulatorStartCalls(FakeCommandRunner runner) => runner.calls
    .where(
      (FakeCall call) =>
          call.key.startsWith('xcrun simctl') ||
          call.key.startsWith('open ') ||
          call.key == 'xcode-select -p',
    )
    .length;

/// Flutter 에뮬레이터 명령 호출 수를 센다(실행 대상 찾기에 쓰지 않는다).
int countEmulatorCommandCalls(FakeCommandRunner runner) => runner.calls
    .where((FakeCall call) => call.key.contains('emulators'))
    .length;

/// batchGet 사용자 한 명을 만든다.
Map<String, Object?> buildUser({
  required String localId,
  String? email,
  bool isEmailVerified = false,
  List<String> providers = const <String>[],
  String? displayName,
}) => <String, Object?>{
  'localId': localId,
  'email': ?email,
  'emailVerified': isEmailVerified,
  'displayName': ?displayName,
  'providerUserInfo': <Object?>[
    for (final String provider in providers)
      <String, Object?>{
        'providerId': provider,
        'email': ?email,
        'rawId': ?email,
      },
  ],
};

/// 인증된 이메일 사용자 한 명.
Map<String, Object?> buildVerifiedUser(String localId) => buildUser(
  localId: localId,
  email: '$localId@example.invalid',
  isEmailVerified: true,
  providers: const <String>['password'],
);

/// batchGet 응답 본문을 만든다.
RestResponse buildPage(
  List<Map<String, Object?>> users, {
  String? nextPageToken,
}) => RestResponse(
  200,
  jsonEncode(<String, Object?>{
    'kind': 'identitytoolkit#DownloadAccountResponse',
    if (users.isNotEmpty) 'users': users,
    'nextPageToken': ?nextPageToken,
  }),
);

/// 위저드 한 번 실행에 쓰는 가짜 실행기 · 화면 · 기록 · REST 묶음.
final class _Harness {
  _Harness(this.root, List<String?> inputs)
    : runner = FakeCommandRunner(),
      rest = FakeRestClient(),
      screen = ScriptedTerminal(inputs);

  final String root;
  final FakeCommandRunner runner;
  final FakeRestClient rest;
  final ScriptedTerminal screen;
  final List<Duration> delays = <Duration>[];
  late final WizardContext context = buildTestContext(
    projectRoot: root,
    runner: runner,
    terminal: screen,
    rest: rest,
  );

  /// 화면 출력 전체.
  String get output => screen.output.toString();

  /// 실행 기록 전체.
  String get logText => (context.log as MemoryLogSink).text;

  /// 첫 페이지 batchGet 주소.
  String get firstPageUrl =>
      RunStep.buildBatchGetRequest(projectId).url.toString();

  /// 앞 단계(끝남) · 실행 단계로 위저드를 돌린다.
  Future<int> run() => runWizard(context, buildRunList());

  /// 앞 단계(끝남 — [functions] 를 주면 그 자리에 둠) · 실행 단계 목록을 만든다.
  List<Step> buildRunList({Step? functions}) => <Step>[
    _FinishedStep('configure', '앱 등록 · 설정 파일'),
    _FinishedStep('sign_in', '로그인 수단 (이메일 · 익명)'),
    _FinishedStep('rules', 'Firestore · Storage rules'),
    _FinishedStep('app_check', 'App Check 디버그 토큰'),
    functions ?? _FinishedStep('functions', 'Cloud Functions 배포'),
    RunStep(
      delay: (Duration duration) async {
        delays.add(duration);
      },
    ),
  ];

  /// [steps] 로 진입 실행 함수(시작 지문 기록 → 위저드 실행)를 돌린다.
  Future<int> runEntry(List<Step> steps, {StepListBuilder? rebuildSteps}) =>
      runSetupWizard(context, steps, rebuildSteps: rebuildSteps);

  /// 사용자 목록이 인증된 이메일 사용자 [count] 명을 돌려주게 등록한다.
  void registerVerifiedUsers(int count) {
    rest.on(
      'GET',
      firstPageUrl,
      buildPage(<Map<String, Object?>>[
        for (var i = 0; i < count; i++) buildVerifiedUser('user-$i'),
      ]),
    );
  }

  /// 준비 · 기기 목록(iOS 시뮬레이터) · 실행 성공을 등록한다.
  void registerLaunchFlow() {
    registerPreparation();
    registerDevices(
      buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
    );
    registerRun(simulatorId, 0);
  }

  /// 사용자 목록 [빈, 빈, 인증 1명] · 준비 · [devices] 기기 목록 · [deviceId] 실행
  /// 성공을 등록한다 — 흐름이 끝까지 가도 등록하지 않은 명령 오류가 나지 않는다.
  void registerDeviceLaunchFlow(
    List<Map<String, Object?>> devices,
    String deviceId,
  ) {
    rest
      ..on('GET', firstPageUrl, buildPage(const <Map<String, Object?>>[]))
      ..on('GET', firstPageUrl, buildPage(const <Map<String, Object?>>[]))
      ..on(
        'GET',
        firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    registerPreparation();
    registerDevices(buildDevicesOutput(devices));
    registerRun(deviceId, 0);
  }

  /// [deviceId] 로 대화형 실행한 횟수를 센다.
  int countRuns(String deviceId) => runner.countCalls(
    RunMode.interactive,
    FakeCommandRunner.buildKey(RunStep.buildRunCommand(deviceId)),
  );

  /// 할 일 경로의 앞 명령(pub get · 코드 생성)을 성공으로 등록한다.
  void registerPreparation() {
    runner
      ..on(
        FakeCommandRunner.buildKey(RunStep.buildPubGetCommand()),
        const CommandResult(0, 'Got dependencies!\n', ''),
      )
      ..on(
        FakeCommandRunner.buildKey(RunStep.buildCodegenCommand()),
        const CommandResult(0, 'Built with build_runner\n', ''),
      );
  }

  /// 기기 목록 명령의 결과 큐에 [result] 를 더한다.
  void registerDevices(CommandResult result) {
    runner.on(
      FakeCommandRunner.buildKey(RunStep.buildDevicesCommand()),
      result,
    );
  }

  /// [deviceId] 로 실행하는 명령의 결과를 등록한다.
  void registerRun(String deviceId, int exitCode) {
    runner.on(
      FakeCommandRunner.buildKey(RunStep.buildRunCommand(deviceId)),
      CommandResult(exitCode, '', ''),
    );
  }

  /// simctl 기기 목록 명령의 결과를 등록한다.
  void registerSimulatorList(CommandResult result) {
    runner.on(FakeCommandRunner.buildKey(RunStep.simulatorListCommand), result);
  }

  /// `xcode-select -p` 가 [developerDir] 를 돌려주게 등록한다.
  void registerDeveloperDir(String developerDir) {
    runner.on(
      FakeCommandRunner.buildKey(RunStep.developerDirCommand),
      CommandResult(0, '$developerDir\n', ''),
    );
  }

  /// [udid] 시뮬레이터를 켜는 명령의 결과를 등록한다.
  void registerBoot(String udid, CommandResult result) {
    runner.on(
      FakeCommandRunner.buildKey(RunStep.buildBootSimulatorCommand(udid)),
      result,
    );
  }

  /// [appPath] 화면 앱을 여는 명령의 결과를 등록한다.
  void registerOpen(String appPath, CommandResult result) {
    runner.on(
      FakeCommandRunner.buildKey(RunStep.buildOpenScreenAppCommand(appPath)),
      result,
    );
  }

  /// stream 으로 부른 명령 키(순서대로).
  List<String> get streamKeys => <String>[
    for (final FakeCall call in runner.calls)
      if (call.mode == RunMode.stream) call.key,
  ];
}

/// 화면 앱 디렉터리를 만든다 — 테스트 임시 디렉터리 아래에서만 부른다.
void createScreenApp(String appPath) {
  Directory(appPath).createSync(recursive: true);
}

void main() {
  late Directory tempDir;
  late String root;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('run_step_test_');
    root = tempDir.path;
    File('$root/${UserFilesStep.jsonUserPath}')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        '${jsonEncode(<String, Object?>{'firebaseProjectId': projectId, 'enabledAuthProviders': ''})}\n',
      );
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('단계 모양 · 목록 위치 — functions 바로 뒤 · 마지막', () {
    final step = RunStep();
    expect(step.id, 'run');
    expect(step.title, '앱 실행 · 로그인 확인');
    expect(
      step.dependsOn,
      containsAll(<String>[
        'functions',
        'app_check',
        'sign_in',
        'rules',
        'configure',
      ]),
    );
    final ids = <String>[
      for (final Step devStep in buildDevSteps()) devStep.id,
    ];
    expect(ids.indexOf('run'), ids.indexOf('functions') + 1);
  });

  test('명령 · 요청 모양 — dev config · 시뮬레이터 · 민감 응답', () {
    expect(
      FakeCommandRunner.buildKey(RunStep.buildRunCommand('x')),
      'fvm flutter run --flavor dev '
      '--dart-define-from-file=config/dev.json -d x',
    );
    expect(
      FakeCommandRunner.buildKey(RunStep.simulatorListCommand),
      'xcrun simctl list devices available -j',
    );
    expect(
      FakeCommandRunner.buildKey(RunStep.buildBootSimulatorCommand('x')),
      'xcrun simctl boot x',
    );
    expect(
      FakeCommandRunner.buildKey(RunStep.developerDirCommand),
      'xcode-select -p',
    );
    expect(
      FakeCommandRunner.buildKey(
        RunStep.buildOpenScreenAppCommand('/x/DeviceHub.app'),
      ),
      'open -a /x/DeviceHub.app',
    );
    // 공백이 든 경로도 셸 없이 인자 하나로 넘긴다.
    expect(
      RunStep.buildOpenScreenAppCommand('/x y/DeviceHub.app').arguments,
      <String>['-a', '/x y/DeviceHub.app'],
    );
    final RestRequest first = RunStep.buildBatchGetRequest(projectId);
    expect(first.method, 'GET');
    expect(
      first.url.toString(),
      'https://identitytoolkit.googleapis.com/v1/projects/$projectId/'
      'accounts:batchGet?maxResults=1000',
    );
    expect(first.isResponseSensitive, isTrue);
    expect(first.quotaProject, projectId);
    expect(
      RunStep.buildBatchGetRequest(projectId, pageToken: 'a/b=').url.toString(),
      'https://identitytoolkit.googleapis.com/v1/projects/$projectId/'
      'accounts:batchGet?maxResults=1000&nextPageToken=a%2Fb%3D',
    );
  });

  test('T-19-RUN-01: 인증 password 1 · 미인증 1 · 익명 1 → ✓ 1명 · 실행 0', () async {
    final harness = _Harness(root, const <String?>[]);
    harness.rest.on(
      'GET',
      harness.firstPageUrl,
      buildPage(<Map<String, Object?>>[
        buildVerifiedUser('u1'),
        buildUser(
          localId: 'u2',
          email: 'u2@example.invalid',
          providers: const <String>['password'],
        ),
        buildUser(localId: 'u3'),
      ]),
    );

    final int code = await harness.run();

    expect(code, wizardExitDone);
    expect(harness.output, contains('  ✓ 앱 실행 · 로그인 확인 — 인증된 이메일 사용자 1명'));
    expect(harness.runner.countMode(RunMode.stream), 0);
    expect(harness.runner.countMode(RunMode.interactive), 0);
    expect(harness.runner.countMode(RunMode.capture), 0);
  });

  test('T-19-RUN-01 보강: 인증됐어도 password provider 가 없으면 세지 않는다', () async {
    final harness = _Harness(root, const <String?>[null]);
    harness.rest.on(
      'GET',
      harness.firstPageUrl,
      buildPage(<Map<String, Object?>>[
        buildUser(
          localId: 'g1',
          email: 'g1@example.invalid',
          isEmailVerified: true,
          providers: const <String>['google.com'],
        ),
      ]),
    );

    final int code = await harness.run();

    expect(code, wizardExitStopped);
    expect(harness.output, contains('  ✗ 앱 실행 · 로그인 확인 — 인증된 이메일 사용자가 없습니다'));
  });

  test('T-19-RUN-02: nextPageToken 두 페이지 → 두 페이지 모두 요청 · 합계', () async {
    final harness = _Harness(root, const <String?>[]);
    const token = 'page/2+=';
    harness.rest
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[
          buildVerifiedUser('u1'),
        ], nextPageToken: token),
      )
      ..on(
        'GET',
        RunStep.buildBatchGetRequest(
          projectId,
          pageToken: token,
        ).url.toString(),
        buildPage(<Map<String, Object?>>[
          buildVerifiedUser('u2'),
          buildVerifiedUser('u3'),
        ]),
      );

    final int code = await harness.run();

    expect(code, wizardExitDone);
    expect(harness.output, contains('인증된 이메일 사용자 3명'));
    expect(harness.rest.countRequests('GET', harness.firstPageUrl), 1);
    expect(
      harness.rest.countRequests(
        'GET',
        'https://identitytoolkit.googleapis.com/v1/projects/$projectId/'
            'accounts:batchGet?maxResults=1000&nextPageToken=page%2F2%2B%3D',
      ),
      1,
    );
    for (final RestRequest request in harness.rest.requests) {
      expect(request.isResponseSensitive, isTrue);
    }
  });

  test('T-19-RUN-03: 0명 → y → pub get → 코드 생성 → iOS 만 고르기 · 기본 1번 → '
      '할 일 → interactive 실행 → 1명 ✓', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[
          buildSimulator(),
          buildMacOs(),
          buildChrome(),
        ]),
      )
      ..registerRun(simulatorId, 0);

    final int code = await harness.run();
    final String output = harness.output;

    expect(code, wizardExitDone);
    expect(output, contains('  ✗ 앱 실행 · 로그인 확인 — 인증된 이메일 사용자가 없습니다'));
    final streamKeys = <String>[
      for (final FakeCall call in harness.runner.calls)
        if (call.mode == RunMode.stream) call.key,
    ];
    expect(streamKeys, <String>[
      'fvm flutter pub get',
      'fvm dart run build_runner build --delete-conflicting-outputs',
    ]);
    expect(
      harness.runner.countCalls(
        RunMode.capture,
        'fvm flutter devices --machine',
      ),
      1,
    );
    expect(harness.screen.asks, contains(RunStep.targetChoiceQuestion));
    expect(output, contains('  1) iPhone 17 (iOS 시뮬레이터)'));
    expect(output, isNot(contains('  2) ')));
    expect(output, isNot(contains('macOS (')));
    expect(output, isNot(contains('Chrome (')));
    expect(output, contains('스팸함'));
    expect(output, contains(RunStep.quitLine));
    expect(
      harness.runner.countCalls(
        RunMode.interactive,
        'fvm flutter run --flavor dev --dart-define-from-file=config/dev.json '
        '-d $simulatorId',
      ),
      1,
    );
    // 대상이 처음부터 있으면 시뮬레이터를 켜지 않는다.
    expect(countSimulatorStartCalls(harness.runner), 0);
    expect(countEmulatorCommandCalls(harness.runner), 0);
    expect(output.indexOf('스팸함'), lessThan(output.lastIndexOf('✓ 앱 실행')));
    expect(output, contains('  ✓ 앱 실행 · 로그인 확인 — 인증된 이메일 사용자 1명'));
    // 시뮬레이터 UDID 는 고르기 목록에 보이지 않는다.
    expect(output, isNot(contains(simulatorId)));
  });

  test('T-19-RUN-03 변형: 기본값 = 목록의 첫 iOS 시뮬레이터 · iOS 실기기만 있으면 1번', () async {
    final mixed = _Harness(root, const <String?>['y', '']);
    mixed.rest
      ..on('GET', mixed.firstPageUrl, buildPage(const <Map<String, Object?>>[]))
      ..on('GET', mixed.firstPageUrl, buildPage(const <Map<String, Object?>>[]))
      ..on(
        'GET',
        mixed.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    mixed
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[
          buildDevice(
            name: 'Test iPhone',
            id: iosDeviceId,
            targetPlatform: 'ios',
            isEmulator: false,
          ),
          buildDevice(
            name: 'sdk gphone64 arm64',
            id: androidEmulatorId,
            targetPlatform: 'android-arm64',
            isEmulator: true,
          ),
          buildDevice(
            name: 'Unsupported Phone',
            id: 'unsupported',
            targetPlatform: 'android-arm64',
            isEmulator: false,
            isSupported: false,
          ),
          buildSimulator(),
          buildMacOs(),
        ]),
      )
      ..registerRun(simulatorId, 0);

    expect(await mixed.run(), wizardExitDone);
    expect(mixed.output, contains('  1) Test iPhone (iOS 기기)'));
    expect(mixed.output, contains('  2) sdk gphone64 arm64 (Android 에뮬레이터)'));
    expect(mixed.output, contains('  3) iPhone 17 (iOS 시뮬레이터)'));
    expect(mixed.output, isNot(contains('Unsupported Phone')));
    expect(mixed.output, isNot(contains('  4) ')));
    expect(
      mixed.runner.countCalls(
        RunMode.interactive,
        FakeCommandRunner.buildKey(RunStep.buildRunCommand(simulatorId)),
      ),
      1,
    );

    final Directory other = Directory.systemTemp.createTempSync(
      'run_step_dev_',
    );
    addTearDown(() => other.deleteSync(recursive: true));
    File('${other.path}/${UserFilesStep.jsonUserPath}')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        '${jsonEncode(<String, Object?>{'firebaseProjectId': projectId})}\n',
      );
    // iOS 실기기 실행은 Team ID 가 필요하다 — 형식에 맞는 값을 미리 둔다.
    writeTestXcconfig(other.path, teamId: fakeTeamId);
    final deviceOnly = _Harness(other.path, const <String?>['y', '']);
    deviceOnly.rest
      ..on(
        'GET',
        deviceOnly.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        deviceOnly.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        deviceOnly.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    deviceOnly
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[
          buildDevice(
            name: 'Test iPhone',
            id: iosDeviceId,
            targetPlatform: 'ios',
            isEmulator: false,
          ),
          buildMacOs(),
          buildChrome(),
        ]),
      )
      ..registerRun(iosDeviceId, 0);

    expect(await deviceOnly.run(), wizardExitDone);
    expect(deviceOnly.output, contains('  1) Test iPhone (iOS 기기)'));
    expect(countSimulatorStartCalls(deviceOnly.runner), 0);
    expect(countEmulatorCommandCalls(deviceOnly.runner), 0);
    expect(
      deviceOnly.runner.countCalls(
        RunMode.interactive,
        FakeCommandRunner.buildKey(RunStep.buildRunCommand(iosDeviceId)),
      ),
      1,
    );
    expect(deviceOnly.screen.asks, isNot(contains(appleTeamIdQuestion)));
  });

  test('T-19-RUN-04: 대상 0 → simctl 목록 → iPhone 켜기 → 화면 앱 열기 → 기다린 뒤 '
      '재조회 → 대상 1 → 진행', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    final String deviceHub = buildDeviceHubPath(root);
    createScreenApp(deviceHub);
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildMacOs(), buildChrome()]),
      )
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
      )
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[
          buildMacOs(),
          buildSimulator(),
        ]),
      )
      ..registerSimulatorList(
        buildSimctlOutput(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone A', udid: iphoneUdid),
            buildSimDevice(name: 'Sim iPhone B', udid: otherIphoneUdid),
            buildSimDevice(
              name: 'Sim iPad',
              udid: ipadUdid,
              deviceType: 'iPad-Air-11-inch-M3',
            ),
          ],
        }),
      )
      ..registerDeveloperDir(buildDeveloperDir(root))
      ..registerBoot(iphoneUdid, const CommandResult(0, '', ''))
      ..registerOpen(deviceHub, const CommandResult(0, '', ''))
      ..registerRun(simulatorId, 0);

    final int code = await harness.run();
    final String output = harness.output;

    expect(code, wizardExitDone);
    expect(harness.streamKeys, <String>[
      'fvm flutter pub get',
      'fvm dart run build_runner build --delete-conflicting-outputs',
      'xcrun simctl boot $iphoneUdid',
      'open -a $deviceHub',
    ]);
    expect(
      harness.runner.countCalls(
        RunMode.capture,
        'xcrun simctl list devices available -j',
      ),
      1,
    );
    expect(harness.runner.countCalls(RunMode.capture, 'xcode-select -p'), 1);
    expect(countEmulatorCommandCalls(harness.runner), 0);
    expect(
      harness.runner.countCalls(
        RunMode.capture,
        'fvm flutter devices --machine',
      ),
      3,
    );
    expect(harness.delays, hasLength(2));
    expect(harness.delays.first, RunStep.launchPollInterval);
    expect(output, contains('iOS 시뮬레이터를 켜고 화면 앱을 엽니다 — Sim iPhone A'));
    expect(output, contains('  1) iPhone 17 (iOS 시뮬레이터)'));
    expect(output, contains('인증된 이메일 사용자 1명'));
    // 시뮬레이터 UDID 는 화면에 쓰지 않는다(가려진 자리표시도 없다).
    for (final udid in <String>[iphoneUdid, otherIphoneUdid, ipadUdid]) {
      expect(output, isNot(contains(udid)));
    }
    expect(output, isNot(contains(Redactor.mask)));
  });

  test('T-19-RUN-04 보강: 켜고 화면 앱을 연 뒤에도 대상이 끝내 없으면 실패 · 실행 0', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest.on(
      'GET',
      harness.firstPageUrl,
      buildPage(const <Map<String, Object?>>[]),
    );
    final String deviceHub = buildDeviceHubPath(root);
    createScreenApp(deviceHub);
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
      )
      ..registerSimulatorList(
        buildSimctlOutput(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone A', udid: iphoneUdid),
          ],
        }),
      )
      ..registerDeveloperDir(buildDeveloperDir(root))
      ..registerBoot(iphoneUdid, const CommandResult(0, '', ''))
      ..registerOpen(deviceHub, const CommandResult(0, '', ''));

    final int code = await harness.run();

    expect(code, wizardExitStopped);
    expect(harness.delays, hasLength(RunStep.maxLaunchPolls));
    expect(
      harness.runner.countCalls(
        RunMode.stream,
        'xcrun simctl boot $iphoneUdid',
      ),
      1,
    );
    expect(harness.runner.countCalls(RunMode.stream, 'open -a $deviceHub'), 1);
    expect(harness.output, contains('  실패 — ${RunStep.noTargetSummary}'));
    expect(harness.runner.countMode(RunMode.interactive), 0);
  });

  test('시뮬레이터 켜기 · 화면 앱 열기 실패 → 그 결과 원문과 함께 실패 · 재조회 · 실행 0', () async {
    for (final isBootFailing in <bool>[true, false]) {
      final harness = _Harness(root, const <String?>['y', '']);
      harness.rest.on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      );
      final String deviceHub = buildDeviceHubPath(root);
      createScreenApp(deviceHub);
      harness
        ..registerPreparation()
        ..registerDevices(
          buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
        )
        ..registerSimulatorList(
          buildSimctlOutput(<String, List<Map<String, Object?>>>{
            buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
              buildSimDevice(name: 'Sim iPhone A', udid: iphoneUdid),
            ],
          }),
        )
        ..registerDeveloperDir(buildDeveloperDir(root))
        ..registerBoot(
          iphoneUdid,
          isBootFailing
              ? const CommandResult(149, '', 'boot error text\n')
              : const CommandResult(0, '', ''),
        )
        ..registerOpen(
          deviceHub,
          const CommandResult(1, '', 'open error text\n'),
        );

      final int code = await harness.run();

      expect(code, wizardExitStopped);
      expect(
        harness.output,
        contains(
          isBootFailing
              ? '  실패 — iOS 시뮬레이터를 켜지 못했습니다'
              : '  실패 — 시뮬레이터 화면 앱을 열지 못했습니다',
        ),
      );
      expect(
        harness.output,
        contains(isBootFailing ? 'boot error text' : 'open error text'),
      );
      expect(
        harness.runner.countCalls(RunMode.stream, 'open -a $deviceHub'),
        isBootFailing ? 0 : 1,
      );
      expect(harness.delays, isEmpty);
      expect(harness.runner.countMode(RunMode.interactive), 0);
    }
  });

  test('T-19-RUN-07: 켜진 iPhone 이 있으면 boot 없이 화면 앱만 열고 재조회 뒤 진행', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    final String deviceHub = buildDeviceHubPath(root);
    createScreenApp(deviceHub);
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
      )
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[
          buildMacOs(),
          buildSimulator(),
        ]),
      )
      ..registerSimulatorList(
        buildSimctlOutput(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(27, 0): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone New', udid: otherIphoneUdid),
          ],
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(
              name: 'Sim iPhone Booted',
              udid: iphoneUdid,
              state: 'Booted',
            ),
          ],
        }),
      )
      ..registerDeveloperDir(buildDeveloperDir(root))
      ..registerOpen(deviceHub, const CommandResult(0, '', ''))
      ..registerRun(simulatorId, 0);

    final int code = await harness.run();

    expect(code, wizardExitDone);
    expect(harness.streamKeys, <String>[
      'fvm flutter pub get',
      'fvm dart run build_runner build --delete-conflicting-outputs',
      'open -a $deviceHub',
    ]);
    expect(
      harness.output,
      contains('이미 켜진 iOS 시뮬레이터의 화면 앱을 엽니다 — Sim iPhone Booted'),
    );
    expect(harness.delays, hasLength(1));
    expect(harness.output, contains('인증된 이메일 사용자 1명'));
  });

  test('T-19-RUN-08: 쓸 수 있는 iPhone 이 없거나 목록을 못 읽으면 boot · open 없이 '
      '안내와 함께 실패', () async {
    final noIphone = <String, List<Map<String, Object?>>>{
      buildWatchRuntimeKey(11, 0): <Map<String, Object?>>[
        buildSimDevice(
          name: 'Sim Watch',
          udid: buildUdid(1),
          deviceType: 'Apple-Watch-Series-11-46mm',
        ),
      ],
      buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
        buildSimDevice(
          name: 'Sim iPad',
          udid: ipadUdid,
          deviceType: 'iPad-Air-11-inch-M3',
        ),
        buildSimDevice(
          name: 'Sim iPhone Broken',
          udid: iphoneUdid,
          isAvailable: false,
        ),
      ],
    };
    for (final list in <CommandResult>[
      buildSimctlOutput(noIphone),
      const CommandResult(1, '', 'simctl list error text\n'),
    ]) {
      final harness = _Harness(root, const <String?>['y', '']);
      harness.rest.on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      );
      harness
        ..registerPreparation()
        ..registerDevices(
          buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
        )
        ..registerSimulatorList(list);

      final int code = await harness.run();

      expect(code, wizardExitStopped);
      expect(harness.output, contains('  실패 — ${RunStep.noSimulatorSummary}'));
      expect(
        RunStep.noSimulatorSummary,
        startsWith('쓸 수 있는 iPhone 시뮬레이터가 없습니다'),
      );
      // 목록 명령 하나만 불렀다 — 개발자 디렉터리 · 켜기 · 열기 0.
      expect(countSimulatorStartCalls(harness.runner), 1);
      expect(harness.delays, isEmpty);
      expect(harness.runner.countMode(RunMode.interactive), 0);
      if (!list.isSuccess) {
        expect(harness.output, contains('simctl list error text'));
      }
    }
  });

  test('T-19-RUN-09: 화면 앱 = DeviceHub.app → Simulator.app 순서 · 둘 다 없으면 '
      'boot 없이 실패', () async {
    final both = '$root/both';
    createScreenApp(buildDeviceHubPath(both));
    createScreenApp(buildSimulatorAppPath(both));
    expect(
      RunStep.findScreenAppPath('${buildDeveloperDir(both)}\n'),
      buildDeviceHubPath(both),
    );
    expect(
      RunStep.findScreenAppPath('${buildDeveloperDir(both)}/'),
      buildDeviceHubPath(both),
    );
    expect(RunStep.findScreenAppPath(''), isNull);
    expect(RunStep.findScreenAppPath('Xcode.app/Contents/Developer'), isNull);

    // 이전 Xcode — 개발자 디렉터리 아래 Simulator.app 만 있다.
    final old = '$root/old';
    createScreenApp(buildSimulatorAppPath(old));
    expect(
      RunStep.findScreenAppPath(buildDeveloperDir(old)),
      buildSimulatorAppPath(old),
    );
    final oldXcode = _Harness(root, const <String?>['y', '']);
    oldXcode.rest
      ..on(
        'GET',
        oldXcode.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        oldXcode.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        oldXcode.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    oldXcode
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
      )
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
      )
      ..registerSimulatorList(
        buildSimctlOutput(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone A', udid: iphoneUdid),
          ],
        }),
      )
      ..registerDeveloperDir(buildDeveloperDir(old))
      ..registerBoot(iphoneUdid, const CommandResult(0, '', ''))
      ..registerOpen(buildSimulatorAppPath(old), const CommandResult(0, '', ''))
      ..registerRun(simulatorId, 0);
    expect(await oldXcode.run(), wizardExitDone);
    expect(oldXcode.streamKeys.last, 'open -a ${buildSimulatorAppPath(old)}');

    // 화면 앱이 없다 — 켜지 않는다.
    final none = '$root/none';
    final noApp = _Harness(root, const <String?>['y', '']);
    noApp.rest.on(
      'GET',
      noApp.firstPageUrl,
      buildPage(const <Map<String, Object?>>[]),
    );
    noApp
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildMacOs()]),
      )
      ..registerSimulatorList(
        buildSimctlOutput(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone A', udid: iphoneUdid),
          ],
        }),
      )
      ..registerDeveloperDir(buildDeveloperDir(none));
    expect(await noApp.run(), wizardExitStopped);
    expect(noApp.output, contains('  실패 — ${RunStep.noScreenAppSummary}'));
    expect(
      noApp.runner.calls.where(
        (FakeCall call) =>
            call.key.startsWith('xcrun simctl boot') ||
            call.key.startsWith('open '),
      ),
      isEmpty,
    );
    expect(noApp.runner.countCalls(RunMode.capture, 'xcode-select -p'), 1);
    expect(noApp.delays, isEmpty);
    expect(noApp.runner.countMode(RunMode.interactive), 0);
  });

  test('T-19-RUN-10: pickSimulator — 켜진 iPhone 우선 · 가장 높은 iOS 판의 첫 '
      '쓸 수 있는 iPhone · 해석 실패는 null', () {
    // JSON 키 순서는 판 순서가 아니다 — 판 번호를 숫자로 비교한다.
    final SimulatorPick? latest = RunStep.pickSimulator(
      buildSimctlJson(<String, List<Map<String, Object?>>>{
        buildWatchRuntimeKey(11, 0): <Map<String, Object?>>[
          // watchOS 런타임 아래 항목은 보지 않는다(켜져 있어도).
          buildSimDevice(
            name: 'Sim Under Watch',
            udid: buildUdid(1),
            state: 'Booted',
          ),
        ],
        buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
          buildSimDevice(name: 'Sim iPhone 26.4', udid: buildUdid(2)),
        ],
        buildIosRuntimeKey(27, 0): <Map<String, Object?>>[
          buildSimDevice(
            name: 'Sim iPad 27',
            udid: buildUdid(3),
            deviceType: 'iPad-Pro-13-inch-M5',
          ),
          buildSimDevice(
            name: 'Sim iPhone 27 Broken',
            udid: buildUdid(4),
            isAvailable: false,
          ),
          buildSimDevice(name: 'Sim iPhone 27', udid: buildUdid(5)),
          buildSimDevice(name: 'Sim iPhone 27 Second', udid: buildUdid(6)),
        ],
        buildIosRuntimeKey(26, 5): <Map<String, Object?>>[
          buildSimDevice(name: 'Sim iPhone 26.5', udid: buildUdid(7)),
        ],
      }),
    );
    expect(latest?.name, 'Sim iPhone 27');
    expect(latest?.udid, buildUdid(5));
    expect(latest?.isBooted, isFalse);

    // 두 자리 판도 숫자로 비교한다(9 < 10).
    expect(
      RunStep.pickSimulator(
        buildSimctlJson(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(9, 3): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone 9.3', udid: buildUdid(8)),
          ],
          buildIosRuntimeKey(10, 0): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone 10.0', udid: buildUdid(9)),
          ],
        }),
      )?.name,
      'Sim iPhone 10.0',
    );

    // 가장 높은 판에 iPhone 이 없으면 다음 판으로 내려간다.
    expect(
      RunStep.pickSimulator(
        buildSimctlJson(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(27, 0): <Map<String, Object?>>[
            buildSimDevice(
              name: 'Sim iPad 27',
              udid: buildUdid(10),
              deviceType: 'iPad-Air-11-inch-M3',
            ),
          ],
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone 26.4', udid: buildUdid(11)),
          ],
        }),
      )?.name,
      'Sim iPhone 26.4',
    );

    // 켜진(또는 켜지는 중인) iPhone 은 낮은 판에 있어도 먼저 고른다.
    for (final state in <String>['Booted', 'Booting']) {
      final SimulatorPick? running = RunStep.pickSimulator(
        buildSimctlJson(<String, List<Map<String, Object?>>>{
          buildIosRuntimeKey(27, 0): <Map<String, Object?>>[
            buildSimDevice(name: 'Sim iPhone 27', udid: buildUdid(12)),
          ],
          buildIosRuntimeKey(26, 4): <Map<String, Object?>>[
            buildSimDevice(
              name: 'Sim iPhone Running',
              udid: buildUdid(13),
              state: state,
            ),
          ],
        }),
      );
      expect(running?.name, 'Sim iPhone Running');
      expect(running?.isBooted, isTrue);
    }

    for (final broken in <String>[
      'not json',
      '[]',
      '{}',
      '{"devices": []}',
      buildSimctlJson(const <String, List<Map<String, Object?>>>{}),
    ]) {
      expect(RunStep.pickSimulator(broken), isNull, reason: broken);
    }
  });

  test('계획 줄 — simctl 목록 · 개발자 디렉터리 · boot · 화면 앱 표시형 · '
      'Flutter 에뮬레이터 명령 0 · UDID 0', () async {
    final rest = FakeRestClient()
      ..on(
        'GET',
        RunStep.buildBatchGetRequest(projectId).url.toString(),
        buildPage(const <Map<String, Object?>>[]),
      );
    final WizardContext context = buildTestContext(
      projectRoot: root,
      rest: rest,
    );
    final step = RunStep();

    expect(await step.check(context), isA<Todo>());
    final List<String> lines = step.plannedCommandLines(context);

    expect(
      lines,
      containsAllInOrder(<String>[
        'fvm flutter devices --machine',
        'xcrun simctl list devices available -j',
        'xcode-select -p',
        'xcrun simctl boot <고른 iPhone 시뮬레이터>',
        'open -a <Xcode 의 시뮬레이터 화면 앱>',
      ]),
    );
    expect(
      lines.where((String line) => line.contains('iPhone 시뮬레이터 하나를 켜고')),
      hasLength(1),
    );
    expect(lines.where((String line) => line.contains('emulators')), isEmpty);
    expect(
      lines.where(
        (String line) =>
            Redactor.patterns.any((RegExp pattern) => pattern.hasMatch(line)),
      ),
      isEmpty,
    );
  });

  test('T-19-RUN-05: flutter run exit 1 → 실패 「앱 실행이 실패했습니다」', () async {
    final harness = _Harness(root, const <String?>['y', '', '']);
    harness.rest.on(
      'GET',
      harness.firstPageUrl,
      buildPage(const <Map<String, Object?>>[]),
    );
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
      )
      ..registerRun(simulatorId, 1);

    final int code = await harness.run();

    expect(code, wizardExitStopped);
    expect(harness.output, contains('  실패 — 앱 실행이 실패했습니다'));
    expect(harness.screen.asks, contains(failureChoiceQuestion));
    // 실패한 실행 뒤에는 다시 세지 않는다(검사 = 점검표 · 단계 시작 2회).
    expect(harness.rest.countRequests('GET', harness.firstPageUrl), 2);
  });

  test('T-19-RUN-05 보강: 코드 생성 실패 → 실패 · 기기 조회 · 실행 0', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest.on(
      'GET',
      harness.firstPageUrl,
      buildPage(const <Map<String, Object?>>[]),
    );
    harness.runner
      ..on(
        FakeCommandRunner.buildKey(RunStep.buildPubGetCommand()),
        const CommandResult(0, '', ''),
      )
      ..on(
        FakeCommandRunner.buildKey(RunStep.buildCodegenCommand()),
        const CommandResult(1, '', 'build_runner failed\n'),
      );

    expect(await harness.run(), wizardExitStopped);
    expect(harness.output, contains('  실패 — 코드 생성이 실패했습니다'));
    expect(
      harness.runner.countCalls(
        RunMode.capture,
        'fvm flutter devices --machine',
      ),
      0,
    );
    expect(harness.runner.countMode(RunMode.interactive), 0);
  });

  test('T-19-RUN-06: 응답의 이메일 · uid · 표시 이름이 화면 · 기록에 0', () async {
    const email = 'kit-person@example.invalid';
    const uid = 'Xk3uidValue0123456789abcd';
    const displayName = 'Kit Person Name';
    final harness = _Harness(root, const <String?>['y', '']);
    final RestResponse sensitive = buildPage(<Map<String, Object?>>[
      buildUser(
        localId: uid,
        email: email,
        isEmailVerified: true,
        providers: const <String>['password'],
        displayName: displayName,
      ),
    ]);
    harness.rest
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[
          buildUser(
            localId: 'pending$uid',
            email: 'pending-$email',
            providers: const <String>['password'],
            displayName: displayName,
          ),
        ]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[
          buildUser(
            localId: 'pending$uid',
            email: 'pending-$email',
            providers: const <String>['password'],
            displayName: displayName,
          ),
        ]),
      )
      ..on('GET', harness.firstPageUrl, sensitive);
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
      )
      ..registerRun(simulatorId, 0);

    expect(await harness.run(), wizardExitDone);
    for (final text in <String>[harness.output, harness.logText]) {
      expect(text, isNot(contains(email)));
      expect(text, isNot(contains(uid)));
      expect(text, isNot(contains(displayName)));
      expect(text, isNot(contains('example.invalid')));
    }
    expect(harness.output, contains('인증된 이메일 사용자 1명'));
  });

  test('요청 실패 → 할 일 사유 · 실행은 원문과 함께 실패(앱 실행 0)', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest.on(
      'GET',
      harness.firstPageUrl,
      const RestResponse(403, '{"error":{"status":"PERMISSION_DENIED"}}'),
    );

    expect(await harness.run(), wizardExitStopped);
    expect(harness.output, contains('사용자 목록을 읽지 못했습니다 — HTTP 403'));
    expect(harness.output, contains('PERMISSION_DENIED'));
    expect(harness.runner.countMode(RunMode.stream), 0);
    expect(harness.runner.countMode(RunMode.interactive), 0);
  });

  test('프로젝트 ID 를 읽지 못하면 할 일 · 요청 0', () async {
    File('$root/${UserFilesStep.jsonUserPath}').deleteSync();
    final harness = _Harness(root, const <String?>[null]);

    expect(await harness.run(), wizardExitStopped);
    expect(harness.output, contains('에서 프로젝트 ID 를 읽지 못했습니다'));
    expect(harness.rest.requests, isEmpty);
  });

  group('flavor 문맥', () {
    /// stg config 의 프로젝트 ID(가짜) — dev 와 다르다.
    const stgProjectId = 'demo-stg';
    late FakeCommandRunner runner;
    late FakeRestClient rest;
    late ScriptedTerminal screen;

    /// [projectIdValue] 를 담은 [flavor] 사용자 config 를 쓴다.
    void writeFlavorConfig(Flavor flavor, String projectIdValue) {
      File('$root/${FlavorPaths(flavor).json}').writeAsStringSync(
        '${jsonEncode(<String, Object?>{'firebaseProjectId': projectIdValue, 'enabledAuthProviders': ''})}\n',
      );
    }

    /// [flavor] 문맥을 만든다 — 화면은 가림 터미널로 감싼다.
    WizardContext buildFlavorContext(
      Flavor flavor, [
      List<String?> inputs = const <String?>[],
    ]) {
      final log = MemoryLogSink(Redactor());
      screen = ScriptedTerminal(inputs);
      return WizardContext(
        projectRoot: root,
        runner: runner,
        terminal: RedactingTerminal(screen, log.redactor, log),
        redactor: log.redactor,
        log: log,
        rest: rest,
        flavor: flavor,
        random: Random(fixedTestRandomSeed),
        now: () => fixedTestNow,
      );
    }

    setUp(() {
      runner = FakeCommandRunner();
      rest = FakeRestClient();
      writeFlavorConfig(Flavor.stg, stgProjectId);
    });

    test(
      'T-20-FLAVOR-08: stg 실행 단계는 stg config 의 프로젝트로 사용자를 세고 stg flavor 로 앱을 띄운다',
      () async {
        final stgPageUrl = RunStep.buildBatchGetRequest(
          stgProjectId,
        ).url.toString();
        rest
          ..on('GET', stgPageUrl, buildPage(const <Map<String, Object?>>[]))
          ..on('GET', stgPageUrl, buildPage(const <Map<String, Object?>>[]))
          ..on(
            'GET',
            stgPageUrl,
            buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
          );
        runner
          ..on(
            FakeCommandRunner.buildKey(RunStep.buildPubGetCommand()),
            const CommandResult(0, '', ''),
          )
          ..on(
            FakeCommandRunner.buildKey(RunStep.buildCodegenCommand()),
            const CommandResult(0, '', ''),
          )
          ..on(
            FakeCommandRunner.buildKey(RunStep.buildDevicesCommand()),
            buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
          )
          // stg 키만 등록한다 — dev 명령을 부르면 StateError 로 실패한다.
          ..on(
            FakeCommandRunner.buildKey(
              RunStep.buildRunCommand(simulatorId, flavor: Flavor.stg),
            ),
            const CommandResult(0, '', ''),
          );
        final WizardContext context = buildFlavorContext(
          Flavor.stg,
          const <String?>['y', ''],
        );

        final int code = await runWizard(context, <Step>[
          _FinishedStep('configure', '앱 등록 · 설정 파일'),
          _FinishedStep('sign_in', '로그인 수단 (이메일 · 익명)'),
          _FinishedStep('rules', 'Firestore · Storage rules'),
          _FinishedStep('app_check', 'App Check 디버그 토큰'),
          _FinishedStep('functions', 'Cloud Functions 배포'),
          RunStep(delay: (Duration duration) async {}),
        ]);

        final output = screen.output.toString();
        expect(code, wizardExitDone);
        expect(
          runner.countCalls(
            RunMode.interactive,
            'fvm flutter run --flavor stg '
            '--dart-define-from-file=config/stg.json -d $simulatorId',
          ),
          1,
        );
        expect(
          output,
          contains(
            'fvm flutter run --flavor stg '
            '--dart-define-from-file=config/stg.json -d <고른 기기>',
          ),
        );
        expect(output, isNot(contains('--flavor dev')));
        expect(output, isNot(contains('config/dev.json')));
        expect(rest.countRequests('GET', stgPageUrl), 3);
        expect(
          rest.requests.every(
            (RestRequest request) =>
                request.url.toString() == stgPageUrl &&
                request.quotaProject == stgProjectId,
          ),
          isTrue,
        );
        expect(output, contains('  ✓ 앱 실행 · 로그인 확인 — 인증된 이메일 사용자 1명'));
      },
    );

    test(
      'T-20-FLAVOR-08: stg 계획 줄 · 명령 키는 stg flavor 와 stg config 를 쓴다',
      () async {
        rest.on(
          'GET',
          RunStep.buildBatchGetRequest(stgProjectId).url.toString(),
          buildPage(const <Map<String, Object?>>[]),
        );
        final WizardContext context = buildFlavorContext(Flavor.stg);
        final step = RunStep();

        expect(await step.check(context), isA<Todo>());
        final List<String> lines = step.plannedCommandLines(context);

        expect(
          lines,
          contains(
            'fvm flutter run --flavor stg '
            '--dart-define-from-file=config/stg.json -d <고른 기기>',
          ),
        );
        expect(
          lines,
          contains(RunStep.buildBatchGetRequest(stgProjectId).displayCurl()),
        );
        expect(
          FakeCommandRunner.buildKey(
            RunStep.buildRunCommand('x', flavor: Flavor.prod),
          ),
          'fvm flutter run --flavor prod '
          '--dart-define-from-file=config/prod.json -d x',
        );
      },
    );

    test(
      'T-20-FLAVOR-09: stg 결제 · API 단계는 stg config 의 프로젝트 ID 로만 명령을 만든다',
      () async {
        runner
          ..on(
            FakeCommandRunner.buildKey(
              BillingStep.billingInfoCommand(stgProjectId),
            ),
            const CommandResult(0, '{"billingEnabled": false}', ''),
          )
          ..on(
            FakeCommandRunner.buildKey(
              ApisStep.buildEnabledListCommand(stgProjectId),
            ),
            const CommandResult(0, 'firestore.googleapis.com\n', ''),
          );
        final WizardContext context = buildFlavorContext(Flavor.stg);
        final billing = BillingStep();
        final apis = ApisStep();

        expect(await billing.check(context), isA<Todo>());
        expect(await apis.check(context), isA<Todo>());
        final lines = <String>[
          ...billing.plannedCommandLines(context),
          ...apis.plannedCommandLines(context),
        ];

        expect(
          lines,
          contains(
            'gcloud billing projects link $stgProjectId '
            '--billing-account=<결제 계정 ID>',
          ),
        );
        expect(
          lines,
          contains(
            ApisStep.buildEnableCommand(
              stgProjectId,
              ApisStep.requiredServices.skip(1).toList(),
            ).render(),
          ),
        );
        expect(lines.where((String line) => line.contains(projectId)), isEmpty);
        expect(
          runner.calls.every(
            (FakeCall call) =>
                call.key.contains(stgProjectId) &&
                !call.key.contains(' $projectId'),
          ),
          isTrue,
        );
        expect(runner.calls, hasLength(2));
      },
    );

    test(
      'T-20-FLAVOR-09: stg config 가 자리표시면 결제 · API · Storage · 실행 단계는 stg 경로로 할 일을 알리고 요청하지 않는다',
      () async {
        writeFlavorConfig(Flavor.stg, Flavor.stg.placeholderProjectId);
        final WizardContext context = buildFlavorContext(Flavor.stg);

        for (final step in <Step>[
          BillingStep(),
          ApisStep(),
          StorageStep(),
          RunStep(),
        ]) {
          expect(
            await step.check(context),
            isA<Todo>().having(
              (Todo todo) => todo.reason,
              'reason',
              'config/stg.json 에서 프로젝트 ID 를 읽지 못했습니다',
            ),
            reason: step.id,
          );
        }
        expect(runner.calls, isEmpty);
        expect(rest.requests, isEmpty);
      },
    );

    test('T-20-FLAVOR-10: dev 문맥의 실행 명령 · 계획 줄 · 자리표시 판정은 그대로다', () async {
      expect(
        FakeCommandRunner.buildKey(RunStep.buildRunCommand('x')),
        'fvm flutter run --flavor dev '
        '--dart-define-from-file=config/dev.json -d x',
      );
      rest.on(
        'GET',
        RunStep.buildBatchGetRequest(projectId).url.toString(),
        buildPage(const <Map<String, Object?>>[]),
      );
      final WizardContext context = buildFlavorContext(Flavor.dev);
      final step = RunStep();

      expect(await step.check(context), isA<Todo>());
      expect(
        step.plannedCommandLines(context),
        contains(
          'fvm flutter run --flavor dev '
          '--dart-define-from-file=config/dev.json -d <고른 기기>',
        ),
      );

      writeFlavorConfig(Flavor.dev, 'your-project-dev');
      for (final placeholderStep in <Step>[
        BillingStep(),
        ApisStep(),
        StorageStep(),
      ]) {
        expect(
          await placeholderStep.check(context),
          isA<Todo>().having(
            (Todo todo) => todo.reason,
            'reason',
            'config/dev.json 에서 프로젝트 ID 를 읽지 못했습니다',
          ),
          reason: placeholderStep.id,
        );
      }
    });
  });

  test('T-20-RUN-01: 앱 실행 경로만 따로 부르면 준비 명령 0 · 대상 고르기 · '
      '넘긴 안내 줄 · interactive 실행 1회 · 끝남', () async {
    final harness = _Harness(root, const <String?>['']);
    harness
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
      )
      ..registerRun(simulatorId, 0);
    const guideLine = '  Kakao 로 로그인한 뒤 q 로 끝내세요';
    final step = RunStep(delay: (Duration duration) async {});

    final StepOutcome outcome = await step.launchAppForSignIn(
      harness.context,
      guideLines: const <String>[guideLine],
    );

    expect(outcome, isA<Applied>());
    expect(harness.runner.countMode(RunMode.stream), 0);
    expect(
      harness.runner.calls.map((FakeCall call) => call.key),
      isNot(
        anyOf(
          contains('fvm flutter pub get'),
          contains(
            'fvm dart run build_runner build --delete-conflicting-outputs',
          ),
        ),
      ),
    );
    expect(
      harness.runner.countCalls(
        RunMode.capture,
        'fvm flutter devices --machine',
      ),
      1,
    );
    expect(
      harness.runner.countCalls(
        RunMode.interactive,
        'fvm flutter run --flavor dev --dart-define-from-file=config/dev.json '
        '-d $simulatorId',
      ),
      1,
    );
    expect(harness.screen.asks, contains(RunStep.targetChoiceQuestion));
    expect(harness.output, contains('$guideLine\n'));
    expect(harness.output, isNot(contains('가입하기')));
    expect(harness.output, isNot(contains(RunStep.quitLine)));
  });

  test('T-20-RUN-02: 실행 단계 경로는 꺼낸 뒤에도 명령 순서 · 계획 줄이 '
      '그대로', () async {
    final harness = _Harness(root, const <String?>['y', '']);
    harness.rest
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(const <Map<String, Object?>>[]),
      )
      ..on(
        'GET',
        harness.firstPageUrl,
        buildPage(<Map<String, Object?>>[buildVerifiedUser('u1')]),
      );
    harness
      ..registerPreparation()
      ..registerDevices(
        buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
      )
      ..registerRun(simulatorId, 0);

    const runKey =
        'interactive fvm flutter run --flavor dev '
        '--dart-define-from-file=config/dev.json -d $simulatorId';

    expect(await harness.run(), wizardExitDone);
    expect(
      <String>[
        for (final FakeCall call in harness.runner.calls)
          '${call.mode.name} ${call.key}',
      ],
      <String>[
        'stream fvm flutter pub get',
        'stream fvm dart run build_runner build --delete-conflicting-outputs',
        'capture fvm flutter devices --machine',
        runKey,
      ],
    );
    expect(harness.output, contains(RunStep.quitLine));

    final rest = FakeRestClient()
      ..on(
        'GET',
        RunStep.buildBatchGetRequest(projectId).url.toString(),
        buildPage(const <Map<String, Object?>>[]),
      );
    final WizardContext context = buildTestContext(
      projectRoot: root,
      rest: rest,
    );
    final step = RunStep();
    const searchNote =
        '(iOS · Android 기기만 보여 주고 고르게 합니다 — 기본값은 iOS 시뮬레이터입니다. '
        '대상이 없으면 아래 명령으로 쓸 수 있는 iPhone 시뮬레이터 하나를 켜고 화면 '
        '앱을 연 뒤 다시 찾습니다 — 이미 켜진 iPhone 이 있으면 화면 앱만 엽니다)';
    const runLine =
        'fvm flutter run --flavor dev --dart-define-from-file=config/dev.json '
        '-d <고른 기기>';
    const recountNote =
        '(실행이 끝나면 아래 요청으로 인증된 이메일 사용자를 다시 셉니다 — 개수만 '
        '보입니다)';
    const teamIdNote =
        '(iOS 실기기를 고르고 ios/Flutter/dev.xcconfig 의 DEVELOPMENT_TEAM 이 '
        '비었거나 형식에 맞지 않으면 앱을 띄우기 전에 Apple Team ID 를 묻고 그 '
        '파일에 씁니다)';

    expect(await step.check(context), isA<Todo>());
    expect(step.plannedCommandLines(context), <String>[
      'fvm flutter pub get',
      'fvm dart run build_runner build --delete-conflicting-outputs',
      'fvm flutter devices --machine',
      searchNote,
      'xcrun simctl list devices available -j',
      'xcode-select -p',
      'xcrun simctl boot <고른 iPhone 시뮬레이터>',
      'open -a <Xcode 의 시뮬레이터 화면 앱>',
      teamIdNote,
      '(앱을 띄우기 전에 앱에서 할 일을 보여 줍니다 — 가입 · 이메일 인증)',
      runLine,
      recountNote,
      RunStep.buildBatchGetRequest(projectId).displayCurl(),
    ]);
  });

  group('T-20-RUN-03: 앱을 띄우기 전 준비 메서드', () {
    final String pubGetKey = FakeCommandRunner.buildKey(
      RunStep.buildPubGetCommand(),
    );
    final String codegenKey = FakeCommandRunner.buildKey(
      RunStep.buildCodegenCommand(),
    );

    /// [runner] 를 쓰는 문맥으로 준비 메서드를 한 번 부른다.
    Future<Failed?> runPreparation(FakeCommandRunner runner) => RunStep()
        .prepareAppBuild(buildTestContext(projectRoot: root, runner: runner));

    test('T-20-RUN-03: 성공 → null · 패키지 받기 → 코드 생성 stream 2회 · '
        '저장소 루트에서', () async {
      final runner = FakeCommandRunner()
        ..on(pubGetKey, const CommandResult(0, '', ''))
        ..on(codegenKey, const CommandResult(0, '', ''));

      expect(await runPreparation(runner), isNull);
      expect(
        <(RunMode, String, String?)>[
          for (final FakeCall call in runner.calls)
            (call.mode, call.key, call.workingDirectory),
        ],
        <(RunMode, String, String?)>[
          (RunMode.stream, pubGetKey, root),
          (RunMode.stream, codegenKey, root),
        ],
      );
    });

    test('T-20-RUN-03: 패키지 받기 실패 → 「패키지를 받지 못했습니다」 · '
        '출력 원문 · 코드 생성 0', () async {
      const failure = CommandResult(1, '', 'pub get failed\n');
      final runner = FakeCommandRunner()..on(pubGetKey, failure);

      final Failed? failed = await runPreparation(runner);

      expect(failed?.summary, '패키지를 받지 못했습니다');
      expect(failed?.result, same(failure));
      expect(runner.countCalls(RunMode.stream, codegenKey), 0);
    });

    test('T-20-RUN-03: 코드 생성 실패 → 「코드 생성이 실패했습니다」 · 출력 원문', () async {
      const failure = CommandResult(1, '', 'build_runner failed\n');
      final runner = FakeCommandRunner()
        ..on(pubGetKey, const CommandResult(0, '', ''))
        ..on(codegenKey, failure);

      final Failed? failed = await runPreparation(runner);

      expect(failed?.summary, '코드 생성이 실패했습니다');
      expect(failed?.result, same(failure));
      expect(runner.countMode(RunMode.stream), 2);
    });

    test('T-20-RUN-03: 실행 단계 계획 줄의 앞 두 줄 = 준비 계획 줄', () async {
      final rest = FakeRestClient()
        ..on(
          'GET',
          RunStep.buildBatchGetRequest(projectId).url.toString(),
          buildPage(const <Map<String, Object?>>[]),
        );
      final WizardContext context = buildTestContext(
        projectRoot: root,
        rest: rest,
      );
      final step = RunStep();

      expect(await step.check(context), isA<Todo>());
      expect(RunStep.buildPrepareBuildPlanLines(), <String>[
        'fvm flutter pub get',
        'fvm dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(
        step.plannedCommandLines(context).take(2),
        RunStep.buildPrepareBuildPlanLines(),
      );
    });
  });

  group('T-21-RUN-02: 새 App Check 토큰 갈래', () {
    test('T-21-RUN-02: 사용자 1명이어도 ✗ 다시 빌드 사유 · 계획 줄 · 다시 빌드 안내 · '
        '준비 · 실행 각 1회 · ✓', () async {
      File('$root/${UserFilesStep.jsonUserPath}').writeAsStringSync(
        '${jsonEncode(<String, Object?>{'firebaseProjectId': projectId, 'enabledAuthProviders': 'google'})}\n',
      );
      final harness = _Harness(root, const <String?>['y', '']);
      harness.context.session.hasRegisteredAppCheckToken = true;
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      expect(await harness.run(), wizardExitDone);

      final String output = harness.output;
      expect(
        output,
        contains(
          '▶ ${RunStep.stepTitle}\n'
          '  ${RunStep.rebuildReasonPrefix}${RunStep.appCheckTokenReason}\n',
        ),
      );
      expect(output, contains('    ${RunStep.rebuildPlanNote}\n'));
      expect(output, contains('  \$ fvm flutter pub get\n'));
      expect(
        output,
        contains(
          '  \$ fvm dart run build_runner build --delete-conflicting-outputs\n',
        ),
      );
      expect(
        output,
        contains(RunStep.buildBatchGetRequest(projectId).displayCurl()),
      );
      final List<String> guide = RunStep.buildRebuildGuideLines(
        harness.context,
      );
      expect(guide, hasLength(3));
      expect(guide.first, contains('이메일 + Google'));
      expect(guide[1], contains('「소셜 로그인 확인」'));
      for (final line in guide) {
        expect(output, contains('$line\n'));
      }
      expect(harness.streamKeys, <String>[
        'fvm flutter pub get',
        'fvm dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(harness.runner.countMode(RunMode.interactive), 1);
      expect(output, contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'));
    });

    test('T-21-RUN-02: 지금 지문 그대로 이미 띄웠으면 명령 0 · ✓', () async {
      final harness = _Harness(root, const <String?>[]);
      harness.context.session
        ..hasRegisteredAppCheckToken = true
        ..launchedBuildInputs = readBuildInputDigests(harness.context);
      harness.registerVerifiedUsers(1);

      expect(await harness.run(), wizardExitDone);
      expect(harness.runner.calls, isEmpty);
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );
    });
  });

  test('T-21-RUN-03: 코드 생성 파일이 없으면 사용자가 있어도 다시 빌드 · ✓', () async {
    File('$root/lib/a.dart')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync("part 'a.g.dart';\n");
    final harness = _Harness(root, const <String?>['y', '']);
    harness
      ..registerVerifiedUsers(1)
      ..registerLaunchFlow();

    expect(await harness.run(), wizardExitDone);

    expect(
      harness.output,
      contains(
        '  ${RunStep.rebuildReasonPrefix}${RunStep.missingCodegenReason}\n',
      ),
    );
    expect(RunStep.missingCodegenReason, '코드 생성 파일이 없습니다');
    expect(harness.streamKeys, hasLength(2));
    expect(harness.runner.countMode(RunMode.interactive), 1);
    // 가짜 코드 생성은 파일을 만들지 않지만 띄운 지문 규칙으로 ✓ 다.
    expect(
      harness.output,
      contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
    );
  });

  group('T-21-RUN-04: 이번 실행에서 빌드 입력이 바뀜(진입 실행 함수)', () {
    /// config 에 가짜 비밀 문자열을 넣고 xcconfig 를 만드는 쓰기 단계.
    _WritingStep buildWritingStep() => _WritingStep(
      'functions',
      'Cloud Functions 배포',
      onApply: () {
        File('$root/${UserFilesStep.jsonUserPath}').writeAsStringSync(
          '${jsonEncode(<String, Object?>{'firebaseProjectId': projectId, 'enabledAuthProviders': '', 'appCheckDebugToken': probeSecretMarker})}\n',
        );
        File('$root/${UserFilesStep.xcconfigUserPath}')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('PROBE_VALUE = 1\n');
      },
    );

    test('T-21-RUN-04: 쓰기 단계가 config · xcconfig 를 바꾸면 경로만 보이는 사유로 '
        '다시 빌드 · ✓ · 값 · 지문은 화면 · 기록 0', () async {
      final harness = _Harness(root, const <String?>['y', 'y', '']);
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      final int code = await harness.runEntry(
        harness.buildRunList(functions: buildWritingStep()),
      );

      expect(code, wizardExitDone);
      expect(
        harness.output,
        contains(
          '  ${RunStep.rebuildReasonPrefix}${RunStep.changedInputsReasonPrefix}'
          'config/dev.json · ios/Flutter/dev.xcconfig\n',
        ),
      );
      expect(
        RunStep.changedInputsReasonPrefix,
        '이번 실행에서 빌드에 들어가는 파일이 바뀌었습니다: ',
      );
      expect(harness.streamKeys, hasLength(2));
      expect(harness.runner.countMode(RunMode.interactive), 1);
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );

      // 값 · 지문은 화면 · 기록에 0 이고 세션에만 있다(양성 대조).
      for (final text in <String>[harness.output, harness.logText]) {
        expect(text, isNot(contains(probeSecretMarker)));
        expect(digestPattern.hasMatch(text), isFalse);
      }
      final Map<String, String?>? atStart =
          harness.context.session.buildInputsAtStart;
      expect(atStart, isNotNull);
      expect(
        atStart!.values.whereType<String>().where(digestPattern.hasMatch),
        isNotEmpty,
      );
    });

    test('T-21-RUN-04: 바뀐 것이 없으면 명령 0 · ✓', () async {
      final harness = _Harness(root, const <String?>['y']);
      harness.registerVerifiedUsers(1);

      final int code = await harness.runEntry(
        harness.buildRunList(
          functions: _WritingStep(
            'functions',
            'Cloud Functions 배포',
            onApply: () {},
          ),
        ),
      );

      expect(code, wizardExitDone);
      expect(harness.runner.calls, isEmpty);
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );
    });

    test('T-21-RUN-04: 위저드 실행을 직접 부르면 시작 지문이 없어 바뀜을 판정하지 '
        '않는다', () async {
      final harness = _Harness(root, const <String?>['y']);
      harness.registerVerifiedUsers(1);

      final int code = await runWizard(
        harness.context,
        harness.buildRunList(functions: buildWritingStep()),
      );

      expect(code, wizardExitDone);
      expect(harness.runner.calls, isEmpty);
      expect(harness.context.session.buildInputsAtStart, isNull);
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );
    });
  });

  test('T-21-RUN-05: 로그인 수단을 바꾸고 목록을 다시 짠 바퀴에서 실행 단계가 '
      '다시 빌드 · 준비 · 실행 각 1회 · ✓', () async {
    final harness = _Harness(root, const <String?>['y', 'y', '']);
    harness
      ..registerVerifiedUsers(1)
      ..registerLaunchFlow();
    final providers = _WritingStep(
      'providers',
      '로그인 수단',
      onApply: () {
        File('$root/${UserFilesStep.jsonUserPath}').writeAsStringSync(
          '${jsonEncode(<String, Object?>{'firebaseProjectId': projectId, 'enabledAuthProviders': 'google'})}\n',
        );
      },
      outcome: const Replan(),
    );
    final steps = <Step>[providers, ...harness.buildRunList()];

    final int code = await harness.runEntry(steps, rebuildSteps: () => steps);

    expect(code, wizardExitDone);
    expect(harness.output, contains(replanLine));
    // 새 바퀴의 점검표에서 실행 단계가 할 일이 된다.
    final String afterReplan = harness.output.substring(
      harness.output.indexOf(replanLine),
    );
    expect(
      afterReplan,
      contains(
        '  ✗ ${RunStep.stepTitle} — ${RunStep.rebuildReasonPrefix}'
        '${RunStep.changedInputsReasonPrefix}config/dev.json\n',
      ),
    );
    expect(harness.streamKeys, <String>[
      'fvm flutter pub get',
      'fvm dart run build_runner build --delete-conflicting-outputs',
    ]);
    expect(harness.runner.countMode(RunMode.interactive), 1);
    expect(afterReplan, contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'));
  });

  group('T-21-RUN-06: 다시 빌드 실패 갈래', () {
    test('T-21-RUN-06: 코드 생성 실패 → 실패 · 기기 조회 · 실행 0 · 띄운 지문 없음', () async {
      final harness = _Harness(root, const <String?>['y', '']);
      harness.context.session.hasRegisteredAppCheckToken = true;
      harness.registerVerifiedUsers(1);
      harness.runner
        ..on(
          FakeCommandRunner.buildKey(RunStep.buildPubGetCommand()),
          const CommandResult(0, '', ''),
        )
        ..on(
          FakeCommandRunner.buildKey(RunStep.buildCodegenCommand()),
          const CommandResult(1, '', 'build_runner failed\n'),
        );

      expect(await harness.run(), wizardExitStopped);
      expect(harness.output, contains('  실패 — 코드 생성이 실패했습니다'));
      expect(
        harness.runner.countCalls(
          RunMode.capture,
          'fvm flutter devices --machine',
        ),
        0,
      );
      expect(harness.runner.countMode(RunMode.interactive), 0);
      expect(harness.context.session.launchedBuildInputs, isNull);
    });

    test('T-21-RUN-06: flutter run 종료 코드 1 → 「앱 실행이 실패했습니다」 · '
        '띄운 지문 없음', () async {
      final harness = _Harness(root, const <String?>['y', '', '']);
      harness.context.session.hasRegisteredAppCheckToken = true;
      harness
        ..registerVerifiedUsers(1)
        ..registerPreparation()
        ..registerDevices(
          buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
        )
        ..registerRun(simulatorId, 1);

      expect(await harness.run(), wizardExitStopped);
      expect(harness.output, contains('  실패 — 앱 실행이 실패했습니다'));
      expect(harness.context.session.launchedBuildInputs, isNull);
    });
  });

  group('T-21-RUN-08: 빌드 입력을 쓰는 단계는 실행 단계의 전이 의존 단계다', () {
    test('T-21-RUN-08: 여섯 수단을 켠 목록', () {
      final Set<String> closure = collectDependencyClosure(
        buildSteps(flavor: Flavor.dev, enabledProviders: allProviderTokens),
        'run',
      );

      expect(
        closure,
        containsAll(<String>[
          'user_files',
          'identity',
          'firebase_project',
          'configure',
          'google',
          'google_ios',
          'app_check',
          'facebook',
          'kakao',
          'naver',
          'line',
          'providers',
        ]),
      );
    });

    test('T-21-RUN-08: 수단 없는 목록 — 로그인 수단 단계는 닫힘 밖(새 바퀴가 덮음)', () {
      final Set<String> closure = collectDependencyClosure(
        buildSteps(flavor: Flavor.dev, enabledProviders: const <String>{}),
        'run',
      );

      expect(
        closure,
        containsAll(<String>[
          'user_files',
          'identity',
          'firebase_project',
          'configure',
          'app_check',
        ]),
      );
      expect(closure, isNot(contains('providers')));
    });
  });

  group('T-21-RUN-07: 준비는 한 실행에 한 번', () {
    test('T-21-RUN-07: 앱 실행 실패 뒤 다시 시도하면 준비를 다시 하지 않는다 · '
        '실행 2회 · ✓', () async {
      // 실행 진행 y → 기기 기본값 → 다시 시도 → 기기 기본값.
      final harness = _Harness(root, const <String?>['y', '', '1', '']);
      for (final users in <int>[0, 0, 0, 1]) {
        harness.registerVerifiedUsers(users);
      }
      harness
        ..registerPreparation()
        ..registerDevices(
          buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
        )
        ..registerRun(simulatorId, 1)
        ..registerRun(simulatorId, 0);

      expect(await harness.run(), wizardExitDone, reason: harness.output);
      expect(harness.streamKeys, <String>[
        'fvm flutter pub get',
        'fvm dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(harness.runner.countMode(RunMode.interactive), 2);
      expect(harness.context.session.isAppBuildPrepared, isTrue);
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );
    });

    test('T-21-RUN-07: 코드 생성이 실패한 뒤 다시 시도하면 준비를 다시 한다', () async {
      // 실행 진행 y → 다시 시도 → 기기 기본값.
      final harness = _Harness(root, const <String?>['y', '1', '']);
      for (final users in <int>[0, 0, 0, 1]) {
        harness.registerVerifiedUsers(users);
      }
      harness.runner
        ..on(
          FakeCommandRunner.buildKey(RunStep.buildPubGetCommand()),
          const CommandResult(0, '', ''),
        )
        ..on(
          FakeCommandRunner.buildKey(RunStep.buildCodegenCommand()),
          const CommandResult(1, '', 'build_runner failed\n'),
        )
        ..on(
          FakeCommandRunner.buildKey(RunStep.buildCodegenCommand()),
          const CommandResult(0, '', ''),
        );
      harness
        ..registerDevices(
          buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
        )
        ..registerRun(simulatorId, 0);

      expect(await harness.run(), wizardExitDone, reason: harness.output);
      expect(harness.output, contains('  실패 — 코드 생성이 실패했습니다'));
      expect(harness.streamKeys, <String>[
        'fvm flutter pub get',
        'fvm dart run build_runner build --delete-conflicting-outputs',
        'fvm flutter pub get',
        'fvm dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(harness.runner.countMode(RunMode.interactive), 1);
      expect(harness.context.session.isAppBuildPrepared, isTrue);
    });

    test('T-21-RUN-07: 준비를 마친 세션의 계획 줄은 준비 두 줄 대신 안내 한 줄', () async {
      final harness = _Harness(root, const <String?>[]);
      harness.registerVerifiedUsers(0);
      final step = RunStep();

      expect(RunStep.buildPreparePlanLinesFor(harness.context), <String>[
        ...RunStep.buildPrepareBuildPlanLines(),
      ]);
      harness.context.session.isAppBuildPrepared = true;
      expect(await step.check(harness.context), isA<Todo>());
      final List<String> lines = step.plannedCommandLines(harness.context);

      expect(RunStep.buildPreparePlanLinesFor(harness.context), <String>[
        RunStep.preparedPlanNote,
      ]);
      expect(
        RunStep.preparedPlanNote,
        '(이번 실행에서 패키지 받기 · 코드 생성을 마쳐 다시 하지 않습니다)',
      );
      expect(lines.first, RunStep.preparedPlanNote);
      expect(lines, isNot(contains('fvm flutter pub get')));
      expect(
        lines,
        isNot(
          contains(
            'fvm dart run build_runner build --delete-conflicting-outputs',
          ),
        ),
      );
    });
  });

  group('T-21-RUN-09: 앞 실행의 App Check 빌드 대기 표지', () {
    test('T-21-RUN-09: 새 세션 + 대기 표지 + 사용자 1명 → 다시 빌드 1회 · 표지 '
        '지워짐 · 마지막 띄움 표지 기록 · 재검사 ✓ · 종료 0', () async {
      final harness = _Harness(root, const <String?>['y', '']);
      markAppCheckRebuildPending(harness.context);
      final pending = File(
        '$root/${buildAppCheckPendingMarkerPath(Flavor.dev)}',
      );
      expect(pending.existsSync(), isTrue);
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      final int code = await harness.runEntry(harness.buildRunList());

      expect(code, wizardExitDone, reason: harness.output);
      expect(
        harness.output,
        contains(
          '▶ ${RunStep.stepTitle}\n'
          '  ${RunStep.rebuildReasonPrefix}'
          '${RunStep.pendingAppCheckTokenReason}\n',
        ),
      );
      expect(
        RunStep.pendingAppCheckTokenReason,
        'App Check 디버그 토큰을 새로 등록한 뒤 앱을 아직 빌드하지 않았습니다',
      );
      expect(harness.streamKeys, <String>[
        'fvm flutter pub get',
        'fvm dart run build_runner build --delete-conflicting-outputs',
      ]);
      expect(harness.runner.countMode(RunMode.interactive), 1);
      expect(pending.existsSync(), isFalse);
      final lastLaunch = File('$root/${buildLastLaunchMarkerPath(Flavor.dev)}');
      expect(
        lastLaunch.readAsStringSync(),
        '${computeBuildInputsHash(readBuildInputDigests(harness.context))}\n',
      );
      // 표지 디렉터리 · 파일은 소유자만 열 수 있다.
      expect(
        FileStat.statSync('$root/$rebuildMarkerDirectory').modeString(),
        'rwx------',
      );
      expect(FileStat.statSync(lastLaunch.path).modeString(), 'rw-------');
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );
    });

    test('T-21-RUN-09: 같은 실행의 등록 플래그와 대기 표지가 함께 참이면 App Check '
        '사유는 이번 실행 문구로 한 번만', () async {
      final harness = _Harness(root, const <String?>['y', '']);
      harness.context.session.hasRegisteredAppCheckToken = true;
      markAppCheckRebuildPending(harness.context);
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      expect(await harness.runEntry(harness.buildRunList()), wizardExitDone);

      expect(
        harness.output,
        contains(
          '  ${RunStep.rebuildReasonPrefix}${RunStep.appCheckTokenReason}\n',
        ),
      );
      expect(
        harness.output,
        isNot(contains(RunStep.pendingAppCheckTokenReason)),
      );
      expect(harness.runner.countMode(RunMode.interactive), 1);
    });

    test('T-21-RUN-09: flutter run 이 실패하면 대기 표지를 남기고 마지막 띄움 표지를 '
        '쓰지 않는다', () async {
      final harness = _Harness(root, const <String?>['y', '', '2']);
      markAppCheckRebuildPending(harness.context);
      harness
        ..registerVerifiedUsers(1)
        ..registerPreparation()
        ..registerDevices(
          buildDevicesOutput(<Map<String, Object?>>[buildSimulator()]),
        )
        ..registerRun(simulatorId, 1);

      expect(await harness.runEntry(harness.buildRunList()), wizardExitStopped);
      expect(
        File(
          '$root/${buildAppCheckPendingMarkerPath(Flavor.dev)}',
        ).existsSync(),
        isTrue,
      );
      expect(
        File('$root/${buildLastLaunchMarkerPath(Flavor.dev)}').existsSync(),
        isFalse,
      );
    });
  });

  group('T-21-RUN-10: 마지막 띄움 표지와 지금 빌드 입력이 다름', () {
    test('T-21-RUN-10: 새 세션 + 표지 ≠ 지금 → 다시 빌드 1회 · 표지 갱신 · ✓ · '
        '화면 · 기록에 지문 · 합성 해시 0', () async {
      final harness = _Harness(root, const <String?>['y', '']);
      // 앞 실행에서 띄운 뒤 config 가 바뀌고 멈춘 모양.
      recordAppLaunchMarkers(
        harness.context,
        readBuildInputDigests(harness.context),
      );
      final lastLaunch = File('$root/${buildLastLaunchMarkerPath(Flavor.dev)}');
      final String before = lastLaunch.readAsStringSync();
      File('$root/${UserFilesStep.jsonUserPath}').writeAsStringSync(
        '${jsonEncode(<String, Object?>{'firebaseProjectId': projectId, 'enabledAuthProviders': '', 'appCheckDebugToken': probeSecretMarker})}\n',
      );
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      final int code = await harness.runEntry(harness.buildRunList());

      expect(code, wizardExitDone, reason: harness.output);
      expect(
        harness.output,
        contains(
          '  ${RunStep.rebuildReasonPrefix}'
          '${RunStep.changedSinceLastLaunchReason}\n',
        ),
      );
      expect(
        RunStep.changedSinceLastLaunchReason,
        '마지막으로 앱을 띄운 뒤 빌드에 들어가는 파일이 바뀌었습니다',
      );
      expect(harness.streamKeys, hasLength(2));
      expect(harness.runner.countMode(RunMode.interactive), 1);
      final Map<String, String?> current = readBuildInputDigests(
        harness.context,
      );
      final String after = lastLaunch.readAsStringSync();
      expect(after, isNot(before));
      expect(after, '${computeBuildInputsHash(current)}\n');
      expect(
        harness.output,
        contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
      );

      // 표지는 합성 해시 한 값만 — 파일별 지문 · 값이 아니다(양성 대조).
      expect(RegExp(r'^[0-9a-f]{64}\n$').hasMatch(after), isTrue);
      expect(current.values, isNot(contains(after.trim())));
      expect(after, isNot(contains(probeSecretMarker)));
      // 화면 · 기록에는 값 · 지문 · 합성 해시가 0 이다.
      for (final text in <String>[harness.output, harness.logText]) {
        expect(text, isNot(contains(probeSecretMarker)));
        expect(digestPattern.hasMatch(text), isFalse);
        expect(text, isNot(contains(after.trim())));
        expect(text, isNot(contains(before.trim())));
      }
    });

    test('T-21-RUN-10: 표지 내용을 읽어 같은지 확인할 수 없으면 다시 빌드 쪽', () async {
      final harness = _Harness(root, const <String?>['y', '']);
      File('$root/${buildLastLaunchMarkerPath(Flavor.dev)}')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('해시 아님\n');
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      expect(await harness.runEntry(harness.buildRunList()), wizardExitDone);
      expect(
        harness.output,
        contains(
          '  ${RunStep.rebuildReasonPrefix}'
          '${RunStep.changedSinceLastLaunchReason}\n',
        ),
      );
      expect(harness.runner.countMode(RunMode.interactive), 1);
    });

    test('T-21-RUN-10: 표지를 읽지 못하면(잘못된 UTF-8) 다시 빌드 1회 · 표지를 '
        '지금 해시로 새로 쓴다', () async {
      final harness = _Harness(root, const <String?>['y', '']);
      // readAsStringSync 는 디코딩 실패를 FileSystemException 으로 던진다 —
      // 권한(root 여부)과 상관없이 「읽지 못함」 갈래를 재현한다.
      final lastLaunch = File('$root/${buildLastLaunchMarkerPath(Flavor.dev)}')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(const <int>[0xff, 0xfe]);
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      final int code = await harness.runEntry(harness.buildRunList());

      expect(code, wizardExitDone, reason: harness.output);
      expect(
        harness.output,
        contains(
          '  ${RunStep.rebuildReasonPrefix}'
          '${RunStep.changedSinceLastLaunchReason}\n',
        ),
      );
      expect(harness.runner.countMode(RunMode.interactive), 1);
      final String after = lastLaunch.readAsStringSync();
      expect(RegExp(r'^[0-9a-f]{64}\n$').hasMatch(after), isTrue);
      expect(
        after,
        '${computeBuildInputsHash(readBuildInputDigests(harness.context))}\n',
      );
    });

    test('T-21-RUN-10: 이번 실행의 바뀐 경로가 보이면 앞 실행 사유를 겹쳐 보이지 '
        '않는다', () async {
      final harness = _Harness(root, const <String?>['y', 'y', '']);
      recordAppLaunchMarkers(
        harness.context,
        readBuildInputDigests(harness.context),
      );
      harness
        ..registerVerifiedUsers(1)
        ..registerLaunchFlow();

      final int code = await harness.runEntry(
        harness.buildRunList(
          functions: _WritingStep(
            'functions',
            'Cloud Functions 배포',
            onApply: () {
              File(
                '$root/${UserFilesStep.xcconfigUserPath}',
              ).createSync(recursive: true);
            },
          ),
        ),
      );

      expect(code, wizardExitDone, reason: harness.output);
      expect(
        harness.output,
        contains(
          '  ${RunStep.rebuildReasonPrefix}${RunStep.changedInputsReasonPrefix}'
          'ios/Flutter/dev.xcconfig\n',
        ),
      );
      expect(
        harness.output,
        isNot(contains(RunStep.changedSinceLastLaunchReason)),
      );
      expect(harness.runner.countMode(RunMode.interactive), 1);
    });
  });

  test('T-21-RUN-11: 새 세션 + 마지막 띄움 표지 = 지금 → 명령 0 · ✓', () async {
    final harness = _Harness(root, const <String?>[]);
    recordAppLaunchMarkers(
      harness.context,
      readBuildInputDigests(harness.context),
    );
    harness.registerVerifiedUsers(1);

    expect(await harness.runEntry(harness.buildRunList()), wizardExitDone);
    expect(harness.runner.calls, isEmpty);
    expect(
      harness.output,
      contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
    );
  });

  test('T-21-RUN-12: 표지가 없으면 지금 동작 그대로 명령 0 · 다른 flavor 표지는 보지 '
      '않는다', () async {
    // stg 표지 둘(대기 · 다른 해시)은 dev 판정에 섞이지 않는다.
    for (final path in <String>[
      buildAppCheckPendingMarkerPath(Flavor.stg),
      buildLastLaunchMarkerPath(Flavor.stg),
    ]) {
      File('$root/$path')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('${'0' * 64}\n');
    }
    final harness = _Harness(root, const <String?>[]);
    harness.registerVerifiedUsers(1);

    expect(await harness.runEntry(harness.buildRunList()), wizardExitDone);
    expect(harness.runner.calls, isEmpty);
    expect(
      harness.output,
      contains('  ✓ ${RunStep.stepTitle} — 인증된 이메일 사용자 1명'),
    );
    expect(
      File('$root/${buildLastLaunchMarkerPath(Flavor.dev)}').existsSync(),
      isFalse,
    );
    expect(
      buildLastLaunchMarkerPath(Flavor.dev),
      '.setup/last-launch-dev.sha256',
    );
    expect(
      buildAppCheckPendingMarkerPath(Flavor.stg),
      '.setup/app-check-rebuild-pending-stg',
    );
  });

  test('T-21-RUN-15: iOS 실기기 + 빈 Team ID → 안내 줄 · flutter run 전에 한 번 '
      '묻고 xcconfig 에 씀 · 재검사 ✓ · 같은 실행에서 다시 묻지 않음', () async {
    writeTestXcconfig(root);
    final String xcconfigPath = buildTestXcconfigPath(root);
    final harness = _Harness(root, const <String?>['y', '', fakeTeamId])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildIosDevice(),
        buildMacOs(),
      ], iosDeviceId);
    final String runKey = FakeCommandRunner.buildKey(
      RunStep.buildRunCommand(iosDeviceId),
    );
    String? teamIdAtRun;
    harness.runner.onEffect(runKey, () {
      teamIdAtRun = readXcconfigValue(xcconfigPath, developmentTeamVariable);
    });

    final int code = await harness.runEntry(harness.buildRunList());
    final String output = harness.output;

    // 1. 끝남 · 다시 빌드 사유 없음 · ✓ — 쓰기가 빌드 입력 지문보다 앞이다.
    expect(code, wizardExitDone, reason: output);
    expect(output, isNot(contains(RunStep.rebuildReasonPrefix)));
    expect(output, contains('  ✓ 앱 실행 · 로그인 확인 — 인증된 이메일 사용자 1명'));
    // 2. flutter run 이 실행되는 순간 xcconfig 에 받은 값이 있다.
    expect(teamIdAtRun, fakeTeamId);
    // 3. 한 번 묻고 파일 · 세션에 남기고 한 번 띄운다.
    expect(countTeamIdAsks(harness.screen), 1);
    expect(
      readXcconfigValue(xcconfigPath, developmentTeamVariable),
      fakeTeamId,
    );
    expect(harness.context.session.appleTeamId, fakeTeamId);
    expect(harness.runner.countCalls(RunMode.interactive, runKey), 1);
    // 4. 질문이 할 일 안내 줄보다 앞이다.
    expect(output, contains(teamIdPromptFragment));
    expect(
      output.indexOf(teamIdPromptFragment),
      lessThan(output.indexOf(RunStep.quitLine)),
    );
    // 5. 같은 실행에서 Team ID 를 다시 정해도 묻지 않는다(DeviceCheck 단계 자리).
    expect(await resolveTeamId(harness.context), fakeTeamId);
    expect(countTeamIdAsks(harness.screen), 1);
  });

  test('T-21-RUN-16: iOS 실기기 + 형식에 맞는 Team ID → 묻지 않음 · 파일 그대로 · '
      '세션에 그 값 · 실행 1회', () async {
    writeTestXcconfig(root, teamId: fakeTeamId);
    final xcconfig = File(buildTestXcconfigPath(root));
    final List<int> before = xcconfig.readAsBytesSync();
    final harness = _Harness(root, const <String?>['y', ''])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildIosDevice(),
        buildMacOs(),
      ], iosDeviceId);

    expect(await harness.run(), wizardExitDone, reason: harness.output);
    expect(countTeamIdAsks(harness.screen), 0);
    expect(xcconfig.readAsBytesSync(), before);
    expect(harness.context.session.appleTeamId, fakeTeamId);
    expect(harness.countRuns(iosDeviceId), 1);
  });

  test('T-21-RUN-17: iOS 시뮬레이터 + 빈 Team ID → 묻지 않음 · 파일 그대로 · '
      '세션 비어 있음 · 실행 1회', () async {
    writeTestXcconfig(root);
    final xcconfig = File(buildTestXcconfigPath(root));
    final List<int> before = xcconfig.readAsBytesSync();
    final harness = _Harness(root, const <String?>['y', ''])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildSimulator(),
      ], simulatorId);

    expect(await harness.run(), wizardExitDone, reason: harness.output);
    expect(countTeamIdAsks(harness.screen), 0);
    expect(xcconfig.readAsBytesSync(), before);
    expect(harness.context.session.appleTeamId, isNull);
    expect(harness.countRuns(simulatorId), 1);
  });

  test('T-21-RUN-18: Android 실기기 + 빈 Team ID → 묻지 않음 · 파일 그대로 · '
      '세션 비어 있음 · 실행 1회', () async {
    writeTestXcconfig(root);
    final xcconfig = File(buildTestXcconfigPath(root));
    final List<int> before = xcconfig.readAsBytesSync();
    final harness = _Harness(root, const <String?>['y', ''])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildAndroidDevice(),
      ], androidDeviceId);

    expect(await harness.run(), wizardExitDone, reason: harness.output);
    expect(countTeamIdAsks(harness.screen), 0);
    expect(xcconfig.readAsBytesSync(), before);
    expect(harness.context.session.appleTeamId, isNull);
    expect(harness.countRuns(androidDeviceId), 1);
  });

  test('T-21-RUN-19: Android 에뮬레이터 + 빈 Team ID → 묻지 않음 · 파일 그대로 · '
      '세션 비어 있음 · 실행 1회', () async {
    writeTestXcconfig(root);
    final xcconfig = File(buildTestXcconfigPath(root));
    final List<int> before = xcconfig.readAsBytesSync();
    final harness = _Harness(root, const <String?>['y', ''])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildAndroidEmulator(),
      ], androidEmulatorId);

    expect(await harness.run(), wizardExitDone, reason: harness.output);
    expect(countTeamIdAsks(harness.screen), 0);
    expect(xcconfig.readAsBytesSync(), before);
    expect(harness.context.session.appleTeamId, isNull);
    expect(harness.countRuns(androidEmulatorId), 1);
  });

  test('T-21-RUN-20: iOS 실기기 + 빈 Team ID + 입력 끝 → 멈춤 · 실행 0 · 안내 줄 '
      '없음 · 파일 그대로', () async {
    writeTestXcconfig(root);
    final xcconfig = File(buildTestXcconfigPath(root));
    final List<int> before = xcconfig.readAsBytesSync();
    final harness = _Harness(root, const <String?>['y', ''])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildIosDevice(),
      ], iosDeviceId);

    expect(await harness.run(), wizardExitStopped, reason: harness.output);
    expect(harness.countRuns(iosDeviceId), 0);
    expect(harness.output, isNot(contains(RunStep.quitLine)));
    expect(xcconfig.readAsBytesSync(), before);
    expect(harness.context.session.appleTeamId, isNull);
  });

  test('T-21-RUN-21: iOS 실기기 + 빈 Team ID + 형식 3회 틀림 → 멈춤 · 실행 0 · '
      '안내 줄 없음 · 파일 그대로', () async {
    writeTestXcconfig(root);
    final xcconfig = File(buildTestXcconfigPath(root));
    final List<int> before = xcconfig.readAsBytesSync();
    final harness =
        _Harness(root, const <String?>['y', '', 'team', 'teamid1234', 'TEAM'])
          ..registerDeviceLaunchFlow(<Map<String, Object?>>[
            buildIosDevice(),
          ], iosDeviceId);

    expect(await harness.run(), wizardExitStopped, reason: harness.output);
    expect(harness.countRuns(iosDeviceId), 0);
    expect(harness.output, isNot(contains(RunStep.quitLine)));
    expect(xcconfig.readAsBytesSync(), before);
    expect(harness.context.session.appleTeamId, isNull);
    expect(countText(harness.output, 'Apple Team ID 형식이 맞지 않습니다'), 3);
  });

  test('T-21-RUN-22: iOS 실기기 + xcconfig 에 DEVELOPMENT_TEAM 줄 없음 → 묻지 '
      '않고 실패 줄 · 멈춤 · 실행 0 · 파일 그대로', () async {
    final xcconfig = File(buildTestXcconfigPath(root))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('FLAVOR = dev\n');
    final List<int> before = xcconfig.readAsBytesSync();
    final harness = _Harness(root, const <String?>['y', ''])
      ..registerDeviceLaunchFlow(<Map<String, Object?>>[
        buildIosDevice(),
      ], iosDeviceId);

    expect(await harness.run(), wizardExitStopped, reason: harness.output);
    expect(harness.output, contains('실패 — 실행하지 못했습니다 — ConfigEditException: '));
    expect(harness.output, contains('DEVELOPMENT_TEAM 변수가 없습니다'));
    expect(countTeamIdAsks(harness.screen), 0);
    expect(harness.countRuns(iosDeviceId), 0);
    expect(harness.output, isNot(contains(RunStep.quitLine)));
    expect(xcconfig.readAsBytesSync(), before);
  });

  test('T-21-RUN-23: 실행 계획의 Team ID 괄호 줄은 flavor xcconfig 경로를 쓰고 '
      '안내 괄호 줄 바로 앞이다', () {
    final WizardContext dev = buildTestContext(projectRoot: root);
    final WizardContext stg = buildTestContext(
      projectRoot: root,
      flavor: Flavor.stg,
    );

    expect(
      RunStep.buildTeamIdPlanNote(dev),
      '(iOS 실기기를 고르고 ios/Flutter/dev.xcconfig 의 DEVELOPMENT_TEAM 이 '
      '비었거나 형식에 맞지 않으면 앱을 띄우기 전에 Apple Team ID 를 묻고 그 '
      '파일에 씁니다)',
    );
    expect(
      RunStep.buildTeamIdPlanNote(stg),
      '(iOS 실기기를 고르고 ios/Flutter/stg.xcconfig 의 DEVELOPMENT_TEAM 이 '
      '비었거나 형식에 맞지 않으면 앱을 띄우기 전에 Apple Team ID 를 묻고 그 '
      '파일에 씁니다)',
    );
    for (final context in <WizardContext>[dev, stg]) {
      final List<String> lines = RunStep.buildLaunchPlanLines(
        context,
        guideNote: '(안내)',
      );
      final int guide = lines.indexOf('(안내)');
      expect(guide, greaterThan(0));
      expect(lines[guide - 1], RunStep.buildTeamIdPlanNote(context));
    }
  });
}
