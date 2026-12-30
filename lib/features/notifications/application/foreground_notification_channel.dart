// 앱이 보이는 동안 온 푸시를 띄울지 iOS 가 묻는 통로 — 킷 파일이다
// (내 함수는 app_foreground_notification.dart 에 둔다).
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'app_foreground_notification.dart';
import 'app_foreground_notification_slot.dart';

part 'foreground_notification_channel.g.dart';

/// 띄울지 묻는 채널 이름 — Swift `ForegroundNotificationGate.channelName` 과 같은
/// 문자열이어야 한다(소스 계약 시험이 잠근다).
const String kForegroundNotificationChannelName =
    'com.slimpumpkin.flutter_starter_kit/foreground_notification';

/// iOS 가 띄울지 묻는 메서드 이름 — Swift 와 같은 문자열이어야 한다.
const String kForegroundNotificationMethodShouldShow = 'shouldShow';

/// iOS `ForegroundNotificationGate` 가 부르고 앱이 답하는 채널이다.
const MethodChannel kForegroundNotificationChannel = MethodChannel(
  kForegroundNotificationChannelName,
);

/// 띄울지 정하는 함수가 던졌을 때의 오류 보고 reason 이다.
const String kForegroundNotificationDeciderErrorReason =
    'app_foreground_notification_decider';

/// 앱이 보이는 동안 온 푸시를 띄울지 정하는 함수를 돌려준다.
///
/// 사용자 파일의 [shouldShowAppForegroundNotification] 이다. 킷 시험은 이
/// provider 를 override 해 시험용 함수를 넣는다.
@Riverpod(keepAlive: true)
AppForegroundNotificationDecider foregroundNotificationDecider(Ref ref) =>
    shouldShowAppForegroundNotification;

/// iOS 알림의 [userInfo] 에서 서버가 실은 `data` 만 남긴다.
///
/// Android `RemoteMessage.data` 가 빼는 예약 키와 iOS 에만 있는 `aps` ·
/// `fcm_options` 를 뺀다 — 같은 푸시면 두 플랫폼의 `data` 가 같다. 값은 바꾸지
/// 않는다.
Map<String, dynamic> collectForegroundNotificationData(
  Map<Object?, Object?> userInfo,
) => <String, dynamic>{
  for (final MapEntry<Object?, Object?>(:key, :value) in userInfo.entries)
    if (key is String && !_isReservedKey(key)) key: value,
};

/// 값이 정확히 같으면 빼는 예약 키다.
const Set<String> _reservedKeys = <String>{
  'aps',
  'fcm_options',
  'from',
  'message_type',
  'collapse_key',
};

/// 이 글자로 시작하면 빼는 예약 키 머리다.
const List<String> _reservedKeyPrefixes = <String>['google.', 'gcm.'];

/// [key] 가 FCM · iOS 가 쓰는 예약 키면 true 다.
bool _isReservedKey(String key) =>
    _reservedKeys.contains(key) || _reservedKeyPrefixes.any(key.startsWith);
