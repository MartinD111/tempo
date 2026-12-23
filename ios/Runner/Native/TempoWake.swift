import CoreLocation
import UIKit

/// Wakes Tempo near a section. Dart decides what the wake becomes.
/// Nothing from the synthetic route is ever registered with the system.
@MainActor
final class TempoWake {
  // One condition follows the parked car. The rest of the 20 are approaches.
  private let station = "station"
  private var monitorTask: Task<CLMonitor, Never>?
  private var listener: Task<Void, Never>?
  private var session: AnyObject?
  private var revision = 0
  private var adding = false
  private(set) var registered = false
  private(set) var regions = 0
  private(set) var failure: String?
  private(set) var enabled = false
  var onWake: ((String) -> Void)?

  private func sharedMonitor() async -> CLMonitor {
    // One monitor per name is allowed in a process.
    let task = monitorTask ?? Task { await CLMonitor("TempoWake") }
    monitorTask = task
    return await task.value
  }

  func enable() {
    guard !enabled else { return }
    enabled = true
    failure = nil
    revision += 1
    let token = revision
    if #available(iOS 18.0, *) { session = CLServiceSession(authorization: .always) }
    listener = Task {
      let monitor = await sharedMonitor()
      guard await register(on: monitor, token: token) else { return }
      do {
        for try await event in await monitor.events {
          guard revision == token else { return }
          if #available(iOS 18.0, *),
            event.conditionUnsupported || event.conditionLimitExceeded
              || event.persistenceUnavailable || event.authorizationDenied
              || event.accuracyLimited || event.serviceSessionRequired
          {
            failed("monitorUnavailable")
            return
          }
          guard (-120...0).contains(event.date.timeIntervalSinceNow) else { continue }
          if event.identifier == station {
            guard event.state == .unsatisfied else { continue }
            await monitor.remove(station)
            guard revision == token else { return }
            registered = false
            onWake?("stationaryExit")
          } else if event.state == .satisfied {
            onWake?("approach")
          }
        }
        if revision == token { failed("monitorEnded") }
      } catch {
        if revision == token { failed("monitorError") }
      }
    }
  }

  /// Makes the persisted conditions match the catalog that shipped.
  private func register(on monitor: CLMonitor, token: Int) async -> Bool {
    let wanted = TempoApproaches.parse(TempoApproaches.bundled)
    let ids = Set(wanted.map(\.id))
    for id in await monitor.identifiers where id != station && !ids.contains(id) {
      guard revision == token else { return false }
      await monitor.remove(id)
    }
    for region in wanted {
      // An unchanged condition keeps the state the system already knows.
      let current = await monitor.record(for: region.id)?.condition
      if let circle = current as? CLMonitor.CircularGeographicCondition,
        circle.center.latitude == region.center.latitude,
        circle.center.longitude == region.center.longitude, circle.radius == region.radius
      {
        continue
      }
      guard revision == token else { return false }
      await monitor.remove(region.id)
      let circle = CLMonitor.CircularGeographicCondition(
        center: region.center, radius: region.radius)
      await monitor.add(circle, identifier: region.id, assuming: .unsatisfied)
    }
    let present = await monitor.identifiers
    guard revision == token else { return false }
    registered = present.contains(station)
    regions = present.filter { ids.contains($0) }.count
    if regions != wanted.count || wanted.isEmpty { failure = "registrationFailed" }
    return true
  }

  /// The listener is over, but the conditions stay: the system needs them to
  /// wake the app, and `enable()` listens again.
  private func failed(_ reason: String) {
    failure = reason
    stopListening()
  }

  func anchor(_ point: CLLocationCoordinate2D) {
    guard enabled, !registered, !adding else { return }
    adding = true
    let token = revision
    Task {
      let monitor = await sharedMonitor()
      guard revision == token else { return }
      let circle = CLMonitor.CircularGeographicCondition(center: point, radius: 200)
      await monitor.add(circle, identifier: station, assuming: .satisfied)
      let present = await monitor.identifiers.contains(station)
      guard revision == token else { return }
      adding = false
      registered = present
      if !present { failure = "registrationFailed" }
    }
  }

  private func stopListening() {
    revision += 1
    enabled = false
    adding = false
    listener?.cancel()
    listener = nil
    if #available(iOS 18.0, *) { (session as? CLServiceSession)?.invalidate() }
    session = nil
  }

  func disable() {
    stopListening()
    let token = revision
    registered = false
    regions = 0
    // Also removes conditions persisted by an earlier run of the app.
    Task {
      let monitor = await sharedMonitor()
      for id in await monitor.identifiers {
        guard revision == token else { return }
        await monitor.remove(id)
      }
    }
  }
}
