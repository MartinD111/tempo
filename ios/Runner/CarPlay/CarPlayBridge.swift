import Flutter
import Foundation

struct CarPlayTelemetry {
  var phase: String = "standby"
  var status: String = "idle"
  var gpsLabel: String = "Iščem GPS..."
  var inTunnel: Bool = false
  var currentSpeedKmh: Int = 0
  var averageSpeedKmh: Int = 0
  var sectionHighway: String = ""
  var sectionName: String = ""
  var sectionLengthKm: String = ""
  var speedLimitKmh: Int = 0
  var pacingLabel: String = "Pripravljenost · ni aktivnega odseka"
  var remainingKmText: String = ""
  var remainingTimeText: String = ""
  var progressPercent: Int = 0
  var approachText: String = ""
  var isOverLimit: Bool = false
}

struct CarPlaySectionItem {
  let id: String
  let highway: String
  let name: String
  let direction: String
  let speedLimitKmh: Int
  let lengthKm: Double
}

extension Notification.Name {
  static let carPlayTelemetryDidUpdate = Notification.Name("si.sekcijsko.carPlayTelemetryDidUpdate")
  static let carPlaySectionsDidUpdate = Notification.Name("si.sekcijsko.carPlaySectionsDidUpdate")
}

/// Receives live telemetry and Slovenian highway sections from Flutter's
/// `si.sekcijsko.app/car_bridge` MethodChannel and broadcasts updates to [CarPlaySceneDelegate].
final class CarPlayBridge {
  static let shared = CarPlayBridge()
  static let channelName = "si.sekcijsko.app/car_bridge"

  private var channel: FlutterMethodChannel?
  private(set) var telemetry = CarPlayTelemetry()
  private(set) var sections: [CarPlaySectionItem] = []

  private init() {}

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let methodChannel = FlutterMethodChannel(
      name: CarPlayBridge.channelName,
      binaryMessenger: binaryMessenger
    )
    methodChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      switch call.method {
      case "updateTelemetry":
        if let dict = call.arguments as? [String: Any] {
          self.applyTelemetry(dict)
        }
        result(nil)
      case "updateSections":
        if let dict = call.arguments as? [String: Any],
           let list = dict["sections"] as? [[String: Any]] {
          self.applySections(list)
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = methodChannel
  }

  private func applyTelemetry(_ dict: [String: Any]) {
    let updated = CarPlayTelemetry(
      phase: dict["phase"] as? String ?? "standby",
      status: dict["status"] as? String ?? "idle",
      gpsLabel: dict["gpsLabel"] as? String ?? "Iščem GPS...",
      inTunnel: dict["inTunnel"] as? Bool ?? false,
      currentSpeedKmh: (dict["currentSpeedKmh"] as? NSNumber)?.intValue ?? 0,
      averageSpeedKmh: (dict["averageSpeedKmh"] as? NSNumber)?.intValue ?? 0,
      sectionHighway: dict["sectionHighway"] as? String ?? "",
      sectionName: dict["sectionName"] as? String ?? "",
      sectionLengthKm: dict["sectionLengthKm"] as? String ?? "",
      speedLimitKmh: (dict["speedLimitKmh"] as? NSNumber)?.intValue ?? 0,
      pacingLabel: dict["pacingLabel"] as? String ?? "Pripravljenost · ni aktivnega odseka",
      remainingKmText: dict["remainingKmText"] as? String ?? "",
      remainingTimeText: dict["remainingTimeText"] as? String ?? "",
      progressPercent: (dict["progressPercent"] as? NSNumber)?.intValue ?? 0,
      approachText: dict["approachText"] as? String ?? "",
      isOverLimit: dict["isOverLimit"] as? Bool ?? false
    )
    DispatchQueue.main.async {
      self.telemetry = updated
      NotificationCenter.default.post(name: .carPlayTelemetryDidUpdate, object: nil)
    }
  }

  private func applySections(_ list: [[String: Any]]) {
    let parsed: [CarPlaySectionItem] = list.map { dict in
      CarPlaySectionItem(
        id: dict["id"] as? String ?? "",
        highway: dict["highway"] as? String ?? "",
        name: dict["name"] as? String ?? "",
        direction: dict["direction"] as? String ?? "",
        speedLimitKmh: (dict["speedLimitKmh"] as? NSNumber)?.intValue ?? 100,
        lengthKm: (dict["lengthKm"] as? NSNumber)?.doubleValue ?? 0.0
      )
    }
    DispatchQueue.main.async {
      self.sections = parsed
      NotificationCenter.default.post(name: .carPlaySectionsDidUpdate, object: nil)
    }
  }
}
