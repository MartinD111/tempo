import Foundation

/// The system side of the card. Separate, so the life cycle can be tested.
@MainActor
protocol TempoActivitySystem: AnyObject {
  /// The system refuses new cards while the app is in the background.
  var canStart: Bool { get }
  /// The driver removed the card.
  var dismissed: Bool { get }
  func start(_ view: TempoCarView) -> Bool
  /// `popUp` asks the system to open the card for a moment, with a sound.
  func update(_ view: TempoCarView, popUp: Bool) async
  func end(_ result: TempoCarView?) async
  func endLeftovers() async
}

/// Shows a drive on the Lock Screen, in the Dynamic Island and in CarPlay. It
/// is fed by Dart and answers nothing, so it cannot affect the drive.
@MainActor
final class TempoLiveActivity {
  private enum Card { case none, shown, givenUp }

  private let system: TempoActivitySystem
  private var card = Card.none
  private var latest: TempoCarView?
  /// The section whose average is over the limit and has already popped up.
  private var poppedUp: String?
  private var drive = 0
  private var queue: Task<Void, Never>?

  init(_ system: TempoActivitySystem) { self.system = system }

  /// ActivityKit is asynchronous. While it is busy only the newest view waits.
  func update(_ view: TempoCarView) {
    let waiting = latest != nil
    latest = view
    if waiting { return }
    let drive = drive
    enqueue { live in
      guard live.drive == drive, let view = live.latest else { return }
      live.latest = nil
      await live.show(view)
    }
  }

  func end(_ result: TempoCarView?) {
    latest = nil
    drive += 1
    enqueue { live in
      if live.card == .shown { await live.system.end(result) }
      live.card = .none
      live.poppedUp = nil
    }
  }

  /// Cards of an earlier process have nobody left to update them.
  func clearLeftovers() {
    enqueue { live in
      if live.card == .none { await live.system.endLeftovers() }
    }
  }

  func settled() async { await queue?.value }

  private func show(_ view: TempoCarView) async {
    switch card {
    case .givenUp: return
    case .shown:
      if system.dismissed {
        card = .givenUp
      } else {
        await system.update(view, popUp: popsUp(view))
      }
    case .none:
      guard system.canStart else { return }
      await system.endLeftovers()
      card = system.start(view) ? .shown : .givenUp
    }
  }

  /// Decided here and not in Dart, because a busy system skips views.
  private func popsUp(_ view: TempoCarView) -> Bool {
    guard let over = view.averageOver else { return false }
    guard over else {
      poppedUp = nil
      return false
    }
    let section = view.sectionName ?? ""
    guard view.alerts, poppedUp != section else { return false }
    poppedUp = section
    return true
  }

  private func enqueue(_ work: @escaping @MainActor (TempoLiveActivity) async -> Void) {
    let previous = queue
    queue = Task { [weak self] in
      await previous?.value
      if let self { await work(self) }
    }
  }
}
