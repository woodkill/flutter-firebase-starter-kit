import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    ForegroundNotificationGate.shared.install(with: engineBridge.pluginRegistry)
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    NaverHostChannel.register(with: engineBridge.pluginRegistry)
  }
}
