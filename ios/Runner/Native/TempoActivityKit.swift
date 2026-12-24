import ActivityKit
import Flutter
import UIKit

/// The real card. Everything that can fail here is logged and dropped.
@MainActor
final class TempoActivityKit: TempoActivitySystem {
  static let live = TempoLiveActivity(TempoActivityKit())
  /// Dart repeats an unchanged view every 5 seconds. After three missed ones
  /// the card must not pass an old speed off as current.
  private static let freshness: TimeInterval = 15
  private static let resultStays: TimeInterval = 60

  private var activity: Activity<TempoActivityAttributes>?

  static func attach(binaryMessenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "si.sekcijsko.app/car_bridge", binaryMessenger: binaryMessenger)
      .setMethodCallHandler { call, result in
        let view = TempoCarView(map: call.arguments as? [String: Any])
        switch call.method {
        case "update":
          if let view { live.update(view) }
          result(nil)
        case "end":
          live.end(view)
          result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      }
  }

  var canStart: Bool {
    #if TEMPO_CAR_TEST
      if TempoCarTest.ready != nil { return true }
    #endif
    return UIApplication.shared.connectedScenes.contains {
      $0.activationState == .foregroundActive
    }
  }

  var dismissed: Bool { activity?.activityState == .dismissed }

  func start(_ view: TempoCarView) -> Bool {
    #if TEMPO_CAR_TEST
      if let ready = TempoCarTest.ready {
        activity = ready
        Task { await update(view, popUp: false) }
        return true
      }
    #endif
    do {
      activity = try Activity.request(
        attributes: TempoActivityAttributes(), content: content(view), pushType: nil)
      return true
    } catch {
      NSLog("Tempo card: %@", String(describing: error))
      return false
    }
  }

  func update(_ view: TempoCarView, popUp: Bool) async {
    // The texts are for Apple Watch. The phone opens the Dynamic Island, or
    // shows the card as a banner when it has none.
    let alert = AlertConfiguration(
      title: "\(view.popUpTitle)", body: "\(view.popUpBody)", sound: .default)
    await activity?.update(content(view), alertConfiguration: popUp ? alert : nil)
  }

  func end(_ result: TempoCarView?) async {
    guard let activity else { return }
    self.activity = nil
    // The drive that kept the app awake is over, so ask for time to finish.
    // iOS closes an app that never gives that time back.
    var time = UIBackgroundTaskIdentifier.invalid
    let giveBack = {
      guard time != .invalid else { return }
      UIApplication.shared.endBackgroundTask(time)
      time = .invalid
    }
    time = UIApplication.shared.beginBackgroundTask(withName: "tempo.card") { giveBack() }
    await activity.end(
      result.map { ActivityContent(state: $0, staleDate: nil) },
      dismissalPolicy: result == nil ? .immediate : .after(.now + Self.resultStays))
    giveBack()
  }

  func endLeftovers() async {
    for old in Activity<TempoActivityAttributes>.activities where old.id != activity?.id {
      #if TEMPO_CAR_TEST
        if old.id == TempoCarTest.ready?.id { continue }
      #endif
      await old.end(nil, dismissalPolicy: .immediate)
    }
  }

  private func content(_ view: TempoCarView) -> ActivityContent<TempoCarView> {
    ActivityContent(state: view, staleDate: .now + Self.freshness)
  }
}
