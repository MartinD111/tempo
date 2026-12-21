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
/// - Synthesized sound notification chimes with `.duckOthers` so Spotify/music dips
///   briefly without interrupting Google Maps and works cleanly over Apple CarPlay.
/// - Time Sensitive local notifications (`interruptionLevel = .timeSensitive`) to break
///   through iOS Driving Focus when needed.
final class TempoNativeEngine: NSObject, CLLocationManagerDelegate, FlutterStreamHandler, AVAudioPlayerDelegate {
  static let shared = TempoNativeEngine()

  private static let methodChannelName = "si.sekcijsko.app/native_engine"
  private static let eventChannelName = "si.sekcijsko.app/location_stream"

  private let locationManager = CLLocationManager()
  private var audioPlayer: AVAudioPlayer?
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
      let kind = args?["kind"] as? String ?? "enter"
      let alsoNotify = args?["timeSensitive"] as? Bool ?? false
      let ok = playChimeWithDucking(kind: kind)
      if alsoNotify && !text.isEmpty {
        postTimeSensitiveNotification(body: text, includeSound: !ok)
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

  private func playChimeWithDucking(kind: String) -> Bool {
    let steps: [(freq: Double, durationMs: Int)]
    switch kind {
    case "warning":
      steps = [
        (783.99, 100), // G5
        (0.0, 55),
        (659.25, 100), // E5
        (0.0, 55),
        (783.99, 150), // G5
      ]
    case "exit":
      steps = [
        (659.25, 105), // E5
        (0.0, 35),
        (783.99, 230), // G5
      ]
    default:
      steps = [
        (523.25, 110), // C5
        (0.0, 35),
        (659.25, 220), // E5
      ]
    }

    let wavData = buildChimeWav(steps: steps)
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playback,
        mode: .default,
        options: [.duckOthers, .mixWithOthers]
      )
      try session.setActive(true)

      audioPlayer?.stop()
      let player = try AVAudioPlayer(data: wavData)
      player.delegate = self
      player.prepareToPlay()
      audioPlayer = player
      return player.play()
    } catch {
      return false
    }
  }

  private func buildChimeWav(steps: [(freq: Double, durationMs: Int)]) -> Data {
    let sampleRate = 44100
    let tailSilence = (sampleRate * 30) / 1000
    let totalSamples = steps.reduce(0) { $0 + (sampleRate * $1.durationMs) / 1000 } + tailSilence
    var samples = [Int16](repeating: 0, count: totalSamples)
    var offset = 0
    let amplitude = 0.45 * Double(Int16.max)

    for step in steps {
      let count = (sampleRate * step.durationMs) / 1000
      if step.freq <= 0.0 || count <= 0 {
        offset += count
        continue
      }
      let attackSamples = max(1, min(count / 4, (sampleRate * 12) / 1000))
      let releaseSamples = max(1, min(count / 2, (sampleRate * 45) / 1000))

      for i in 0..<count {
        let t = Double(i) / Double(sampleRate)
        let env: Double
        if i < attackSamples {
          env = Double(i) / Double(attackSamples)
        } else if i >= count - releaseSamples {
          env = Double(count - i) / Double(releaseSamples)
        } else {
          env = 1.0
        }
        let wave = 0.85 * sin(2.0 * Double.pi * step.freq * t)
          + 0.15 * sin(2.0 * Double.pi * step.freq * 2.0 * t)
        samples[offset + i] = Int16(max(Double(Int16.min), min(Double(Int16.max), wave * env * amplitude)))
      }
      offset += count
    }

    let dataSize = UInt32(samples.count * 2)
    let fileSize = UInt32(36) + dataSize
    var data = Data()
    data.reserveCapacity(Int(44 + dataSize))

    func appendASCII(_ s: String) {
      data.append(contentsOf: s.utf8)
    }
    func appendLE32(_ v: UInt32) {
      var le = v.littleEndian
      withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
    func appendLE16(_ v: UInt16) {
      var le = v.littleEndian
      withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    appendASCII("RIFF")
    appendLE32(fileSize)
    appendASCII("WAVE")
    appendASCII("fmt ")
    appendLE32(16)
    appendLE16(1) // PCM
    appendLE16(1) // Mono
    appendLE32(UInt32(sampleRate))
    appendLE32(UInt32(sampleRate * 2))
    appendLE16(2)
    appendLE16(16)
    appendASCII("data")
    appendLE32(dataSize)
    samples.withUnsafeBufferPointer { ptr in
      data.append(UnsafeBufferPointer(
        start: UnsafeRawPointer(ptr.baseAddress!).assumingMemoryBound(to: UInt8.self),
        count: Int(dataSize)
      ))
    }
    return data
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    if audioPlayer === player {
      audioPlayer = nil
    }
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func postTimeSensitiveNotification(body: String, includeSound: Bool) {
    let content = UNMutableNotificationContent()
    content.title = "TEMPO"
    content.body = body
    content.sound = includeSound ? .default : nil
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
