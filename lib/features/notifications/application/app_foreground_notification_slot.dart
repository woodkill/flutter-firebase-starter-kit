// 앱이 보이는 동안 온 푸시 자리의 입력 객체 · 함수 꼴 — 킷 파일이다
// (내 함수는 app_foreground_notification.dart 에 둔다).
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show ProviderListenable;

/// 앱의 provider 를 읽는 함수 꼴이다.
typedef AppForegroundNotificationProviderReader =
    T Function<T>(ProviderListenable<T> provider);

/// 앱이 보이는 동안 온 푸시를 띄울지 정하는 함수가 받는 값이다.
///
/// 지금은 [data] 와 [read] 둘이다. 킷이 나중에 더하는 값은 기본값이 있는
/// 선택 인자로 더한다 — 이 객체를 받는 내 함수는 그대로 컴파일된다.
@immutable
class AppForegroundNotificationInput {
  /// [AppForegroundNotificationInput] 을 생성한다.
  const AppForegroundNotificationInput({
    required this.data,
    required this.read,
  });

  /// 서버가 푸시에 실은 `data` 전체다 — 고칠 수 없는 map 이다.
  ///
  /// 킷은 키 이름을 정하지 않는다. 같은 푸시면 Android 와 iPhone 에서 같은 키 ·
  /// 같은 값이다.
  final Map<String, dynamic> data;

  /// 내 provider 를 읽는 함수 — `input.read(myProvider)` 꼴로 쓴다.
  final AppForegroundNotificationProviderReader read;
}

/// 앱이 보이는 동안 온 푸시를 띄울지 정하는 함수 꼴이다 — 띄우면 true 다.
typedef AppForegroundNotificationDecider =
    bool Function(AppForegroundNotificationInput input);
