import AVFoundation
import CoreLocation
import Flutter
import Foundation
import UIKit
import UserNotifications

/// Native iOS Phase 1 telemetry & audio engine:
/// - Continuous background GPS via `CLLocationManager` (`.automotiveNavigation`,
///   `pausesLocationUpdatesAutomatically = false`, blue status pill) requiring ONLY
///   "When In Use" permission during active Manual Mode driving.
/// - Voice alerts with `.duckOthers` so Spotify/music dips without interrupting Google Maps
///   and works cleanly over Apple CarPlay (which blocks third-party notification banners).
/// - Time Sensitive local notifications (`interruptionLevel = .timeSensitive`) to break
///   through iOS Driving Focus when needed.
final class TempoNativeEngine: NSObject, CLLocationManagerDelegate, FlutterStreamHandler, AVSpeechSynthesizerDelegate {
  static let shared = TempoNativeEngine()

  private static let methodChannelName = "si.sekcijsko.app/native_engine"
  private static let eventChannelName = "si.sekcijsko.app/location_stream"

  private let locationManager = CLLocationManager()
  private let speechSynthesizer = AVSpeechSynthesizer()
  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var pendingPermissionResult: FlutterResult?
  private var isTracking = false

  private override init() {
    super.init()
    locationManager.delegate = self
    locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    locationManager.distanceFilter = kCLDistanceFilterNone
    locationManager.activityType = .automotiveNavigation
    locationManager.pausesLocationUpdatesAutomatically = false
    locationManager.showsBackgroundLocationIndicator = true
    speechSynthesizer.delegate = self
  }

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let mChannel = FlutterMethodChannel(
      name: TempoNativeEngine.methodChannelName,
      binaryMessenger: binaryMessenger
    )
    mChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
    self.methodChannel = mChannel

    let eChannel = FlutterEventChannel(
      name: TempoNativeEngine.eventChannelName,
      binaryMessenger: binaryMessenger
    )
    eChannel.setStreamHandler(self)
    self.eventChannel = eChannel
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "checkPermission":
      result(currentPermissionState())

    case "requestPermission":
      let status = currentPermissionState()
      if status == "granted" || status == "serviceDisabled" || status == "deniedForever" {
        result(status)
      } else {
        pendingPermissionResult = result
        // Phase 1 Manual Mode: request ONLY When-In-Use authorization.
        locationManager.requestWhenInUseAuthorization()
        // Request Time Sensitive notification permission asynchronously for Driving Focus alerts.
        UNUserNotificationCenter.current().requestAuthorization(
          options: [.alert, .sound]
        ) { _, _ in }
      }

    case "startManualDrive":
      guard currentPermissionState() == "granted" else {
        result(false)
        return
      }
      locationManager.allowsBackgroundLocationUpdates = true
      locationManager.pausesLocationUpdatesAutomatically = false
      locationManager.showsBackgroundLocationIndicator = true
      locationManager.startUpdatingLocation()
      isTracking = true
      result(true)

    case "stopManualDrive":
      locationManager.stopUpdatingLocation()
      locationManager.allowsBackgroundLocationUpdates = false
      isTracking = false
      result(true)

    case "isManualDriveRunning":
      result(isTracking)

    case "speakAlert":
      let args = call.arguments as? [String: Any]
      let text = args?["text"] as? String ?? ""
      let alsoNotify = args?["timeSensitive"] as? Bool ?? false
      let ok = speakWithDucking(text)
      if alsoNotify && !text.isEmpty {
        postTimeSensitiveNotification(body: text)
      }
      result(ok)

    case "openAppSettings", "openBatterySettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        DispatchQueue.main.async {
          UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
      }
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func currentPermissionState() -> String {
    guard CLLocationManager.locationServicesEnabled() else {
      return "serviceDisabled"
    }
    switch locationManager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways:
      return "granted"
    case .denied, .restricted:
      return "deniedForever"
    case .notDetermined:
      return "denied"
    @unknown default:
      return "denied"
    }
  }

  // MARK: - CLLocationManagerDelegate

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard let pending = pendingPermissionResult else { return }
    let status = manager.authorizationStatus
    if status != .notDetermined {
      pendingPermissionResult = nil
      pending(currentPermissionState())
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let sink = eventSink else { return }
    for loc in locations {
      let payload: [String: Any] = [
        "latitude": loc.coordinate.latitude,
        "longitude": loc.coordinate.longitude,
        "speedMps": max(0.0, loc.speed),
        "headingDeg": loc.course >= 0 ? loc.course : -1.0,
        "accuracyMeters": loc.horizontalAccuracy,
        "timestampMs": Int64(loc.timestamp.timeIntervalSince1970 * 1000.0),
        "provider": "corelocation",
      ]
      DispatchQueue.main.async {
        sink(payload)
      }
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // Keep session alive during tunnel signal dropouts without crashing.
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }

  // MARK: - Audio Ducking & Time Sensitive Alerts

  private func speakWithDucking(_ text: String) -> Bool {
    guard !text.isEmpty else { return false }
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playback,
        mode: .voicePrompt,
        options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers]
      )
      try session.setActive(true)
    } catch {
      return false
    }

    if speechSynthesizer.isSpeaking {
      speechSynthesizer.stopSpeaking(at: .immediate)
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = AVSpeechSynthesisVoice(language: "sl-SI") ?? AVSpeechSynthesisVoice(language: "en-US")
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
    speechSynthesizer.speak(utterance)
    return true
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func postTimeSensitiveNotification(body: String) {
    let content = UNMutableNotificationContent()
    content.title = "TEMPO"
    content.body = body
    content.sound = .default
    if #available(iOS 15.0, *) {
      content.interruptionLevel = .timeSensitive
    }
    let req = UNNotificationRequest(
      identifier: "tempo_alert_\(UUID().uuidString)",
      content: content,
      trigger: nil
    )
    UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
  }
}
