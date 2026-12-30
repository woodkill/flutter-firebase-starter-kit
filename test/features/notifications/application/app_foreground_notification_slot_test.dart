// 앱이 보이는 동안 온 푸시 자리 — Android 경로 · 던질 때 · 입력 값을 고정한다.
//
// 킷 시험은 사용자 파일의 값에 기대지 않는다 — 시험용 함수를 넣어 「자리를 채운
// 앱」 을 만든다.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/features/notifications/application/app_foreground_notification_slot.dart';
import 'package:flutter_test/flutter_test.dart';

import '../foreground_notification_harness.dart';
import '../notification_test_fakes.dart';

/// 안쪽 provider 가 오류를 던질 때 쓰는 스택.
final StackTrace _thrownStack = StackTrace.current;

/// 안쪽 provider 가 던지는 두 단 사슬 — 읽으면 겹으로 감싼 오류가 온다.
final Provider<int> _throwingProvider = Provider<int>(
  (ref) => Error.throwWithStackTrace(StateError('secret-40'), _thrownStack),
);

/// [_throwingProvider] 를 지켜보는 바깥 provider.
final Provider<bool> _chainedProvider = Provider<bool>(
  (ref) => ref.watch(_throwingProvider) > 0,
);

/// 이 시험 동안 debug 콘솔에 찍히는 줄을 모은다.
List<String> _capturePrinted() {
  final printed = <String>[];
  final DebugPrintCallback saved = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) =>
      printed.add(message ?? '');
  addTearDown(() => debugPrint = saved);
  return printed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('앱이 보이는 동안 온 푸시 자리 — Android', () {
    test('T-40-ANDROID-01: 함수가 띄운다고 답하면 한 번 묻고 로컬 알림 1개를 '
        '띄운다', () async {
      var calls = 0;
      final harness = await startForegroundHarness((input) {
        calls++;
        return true;
      });

      await receiveForegroundPush(
        harness,
        data: <String, dynamic>{'route': '/settings', 'kind': 'news'},
      );

      expect(calls, 1);
      expect(harness.local.shown, <ShownNotification>[
        (title: 'T', body: 'B', route: '/settings'),
      ]);
    });

    test('T-40-ANDROID-02: 띄우지 않는다고 답한 종류는 로컬 알림 0 · 다른 종류는 '
        '1', () async {
      final harness = await startForegroundHarness(
        (input) => input.data['kind'] != 'achievement',
      );

      await receiveForegroundPush(
        harness,
        data: <String, dynamic>{'kind': 'achievement'},
      );
      expect(harness.local.shown, isEmpty);

      // 양성 대조 — 같은 함수 · 같은 가짜가 다른 종류에서는 1을 센다.
      await receiveForegroundPush(
        harness,
        data: <String, dynamic>{'kind': 'news'},
      );
      expect(harness.local.shown, hasLength(1));
    });

    test('T-40-ANDROID-03: 제목 · 본문이 없는 data 전용 메시지에는 묻지 '
        '않는다', () async {
      var calls = 0;
      final harness = await startForegroundHarness((input) {
        calls++;
        return true;
      });

      harness.messaging.foreground.add(
        buildRemoteMessage(data: <String, dynamic>{'kind': 'news'}),
      );
      await pumpEventQueue();
      expect(calls, 0);
      expect(harness.local.shown, isEmpty);

      // 양성 대조 — 띄울 것이 있는 푸시에는 묻는다.
      await receiveForegroundPush(harness);
      expect(calls, 1);
    });
  });

  group('앱이 보이는 동안 온 푸시 자리 — 던질 때', () {
    test('T-40-THROW-01: 함수가 던지면 띄우고 오류 보고는 두 번 던져도 한 '
        '번이다', () async {
      var calls = 0;
      final harness = await startForegroundHarness((input) {
        calls++;
        throw StateError('secret-40');
      });

      await receiveForegroundPush(harness);
      expect(harness.local.shown, hasLength(1));
      expect(harness.crashlytics.reasons, <String?>[
        'app_foreground_notification_decider',
      ]);

      await receiveForegroundPush(harness);
      expect(calls, 2);
      expect(harness.local.shown, hasLength(2));
      expect(harness.crashlytics.reasons, hasLength(1));
    });

    test('T-40-THROW-02: 오류 보고는 치명적이지 않은 오류로 한 번 가고, 원인 타입만 '
        '남으며 data 값 · 오류 문구가 없다', () async {
      final List<String> printed = _capturePrinted();
      final harness = await startForegroundHarness(
        (input) => throw FormatException('secret-40 ${input.data['kind']}'),
      );

      await receiveForegroundPush(
        harness,
        data: <String, dynamic>{'kind': 'secret-kind'},
      );

      expect(harness.crashlytics.fatals, <bool>[false]);
      final Object recorded = harness.crashlytics.errors.single;
      expect(recorded, isA<StateError>());
      expect(recorded.toString(), contains('FormatException'));
      expect(recorded.toString(), isNot(contains('secret-40')));
      expect(recorded.toString(), isNot(contains('secret-kind')));
      // debug 콘솔 줄도 원인 타입만 싣는다.
      expect(printed.where((line) => line.contains('decider failed')), <String>[
        'foreground notification decider failed: FormatException',
      ]);
      // 다른 줄에도 data 값 · 오류 문구가 없다.
      expect(printed.where((line) => line.contains('secret')), isEmpty);
    });

    test('T-40-THROW-03: 읽은 provider 가 겹으로 감싼 오류도 가장 안쪽 원인 '
        '타입과 그 스택으로 남긴다', () async {
      final harness = await startForegroundHarness(
        (input) => input.read(_chainedProvider),
      );

      await receiveForegroundPush(harness);

      expect(harness.local.shown, hasLength(1));
      final text = harness.crashlytics.errors.single.toString();
      expect(text, contains('decider failed: StateError'));
      expect(text, isNot(contains('ProviderException')));
      expect(text, isNot(contains('secret-40')));
      expect(harness.crashlytics.stacks.single, same(_thrownStack));
    });

    test('T-40-THROW-04: iPhone 이 물을 때도 debug 콘솔에는 원인 타입만 남고 data '
        '값 · 오류 문구가 없다', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final List<String> printed = _capturePrinted();
      await startForegroundHarness(
        (input) => throw FormatException('secret-40 ${input.data['kind']}'),
      );

      await callFromIos(<Object?, Object?>{'kind': 'secret-kind'});

      // 양성 대조 — 물음이 함수까지 갔고 콘솔 줄을 모았다.
      expect(printed.where((line) => line.contains('decider failed')), <String>[
        'foreground notification decider failed: FormatException',
      ]);
      expect(printed.where((line) => line.contains('secret')), isEmpty);
    });
  });

  group('앱이 보이는 동안 온 푸시 자리 — 입력', () {
    test('T-40-INPUT-01: 함수는 메시지의 data 전체를 고칠 수 없는 map 으로 '
        '받는다', () async {
      final received = <AppForegroundNotificationInput>[];
      final harness = await startForegroundHarness((input) {
        received.add(input);
        return true;
      });

      await receiveForegroundPush(
        harness,
        data: <String, dynamic>{'route': '/settings', 'kind': 'news', 'n': '1'},
      );

      final Map<String, dynamic> data = received.single.data;
      expect(data, <String, dynamic>{
        'route': '/settings',
        'kind': 'news',
        'n': '1',
      });
      expect(() => data['route'] = '/', throwsUnsupportedError);
      expect(harness.local.shown.single.route, '/settings');
    });

    test('T-40-INPUT-02: input.read 는 부를 때마다 지금 provider 값을 '
        '읽는다', () async {
      final harness = await startForegroundHarness(
        (input) => !input.read(foregroundSwitchProvider),
      );

      await receiveForegroundPush(harness);
      expect(harness.local.shown, hasLength(1));

      harness.container.read(foregroundSwitchProvider.notifier).turnOn();
      await receiveForegroundPush(harness);
      expect(harness.local.shown, hasLength(1));
    });
  });
}
