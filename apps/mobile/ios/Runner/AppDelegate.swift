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
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "slotswap/festival", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      let app = UIApplication.shared
      guard call.method == "setIcon" else { result(FlutterMethodNotImplemented); return }
      guard app.supportsAlternateIcons else {
        result(FlutterError(code: "icon", message: "Alternate icons unavailable", details: nil))
        return
      }
      let icon = (call.arguments as? String).map { "Festival_" + $0 }
      guard app.alternateIconName != icon else { result(nil); return }
      app.setAlternateIconName(icon) { error in
        DispatchQueue.main.async {
          if let error {
            result(FlutterError(code: "icon", message: error.localizedDescription, details: nil))
          } else {
            result(nil)
          }
        }
      }
    }
  }
}
