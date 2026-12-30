import Flutter
import UIKit
import UserNotifications

/// 앱이 보이는 동안 온 푸시를 띄울지 Dart 의 내 함수에 묻고 그 답을 OS 에 넘기는
/// 알림 delegate 다.
///
/// - firebase_messaging 플러그인보다 먼저 단다 — 플러그인은 등록될 때 이 객체를
///   「원래 delegate」 로 기억하고 OS 의 「띄울까」 질문(`willPresent`)을 넘긴다.
///   플러그인은 약하게 잡으므로 [shared] 가 수명을 쥔다.
/// - 내 앱이 먼저 단 알림 delegate 가 있으면 달지 않는다 — 그 앱에서는 iPhone 에서
///   내 함수를 묻지 않고 지금처럼 모두 뜬다.
/// - 알림을 누른 응답(`didReceive`)은 구현하지 않는다 — 플러그인이 스스로 처리한다.
/// - OS 는 답을 받지 못한 푸시를 버린다. 그래서 모든 갈래가 한 번씩 답하고, Dart 의
///   답이 [answerTimeout] 안에 오지 않으면 「띄움」 으로 답한다.
final class ForegroundNotificationGate: NSObject, UNUserNotificationCenterDelegate {
  static let shared = ForegroundNotificationGate()

  /// Dart `kForegroundNotificationChannelName` 과 **같은 문자열**이어야 한다 (소스 계약 시험이 잠근다).
  static let channelName = "com.slimpumpkin.flutter_starter_kit/foreground_notification"

  /// Dart 의 답을 기다리는 시간(초) — 지나면 띄운다.
  static let answerTimeout: TimeInterval = 1.0

  private var channel: FlutterMethodChannel?

  /// Dart 에 묻는 통로를 만들고 알림 delegate 로 단다.
  ///
  /// `AppDelegate.didInitializeImplicitFlutterEngine` 이 엔진이 만들어질 때마다
  /// `GeneratedPluginRegistrant` 바로 앞에서 부른다 — 뒤에 달면 플러그인을 밀어내
  /// 알림 수신 · 탭 이동이 끊긴다.
  func install(with registry: FlutterPluginRegistry) {
    // 통로는 부를 때마다 새로 만든다 — scene 이 끊겼다 다시 붙으면 새 엔진으로 다시
    // 불리고, 옛 엔진의 통로는 답하지 않는다.
    if let messenger = registry.registrar(forPlugin: "ForegroundNotificationGate")?.messenger() {
      channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    }
    let center = UNUserNotificationCenter.current()
    guard center.delegate == nil else { return }
    center.delegate = self
  }

  /// 앱이 보이는 동안 온 알림을 띄울지 답한다.
  ///
  /// FCM 이 아닌 알림에는 묻지 않고 플러그인과 같은 답을 준다.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let userInfo = notification.request.content.userInfo
    guard userInfo["gcm.message_id"] != nil, let channel else {
      completionHandler(Self.savedPresentationOptions())
      return
    }
    var isAnswered = false
    let answer: (Bool) -> Void = { shouldShow in
      guard !isAnswered else { return }
      isAnswered = true
      // 표시 옵션은 답할 때 읽는다 — 앱을 처음 켠 순간에는 묻는 동안 저장된다.
      completionHandler(shouldShow ? Self.savedPresentationOptions() : [])
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerTimeout) {
      #if DEBUG
        if !isAnswered { NSLog("foreground notification answer timed out") }
      #endif
      answer(true)
    }
    channel.invokeMethod("shouldShow", arguments: userInfo) { result in
      answer(result as? Bool ?? true)
    }
  }

  /// 플러그인이 저장한 표시 옵션을 읽는다 — 이 delegate 가 없을 때와 같은 답이다.
  private static func savedPresentationOptions() -> UNNotificationPresentationOptions {
    let saved =
      UserDefaults.standard.dictionary(forKey: "flutter_firebase_messaging_presentation_options")
      ?? [:]
    var options: UNNotificationPresentationOptions = []
    if saved["alert"] as? Bool == true { options.formUnion([.banner, .list]) }
    if saved["badge"] as? Bool == true { options.insert(.badge) }
    if saved["sound"] as? Bool == true { options.insert(.sound) }
    return options
  }
}
