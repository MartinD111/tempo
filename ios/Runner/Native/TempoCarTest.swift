#if TEMPO_CAR_TEST
  import ActivityKit
  import AppIntents
  import UIKit

  /// Device experiment, never in an ordinary build: can the Shortcuts
  /// automation "When CarPlay connects" put a card up without a tap, and does
  /// the app still reach that card from the background? See docs/device-tests.md.
  struct TempoCarTestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Tempo: preizkus kartice CarPlay"

    func perform() async throws -> some IntentResult {
      try await TempoCarTest.run()
      return .result()
    }
  }

  @MainActor
  enum TempoCarTest {
    /// A card put up by the intent and not yet taken over by a drive.
    static var ready: Activity<TempoActivityAttributes>? {
      Activity<TempoActivityAttributes>.activities.first {
        $0.content.state.phase == "ready"
          && ($0.activityState == .active || $0.activityState == .stale)
      }
    }

    static func run() async throws {
      for old in Activity<TempoActivityAttributes>.activities {
        await old.end(nil, dismissalPolicy: .immediate)
      }
      let activity = try Activity.request(
        attributes: TempoActivityAttributes(),
        content: ActivityContent(state: view("Zagon"), staleDate: nil), pushType: nil)
      for step in 1...8 {
        try await Task.sleep(for: .seconds(2))
        await activity.update(
          ActivityContent(state: view("Posodobitev \(step)/8"), staleDate: nil))
      }
      await activity.update(ActivityContent(state: view("Tempo je pripravljen"), staleDate: nil))
    }

    private static func view(_ text: String) -> TempoCarView {
      let place = UIApplication.shared.applicationState == .background ? "ozadje" : "odprta"
      return TempoCarView(map: ["phase": "ready", "status": "\(text) · \(place)"])!
    }
  }
#endif
