#if DEBUG
  import CoreLocation
  import UIKit

  /// Internal experiment. A monitor event requests a bounded validation only.
  /// Nothing from the synthetic route is ever registered with the system.
  @MainActor
  final class TempoWake {
    private let station = "station"
    private var monitorTask: Task<CLMonitor, Never>?
    private var listener: Task<Void, Never>?
    private var session: AnyObject?
    private var revision = 0
    private var adding = false
    private(set) var registered = false
    private(set) var failure: String?
    private(set) var enabled = false
    var onWake: ((String) -> Void)?
    var onFailure: (() -> Void)?

    func enable() {
      guard !enabled else { return }
      enabled = true
      failure = nil
      revision += 1
      let token = revision
      if #available(iOS 18.0, *) { session = CLServiceSession(authorization: .always) }
      if monitorTask == nil { monitorTask = Task { await CLMonitor("TempoWake") } }
      listener = Task {
        guard let monitor = await monitorTask?.value, revision == token else { return }
        let ids = await monitor.identifiers
        guard revision == token else { return }
        registered = ids.contains(station)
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
            if event.identifier == station, event.state == .unsatisfied {
              await monitor.remove(station)
              guard revision == token else { return }
              registered = false
              onWake?("stationaryExit")
            }
          }
          if revision == token { failed("monitorEnded") }
        } catch {
          if revision == token { failed("monitorError") }
        }
      }
    }

    private func failed(_ reason: String) {
      failure = reason
      onFailure?()
    }

    // Reserve one of the 20 conditions for a stationary departure. The verified
    // approach catalog is empty, leaving the other 19 slots unused.
    func anchor(_ point: CLLocationCoordinate2D) {
      guard enabled, !registered, !adding else { return }
      adding = true
      let token = revision
      Task {
        guard let monitor = await monitorTask?.value, revision == token else { return }
        let circle = CLMonitor.CircularGeographicCondition(center: point, radius: 200)
        await monitor.add(circle, identifier: station, assuming: .satisfied)
        let present = await monitor.identifiers.contains(station)
        guard revision == token else { return }
        adding = false
        registered = present
        if !present { failed("registrationFailed") }
      }
    }

    func disable() {
      revision += 1
      let token = revision
      enabled = false
      adding = false
      registered = false
      listener?.cancel()
      listener = nil
      if #available(iOS 18.0, *) { (session as? CLServiceSession)?.invalidate() }
      session = nil
      // Also remove persisted conditions after a permission downgrade while dead.
      if monitorTask == nil { monitorTask = Task { await CLMonitor("TempoWake") } }
      Task {
        guard let monitor = await monitorTask?.value, revision == token else { return }
        await monitor.remove(station)
      }
    }
  }
#endif
