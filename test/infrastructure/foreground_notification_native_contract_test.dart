// 앱이 보이는 동안 온 푸시 자리의 iOS 절반을 소스 글자로 고정한다.
//
// 킷에는 iOS 단위 시험이 없어 Swift · Xcode 프로젝트 파일을 글자로 읽는다.
//
// T-40-NATIVE-01: Swift 채널 이름 · 메서드가 Dart 상수와 같다.
// T-40-NATIVE-02: 알림 delegate 는 플러그인 등록 줄 앞에서 한 번 달고, 새 Swift
//   파일은 Xcode 프로젝트에 4줄로 등록돼 있다.
// T-40-NATIVE-03: 킷이 기대는 firebase_messaging 내부 셋(표시 옵션 키 · 원래
//   delegate 로 넘김 · scene 이 연결돼 있으면 등록 때 바로 설치)이 lock 판 소스에
//   있다(유지보수자 트리 전용).
// T-40-NATIVE-04: 알림 delegate 자리가 비어 있을 때만 단다.
// T-40-NATIVE-05: 기다리는 시간은 1초이고, 지나면 띄운다고 답하며, 한 푸시에 한
//   번만 답한다(답했다는 표지는 거짓에서 시작한다). 알림을 누른 응답은 구현하지
//   않는다.
// T-40-NATIVE-06: FCM 이 아닌 알림과 채널이 없는 때에도 답하고(그 앞에 다른
//   갈래는 없다), 답은 플러그인이 저장한 표시 옵션 셋을 그대로 옮긴 값이며,
//   delegate 자리를 보기 전에 채널을 새로 만든다(엔진이 바뀌면 옛 채널은 답하지
//   않는다).
// T-40-NATIVE-07: 알림 delegate 객체와 채널은 강하게 쥔다.
// T-40-NATIVE-08: Swift 파일의 로그는 고정 글자 한 줄뿐이다(푸시 값을 남기지 않는다).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_starter_kit/features/notifications/application/foreground_notification_channel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/planning_docs.dart';
import '../helpers/source_text.dart';

/// 알림 delegate Swift 파일 경로.
const _gatePath = 'ios/Runner/ForegroundNotificationGate.swift';

/// 앱 delegate Swift 파일 경로.
const _appDelegatePath = 'ios/Runner/AppDelegate.swift';

/// Xcode 프로젝트 파일 경로.
const _pbxprojPath = 'ios/Runner.xcodeproj/project.pbxproj';

/// 플러그인 패키지 안 iOS 소스 경로.
const _pluginSourcePath =
    'ios/firebase_messaging/Sources/firebase_messaging/FLTFirebaseMessagingPlugin.m';

/// 주석을 걷어 낸 Swift 소스를 읽는다.
String _readSwift(String path) =>
    stripBlockComments(stripSlashComments(readTrackedFile(path)));

