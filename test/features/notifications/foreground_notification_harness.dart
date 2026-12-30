// 앱이 보이는 동안 온 푸시 자리의 시험 도구 — 시험용 함수를 넣어 「자리를 채운
// 앱」 을 만들고, iOS 가 띄울지 묻는 호출을 흉내 낸다.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/core/providers/locale_provider.dart';
import 'package:flutter_starter_kit/features/notifications/application/app_foreground_notification_slot.dart';
import 'package:flutter_starter_kit/features/notifications/application/foreground_notification_channel.dart';
import 'package:flutter_starter_kit/features/notifications/application/notification_tap_handler.dart';
import 'package:flutter_starter_kit/features/notifications/data/local_notifications_service.dart';
import 'package:flutter_starter_kit/features/notifications/data/messaging_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/recording_crashlytics.dart';
import 'notification_test_fakes.dart';

/// 화면 상태를 흉내 내는 스위치.
class ForegroundSwitch extends Notifier<bool> {
  @override
  bool build() => false;

  /// 값을 true 로 바꾼다.
  void turnOn() => state = true;
}

/// [ForegroundSwitch] 의 provider.
final foregroundSwitchProvider = NotifierProvider<ForegroundSwitch, bool>(
  ForegroundSwitch.new,
);

/// 탭 핸들러를 깨운 container 와 가짜 묶음.
typedef ForegroundHarness = ({
  ProviderContainer container,
  FakeMessagingService messaging,
  FakeLocalNotificationsService local,
  RecordingCrashlytics crashlytics,
});

/// 띄울지 정하는 함수로 [decider] 를 넣고 탭 핸들러를 깨운다.
Future<ForegroundHarness> startForegroundHarness(
  AppForegroundNotificationDecider decider,
) async {
  final messaging = FakeMessagingService();
  final local = FakeLocalNotificationsService();
  final crashlytics = RecordingCrashlytics();
  final container = ProviderContainer(
    overrides: [
      isFirebaseInitializedProvider.overrideWithValue(true),
      messagingServiceProvider.overrideWithValue(messaging),
      localNotificationsServiceProvider.overrideWithValue(local),
      localeProvider.overrideWith(
        () => FixedLocaleNotifier(const Locale('ko')),
      ),
      crashlyticsServiceProvider.overrideWithValue(crashlytics),
      foregroundNotificationDeciderProvider.overrideWithValue(decider),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(messaging.close);
  container.listen(notificationTapHandlerProvider, (previous, next) {});
  await pumpEventQueue();
  return (
    container: container,
    messaging: messaging,
    local: local,
    crashlytics: crashlytics,
  );
}

/// 앱이 보이는 동안 온 푸시 하나를 흘린다 — 제목 · 본문이 있는 푸시다.
Future<void> receiveForegroundPush(
  ForegroundHarness harness, {
  Map<String, dynamic> data = const <String, dynamic>{},
}) async {
  harness.messaging.foreground.add(
    buildRemoteMessage(title: 'T', body: 'B', data: data),
  );
  await pumpEventQueue();
}

/// iOS 가 채널로 [method] 를 부른 것처럼 보내고 앱의 답을 돌려준다.
///
/// 받는 쪽이 없거나 모르는 메서드면 null 이고, 앱이 오류로 답하면 그
/// [PlatformException] 이다.
Future<Object?> callFromIos(
  Object? arguments, {
  String method = kForegroundNotificationMethodShouldShow,
}) async {
  const codec = StandardMethodCodec();
  final ByteData? reply = await TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .handlePlatformMessage(
        kForegroundNotificationChannelName,
        codec.encodeMethodCall(MethodCall(method, arguments)),
        null,
      );
  if (reply == null) return null;
  try {
    return codec.decodeEnvelope(reply);
  } on PlatformException catch (error) {
    return error;
  }
}
