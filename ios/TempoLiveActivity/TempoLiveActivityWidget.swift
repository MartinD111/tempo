import ActivityKit
import SwiftUI
import WidgetKit

@main
struct TempoWidgets: WidgetBundle {
  var body: some Widget { TempoDriveCard() }
}

struct TempoDriveCard: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: TempoActivityAttributes.self) { context in
      DriveCard(view: context.state, stale: context.isStale)
    } dynamicIsland: { context in
      let view = context.state
      let stale = context.isStale
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) { Average(view: view, stale: stale, size: 40) }
        DynamicIslandExpandedRegion(.trailing) { Side(view: view, stale: stale, sign: 40) }
        DynamicIslandExpandedRegion(.bottom) { Headline(view: view, stale: stale) }
      } compactLeading: {
        Number(text: view.average(stale: stale), size: 16, warns: view.warns(stale: stale))
          .accessibilityLabel("\(view.averageLabel) \(view.average(stale: stale)) km/h")
      } compactTrailing: {
        if let limit = view.limitKmh {
          LimitSign(limit: limit, label: view.limitLabel, size: 24)
        } else {
          Text("km/h").font(.caption2)
        }
      } minimal: {
        Number(text: view.average(stale: stale), size: 13, warns: view.warns(stale: stale))
      }
    }
    .shownInCar()
  }
}

extension WidgetConfiguration {
  /// The small family is what CarPlay and Apple Watch show. iOS 17 lacks it.
  fileprivate func shownInCar() -> some WidgetConfiguration {
    if #available(iOS 18.0, *) {
      return supplementalActivityFamilies([.small])
    } else {
      return self
    }
  }
}

private struct DriveCard: View {
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    Group {
      if #available(iOS 18.0, *) {
        ByFamily(view: view, stale: stale)
      } else {
        LockScreenCard(view: view, stale: stale)
      }
    }
    .foregroundStyle(.white)
    .activityBackgroundTint(view.warns(stale: stale) ? Tone.over : .black)
    .activitySystemActionForegroundColor(.white)
  }
}

@available(iOS 18.0, *)
private struct ByFamily: View {
  @Environment(\.activityFamily) private var family
  let view: TempoCarView
  let stale: Bool

  var body: some View {
    if family == .small {
      SmallCard(view: view, stale: stale)
    } else {
      LockScreenCard(view: view, stale: stale)
    }
  }
}
