import ActivityKit

/// Shared by the app, which updates the card, and the widget, which draws it.
struct TempoActivityAttributes: ActivityAttributes {
  typealias ContentState = TempoCarView
}
