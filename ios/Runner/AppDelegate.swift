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

    // Attach Apple CarPlay bridge & native CoreLocation/Audio engine.
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TempoNativePlugins")
    if let messenger = registrar?.messenger() {
      CarPlayBridge.shared.attach(binaryMessenger: messenger)
      TempoNativeEngine.shared.attach(binaryMessenger: messenger)
    }
  }
}