/// lock 판 firebase_messaging 의 iOS 소스를 읽는다.
String _readPluginSource() {
  final packageConfig =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final Map<String, dynamic> plugin =
      (packageConfig['packages'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((package) => package['name'] == 'firebase_messaging');
  // rootUri 는 끝 `/` 가 없다 — 붙이지 않으면 resolve 가 마지막 segment
  // (패키지 디렉터리)를 대체한다.
  final rawRoot = plugin['rootUri'] as String;
  final Uri rootUri = Uri.parse(rawRoot.endsWith('/') ? rawRoot : '$rawRoot/');
  final Uri root = rootUri.isAbsolute
      ? rootUri
      : Directory('.dart_tool').absolute.uri.resolveUri(rootUri);
  return File.fromUri(root.resolve(_pluginSourcePath)).readAsStringSync();
}

void main() {
  group('앱이 보이는 동안 온 푸시 자리 — iOS 소스', () {
    test('T-40-NATIVE-01: Swift 채널 이름 · 메서드가 Dart 상수와 같다', () {
      final String gate = _readSwift(_gatePath);

      expect(
        RegExp(
          'static let channelName = "([^"]+)"',
        ).allMatches(gate).map((match) => match.group(1)),
        <String>[kForegroundNotificationChannelName],
        reason: '이름이 다르면 iPhone 에서 내 함수가 불리지 않고 모두 뜬다',
      );
      expect(
        RegExp(
          r'\.invokeMethod\(\s*"([^"]+)"\s*,\s*arguments: userInfo\s*\)',
        ).allMatches(gate).map((match) => match.group(1)),
        <String>[kForegroundNotificationMethodShouldShow],
        reason: '알림에 실린 값을 넘기지 않으면 함수가 종류를 가리지 못한다',
      );
    });

    test('T-40-NATIVE-02: 플러그인 등록 줄 앞에서 한 번 달고 Xcode 프로젝트에 '
        '4줄로 등록돼 있다', () {
      final String appDelegate = _readSwift(_appDelegatePath);
      const install =
          'ForegroundNotificationGate.shared.install(with: engineBridge.pluginRegistry)';
      const register =
          'GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)';

      // 순서를 보기 전에 두 줄이 각각 하나인지 센다.
      expect(countOccurrences(appDelegate, install), 1);
      expect(countOccurrences(appDelegate, register), 1);
      expect(
        appDelegate.indexOf(install) < appDelegate.indexOf(register),
        isTrue,
        reason: '뒤에 달면 플러그인을 밀어내 알림 수신 · 탭 이동이 끊긴다',
      );

      final List<String> lines = readTrackedFile(_pbxprojPath).split('\n');
      expect(
        lines.where(
          (line) => line.contains('ForegroundNotificationGate.swift'),
        ),
        hasLength(4),
        reason: '빌드 파일 · 파일 참조 · Runner 묶음 · Sources 단계 4줄',
      );
    });

    test(
      'T-40-NATIVE-03: 킷이 기대는 firebase_messaging 내부 셋이 lock 판 소스에 '
      '있다',
      () {
        final String plugin = _readPluginSource();
        final String gate = _readSwift(_gatePath);

        final RegExpMatch? key = RegExp(
          r'kMessagingPresentationOptionsUserDefaults\s*=\s*@"([^"]+)"',
        ).firstMatch(plugin);
        expect(key, isNotNull, reason: '플러그인의 표시 옵션 키를 찾지 못했다');
        expect(
          countOccurrences(gate, 'forKey: "${key!.group(1)}"'),
          1,
          reason: '키가 다르면 iPhone 에서 아무것도 뜨지 않는다',
        );
        expect(
          RegExp(
            r'\[_originalNotificationCenterDelegate\s+userNotificationCenter:center\s+willPresentNotification:notification',
          ).allMatches(plugin).length,
          1,
          reason: '플러그인이 원래 delegate 로 넘기지 않으면 내 함수가 불리지 않는다',
        );
        expect(
          RegExp(
            r'connectedScenes\.count > 0\)\s*\{[^}]*setupNotificationHandlingWithRemoteNotification',
          ).allMatches(plugin).length,
          1,
          reason: '플러그인이 알림 처리를 설치하는 때가 바뀌었다',
        );
      },
      // pub cache 의 플러그인 소스를 읽는 판 대조라 유지보수자 트리에서만 본다.
      skip: skipUnlessMaintainerTree(),
    );

    test('T-40-NATIVE-04: 알림 delegate 자리가 비어 있을 때만 단다', () {
      final String gate = _readSwift(_gatePath);

      expect(countOccurrences(gate, '.delegate = '), 1);
      expect(
        RegExp(
          r'guard center\.delegate == nil else \{ return \}\s*center\.delegate = self',
        ).allMatches(gate).length,
        1,
        reason: '검사가 없으면 내 앱이 먼저 단 알림 delegate 가 경고 없이 끊긴다',
      );
    });

    test('T-40-NATIVE-05: 1초 뒤에는 띄운다고 답하고 한 번만 답하며, 누른 응답은 '
        '구현하지 않는다', () {
      final String gate = _readSwift(_gatePath);

      expect(
        countOccurrences(gate, 'static let answerTimeout: TimeInterval = 1.0'),
        1,
      );
      expect(
        RegExp(
          r'DispatchQueue\.main\.asyncAfter\(deadline: \.now\(\) \+ Self\.answerTimeout\) \{\s*#if DEBUG[^#]*#endif\s*answer\(true\)\s*\}',
        ).allMatches(gate).length,
        1,
        reason: '답이 없으면 OS 가 푸시를 버린다',
      );
      expect(
        RegExp(
          r'var isAnswered = false\s*let answer: \(Bool\) -> Void = \{ shouldShow in\s*'
          r'guard !isAnswered else \{ return \}\s*isAnswered = true\s*completionHandler\(shouldShow \? Self\.savedPresentationOptions\(\) : \[\]\)',
        ).allMatches(gate).length,
        1,
        reason: '처음 값이 참이면 답하지 않아 OS 가 푸시를 버린다',
      );
      expect(countOccurrences(gate, 'answer(result as? Bool ?? true)'), 1);
      // 양성 대조 — 같은 계수가 구현한 메서드는 1을 센다.
      expect(countOccurrences(gate, 'willPresent notification:'), 1);
      expect(countOccurrences(gate, 'didReceive response:'), 0);
    });

    test('T-40-NATIVE-06: FCM 이 아닌 알림에도 답하고 표시 옵션 셋을 그대로 '
        '옮기며, delegate 자리를 보기 전에 채널을 새로 만든다', () {
      final String gate = _readSwift(_gatePath);

      expect(
        RegExp(
          r'withCompletionHandler completionHandler: @escaping \(UNNotificationPresentationOptions\) -> Void\s*\) \{\s*'
          r'let userInfo = notification\.request\.content\.userInfo\s*'
          r'guard userInfo\["gcm\.message_id"\] != nil, let channel else \{\s*completionHandler\(Self\.savedPresentationOptions\(\)\)\s*return\s*\}',
        ).allMatches(gate).length,
        1,
        reason:
            '묻지 않는 알림은 플러그인과 같은 답을 받아야 지금처럼 뜬다 — 메서드 '
            '머리가 바뀌면 내 함수가 불리지 않고, 앞에 답 없는 갈래가 있으면 그 '
            '푸시가 사라진다',
      );
      expect(
        RegExp(r'if saved\["(\w+)"\] as\? Bool == true \{ (options\.[^}]+?) \}')
            .allMatches(gate)
            .map((match) => '${match.group(1)} ${match.group(2)}'),
        <String>[
          'alert options.formUnion([.banner, .list])',
          'badge options.insert(.badge)',
          'sound options.insert(.sound)',
        ],
      );
      expect(
        RegExp(
          r'\{ options\.insert\(\.sound\) \}\s*return options\s*\}',
        ).allMatches(gate).length,
        1,
        reason: '모은 옵션을 그대로 돌려주지 않으면 저장한 대로 뜨지 않는다',
      );
      expect(
        RegExp(
          r'if let messenger = registry\.registrar\(forPlugin: "ForegroundNotificationGate"\)\?\.messenger\(\) \{\s*channel = FlutterMethodChannel\(name: Self\.channelName, binaryMessenger: messenger\)\s*\}\s*let center = UNUserNotificationCenter\.current\(\)\s*guard center\.delegate == nil',
        ).allMatches(gate).length,
        1,
        reason: '채널이 없거나 옛 엔진의 것이면 iPhone 에서 내 함수가 불리지 않는다',
      );
      // 답하는 자리는 둘이다 — 묻지 않는 갈래와 묻는 갈래의 한 번.
      expect(countOccurrences(gate, 'completionHandler('), 2);
      // 돌아가는 자리는 넷이다 — delegate 자리가 찬 때 · 묻지 않는 갈래(답한 뒤) ·
      // 이미 답한 때 · 모은 옵션을 돌려주는 줄.
      expect(
        RegExp(r'\breturn\b').allMatches(gate).length,
        4,
        reason: '답하지 않고 돌아가는 갈래가 늘면 OS 가 그 푸시를 버린다',
      );
    });

    test('T-40-NATIVE-07: 알림 delegate 객체와 채널을 강하게 쥔다', () {
      final String gate = _readSwift(_gatePath);

      // 플러그인은 원래 delegate 를 약하게 잡는다 — shared 가 쥐지 않으면 바로
      // 사라져 내 함수가 불리지 않는다.
      expect(
        countOccurrences(
          gate,
          'static let shared = ForegroundNotificationGate()',
        ),
        1,
        reason: '부를 때마다 새 객체를 만들면 아무도 쥐지 않는다',
      );
      expect(
        countOccurrences(gate, 'private var channel: FlutterMethodChannel?'),
        1,
        reason: '채널을 약하게 잡으면 바로 사라져 묻지 못한다',
      );
    });

    test('T-40-NATIVE-08: Swift 파일의 로그는 고정 글자 한 줄뿐이다', () {
      final String gate = _readSwift(_gatePath);

      expect(
        RegExp(
          r'\b(?:NSLog|print|debugPrint|dump|os_log|Logger)\([^\n]*',
        ).allMatches(gate).map((match) => match.group(0)),
        <String>['NSLog("foreground notification answer timed out") }'],
        reason: '로그에 푸시 값을 실으면 기기 로그에 남는다',
      );
    });
  });
}
