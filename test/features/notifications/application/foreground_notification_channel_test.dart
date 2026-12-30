// iOS 가 띄울지 묻는 통로 — 채널 응답 · data 거르기 · 등록과 해제를 고정한다.
import 'package:flutter/foundation.dart';
import 'package:flutter_starter_kit/features/notifications/application/app_foreground_notification_slot.dart';
import 'package:flutter_starter_kit/features/notifications/application/foreground_notification_channel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../foreground_notification_harness.dart';

/// iOS 알림의 `userInfo` 를 흉내 낸다 — 서버가 실은 [data] 에 예약 키를 더한다.
Map<Object?, Object?> _buildUserInfo(Map<String, Object?> data) =>
    <Object?, Object?>{
      'aps': <Object?, Object?>{
        'alert': <Object?, Object?>{'title': 'T', 'body': 'B'},
      },
      'gcm.message_id': 'mid-1',
      'google.c.a.e': '1',
      ...data,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    // 받는 쪽이 다음 시험으로 새지 않게 놓는다 — 시험마다 스스로 등록한 것만 본다.
    kForegroundNotificationChannel.setMethodCallHandler(null);
  });

  group('iOS 가 띄울지 묻는 통로', () {
    test('T-40-IOS-01: 채널이 물으면 내 함수의 답(false · true)이 그대로 '
        '돌아간다', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await startForegroundHarness(
        (input) => input.data['kind'] != 'achievement',
      );

      expect(
        await callFromIos(
          _buildUserInfo(<String, Object?>{'kind': 'achievement'}),
        ),
        isFalse,
      );
      expect(
        await callFromIos(_buildUserInfo(<String, Object?>{'kind': 'news'})),
        isTrue,
      );
    });

    test('T-40-IOS-02: 함수가 던지거나 인자가 map 이 아니면 띄운다고 답하고, '
        '던진 오류는 한 번 남는다', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      var calls = 0;
      final harness = await startForegroundHarness((input) {
        calls++;
        throw StateError('secret-40');
      });

      expect(await callFromIos('not a map'), isTrue);
      expect(calls, 0);

      expect(await callFromIos(_buildUserInfo(<String, Object?>{})), isTrue);
      expect(await callFromIos(_buildUserInfo(<String, Object?>{})), isTrue);
      expect(calls, 2);
      expect(harness.crashlytics.reasons, <String?>[
        'app_foreground_notification_decider',
      ]);
    });

    test('T-40-IOS-03: userInfo 에서 예약 키만 빠지고 서버가 실은 키 · 값은 '
        '그대로 남는다', () {
      final kept = <String, Object?>{
        'kind': 'news',
        'route': '/settings',
        'message_id': 'custom-mid',
        'to': 'custom-to',
        'googled': 'g',
        'gcm': 'c',
        'from_user': 'u',
        'nested': <Object?, Object?>{
          'list': <Object?>[1, 'x'],
        },
      };
      final userInfo = <Object?, Object?>{
        ...kept,
        'google.c.fid': 'x',
        'gcm.message_id': 'mid-1',
        'aps': <Object?, Object?>{'badge': 1},
        'fcm_options': <Object?, Object?>{'image': 'i'},
        'from': '1234',
        'message_type': 'mt',
        'collapse_key': 'ck',
        7: 'not a string key',
      };

      expect(collectForegroundNotificationData(userInfo), kept);
    });

    test('T-40-IOS-04: 채널은 iOS 에서만 받고 container 를 닫으면 받지 '
        '않는다', () async {
      final android = await startForegroundHarness((input) => false);
      expect(await callFromIos(_buildUserInfo(<String, Object?>{})), isNull);
      android.container.dispose();

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final ios = await startForegroundHarness((input) => false);
      expect(await callFromIos(_buildUserInfo(<String, Object?>{})), isFalse);
      expect(
        await callFromIos(
          _buildUserInfo(<String, Object?>{}),
          method: 'unknownMethod',
        ),
        isNull,
      );

      ios.container.dispose();
      expect(await callFromIos(_buildUserInfo(<String, Object?>{})), isNull);
    });

    test('T-40-IOS-05: iOS 에서 onMessage 로 온 같은 푸시로는 다시 묻지 않고 '
        '로컬 알림도 띄우지 않는다', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      var calls = 0;
      final harness = await startForegroundHarness((input) {
        calls++;
        return true;
      });

      await callFromIos(_buildUserInfo(<String, Object?>{'kind': 'news'}));
      expect(calls, 1);

      await receiveForegroundPush(
        harness,
        data: <String, dynamic>{'kind': 'news'},
      );
      expect(calls, 1);
      expect(harness.local.shown, isEmpty);
    });

    test('T-40-IOS-06: 같은 푸시면 Android 와 iOS 에서 함수가 같은 data 를 '
        '받는다', () async {
      final received = <AppForegroundNotificationInput>[];
      bool record(AppForegroundNotificationInput input) {
        received.add(input);
        return true;
      }

      const data = <String, dynamic>{'kind': 'news', 'route': '/settings'};
      final android = await startForegroundHarness(record);
      await receiveForegroundPush(android, data: data);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await startForegroundHarness(record);
      await callFromIos(_buildUserInfo(data));

      expect(received, hasLength(2));
      expect(received.first.data, data);
      expect(received.last.data, received.first.data);
      expect(() => received.last.data['kind'] = 'x', throwsUnsupportedError);
    });
  });
}
