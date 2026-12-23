import CoreLocation
import Foundation

/// What the driver's choice and the phone's state allow for the registrations
/// that wake the app. They are dropped only when the driver opts out: nothing
/// could put them back while the app is not running, so a temporary loss (Low
/// Power Mode, location switched off) only pauses them.
enum TempoArming: Equatable {
  case register, pause, remove

  static func plan(optedIn: Bool, eligible: Bool) -> TempoArming {
    guard optedIn else { return .remove }
    return eligible ? .register : .pause
  }
}

/// A volatile per-session buffer. Ending a drive removes every coordinate.
struct TempoCapture {
  typealias Event = [String: Any]
  /// `validating` is a wake that Dart has not yet turned into a drive.
  enum Mode: String { case idle, manual, validating, automatic }
  /// How long a wake may wait for its section. A jam can take long; Dart ends a
  /// hopeless wait much sooner, so this is only the safety net.
  static let maxWake: TimeInterval = 60 * 60
  private(set) var mode = Mode.idle
  private(set) var sessionId = ""
  private var source = ""
  private var sequence = 0
  private var queue: [Event] = []

  /// A drive is going on. A wake still waiting for its section is not one.
  var driving: Bool { mode == .manual || mode == .automatic }

  static func permission(_ status: CLAuthorizationStatus, _ accuracy: CLAccuracyAuthorization)
    -> String
  {
    switch status {
    case .authorizedWhenInUse, .authorizedAlways:
      return accuracy == .fullAccuracy ? "granted" : "approximate"
    case .restricted: return "restricted"
    case .denied: return "deniedForever"
    case .notDetermined: return "denied"
    @unknown default: return "restricted"
    }
  }

  mutating func begin(_ mode: Mode) {
    self = TempoCapture()
    sessionId = UUID().uuidString
    self.mode = mode
    source = mode == .manual ? "manual" : "automatic"
  }

  /// Turns a waiting wake into a drive, keeping its session.
  mutating func promote() -> Bool {
    guard mode == .validating else { return false }
    mode = .automatic
    return true
  }

  private mutating func append(_ payload: Event) -> Event {
    sequence += 1
    var event = payload
    event["version"] = 1
    event["sequence"] = sequence
    event["source"] = source
    event["sessionId"] = sessionId
    if queue.count == 32 { queue.removeFirst() }
    queue.append(event)
    return event
  }

  mutating func record(
    location: CLLocation, now: Date = Date(),
    uptime: TimeInterval = ProcessInfo.processInfo.systemUptime
  ) -> Event {
    // Core Location exposes UTC only. Project sample age onto uptime at delivery.
    let age = now.timeIntervalSince(location.timestamp)
    return append([
      "kind": "fix", "provider": "corelocation",
      "latitude": location.coordinate.latitude, "longitude": location.coordinate.longitude,
      "speedMps": location.speed, "headingDeg": location.course,
      "accuracyMeters": location.horizontalAccuracy,
      "timestampMs": Int64(location.timestamp.timeIntervalSince1970 * 1000),
      "receivedMs": Int64(now.timeIntervalSince1970 * 1000),
      "monotonicMs": Int64((uptime - age) * 1000),
    ])
  }

  mutating func end() -> Event {
    mode = .idle
    queue.removeAll()
    return append(["kind": "stopped", "receivedMs": Int64(Date().timeIntervalSince1970 * 1000)])
  }

  func after(_ number: Int) -> [Event] {
    queue.filter { ($0["sequence"] as? Int ?? 0) > number }
  }
}
