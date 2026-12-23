import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var engine: FlutterEngine?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let launched = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    UNUserNotificationCenter.current().delegate = TempoAlerts.shared
    // Restore opted-in system monitors before any scene or Flutter view exists.
    TempoNativeEngine.shared.restore()
    TempoActivityKit.live.clearLeftovers()
    return launched
  }

  /// One Flutter engine for the whole process, so Dart can run without a
  /// screen and a scene that connects later shows the same session.
  @discardableResult
  func startEngine() -> FlutterEngine {
    if let engine { return engine }
    let engine = FlutterEngine(name: "tempo")
    if !engine.run() { NSLog("Tempo: the Flutter engine did not start") }
    GeneratedPluginRegistrant.register(with: engine)
    TempoNativeEngine.shared.attach(binaryMessenger: engine.binaryMessenger)
    TempoActivityKit.attach(binaryMessenger: engine.binaryMessenger)
    self.engine = engine
    return engine
  }
}
