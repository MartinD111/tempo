import CoreLocation
import Flutter
import UIKit

@MainActor
final class TempoNativeEngine: NSObject, @MainActor CLLocationManagerDelegate,
  @MainActor FlutterStreamHandler
{
  static let shared = TempoNativeEngine()
  private enum Mode { case idle, manual, validating }
  private struct PermissionRequest {
    let id = UUID()
    let deadline = ContinuousClock.now + .seconds(10)
    let reply: FlutterResult
  }
  private let location = CLLocationManager()
  private let alerts = TempoAlerts.shared
  private var mode = Mode.idle
  private var capture = TempoCapture()
  private var eventChannel: FlutterEventChannel?
  private var methodChannel: FlutterMethodChannel?
  private var sink: FlutterEventSink?
  private var pendingPermission: PermissionRequest?
  private var pendingBackground: FlutterResult?
  private var upgradeTimeout: DispatchWorkItem?
  private var expiry: DispatchWorkItem?
  private var startTime = Date.distantPast
  private var startedUptime = 0.0
  private var wake = ""
  private var wakeToFixMs: Int?
  private var failure = ""
  private var hadListener = false
  private var stationarySince: Date?
  private var servicesEnabled = true
  private var permission: String {
    servicesEnabled
      ? TempoCapture.permission(location.authorizationStatus, location.accuracyAuthorization)
      : "serviceDisabled"
  }
  private var visible: Bool {
    UIApplication.shared.connectedScenes.contains { $0.activationState == .foregroundActive }
  }
  private var canPrompt: Bool {
    visible && mode == .idle && pendingPermission == nil && pendingBackground == nil
  }
  private var supported = false
  private var optedIn = false
  private var automatic = false
  #if DEBUG
    private let experiment = TempoWake()
    private let setting = "tempo.automatic"
  #endif

  private override init() {
    super.init()
    location.delegate = self
    NotificationCenter.default.addObserver(
      self, selector: #selector(finishVisibleRequests), name: UIScene.didActivateNotification,
      object: nil)
    #if DEBUG
      supported =
        CLLocationManager.significantLocationChangeMonitoringAvailable()
        && CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
      experiment.onWake = { [weak self] reason in self?.validate(reason) }
      experiment.onFailure = { [weak self] in self?.disableAutomatic() }
      NotificationCenter.default.addObserver(
        self, selector: #selector(restore),
        name: UIApplication.protectedDataDidBecomeAvailableNotification,
        object: nil)
    #endif
  }

  @objc func restore() {
    #if DEBUG
      guard UIApplication.shared.isProtectedDataAvailable,
        UserDefaults.standard.bool(forKey: setting), !optedIn
      else { return }
      optedIn = true
      if eligible { arm() } else { disableAutomatic() }
    #endif
  }

  func attach(binaryMessenger: FlutterBinaryMessenger) {
    let calls = FlutterMethodChannel(
      name: "si.sekcijsko.app/native_engine", binaryMessenger: binaryMessenger)
    calls.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    methodChannel = calls
    let events = FlutterEventChannel(
      name: "si.sekcijsko.app/location_stream", binaryMessenger: binaryMessenger)
    events.setStreamHandler(self)
    eventChannel = events
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "requestPermission":
      requestPermission(result)
    case "checkPermission", "snapshot", "startManualDrive":
      let method = call.method
      refreshLocationServices {
        self.handleLocation(method, result)
      }
    case "requestBackground":
      requestBackground(result)
    case "requestNotifications":
      if canPrompt { alerts.request(result) } else { result(false) }
    case "setAutomaticMonitoring":
      guard let enable = call.arguments as? Bool else {
        result(false)
        return
      }
      #if DEBUG
        if !enable {
          disableAutomatic()
          result(true)
          return
        }
        guard canPrompt, eligible else {
          result(false)
          return
        }
        optedIn = true
        UserDefaults.standard.set(true, forKey: setting)
        arm()
        result(automatic)
      #else
        result(!enable)
      #endif
    case "stopManualDrive":
      if mode == .manual { stop() }
      result(true)
    case "isManualDriveRunning":
      result(mode == .manual)
    case "recover":
      result(capture.after(call.arguments as? Int ?? 0))
    case "notify":
      alerts.post(call.arguments as? [String: Any], result: result)
    case "testSpeech":
      guard canPrompt else {
        result(false)
        return
      }
      alerts.testSpeech(call.arguments as? String, result: result)
    case "openAppSettings":
      guard canPrompt, let url = URL(string: UIApplication.openSettingsURLString) else {
        result(false)
        return
      }
      UIApplication.shared.open(url) { result($0) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func refreshLocationServices(_ completion: @escaping @MainActor () -> Void) {
    // This synchronous Core Location query can block the main thread.
    DispatchQueue.global(qos: .userInitiated).async {
      let enabled = CLLocationManager.locationServicesEnabled()
      DispatchQueue.main.async {
        self.servicesEnabled = enabled
        self.reconcile()
        completion()
      }
    }
  }

  private func handleLocation(_ method: String, _ result: @escaping FlutterResult) {
    switch method {
    case "snapshot":
      alerts.settings { settings in
        var state: [String: Any] = settings
        state["permission"] = self.permission
        state["running"] = self.mode == .manual
        state["validating"] = self.mode == .validating
        state["automatic"] = self.automatic
        state["optedIn"] = self.optedIn
        state["supported"] = self.supported
        state["motion"] = false
        state["background"] = self.location.authorizationStatus == .authorizedAlways
        state["sessionId"] = self.capture.sessionId
        state["wake"] = self.wake
        state["wakeToFixMs"] = self.wakeToFixMs
        state["listenerAtFirstFix"] = self.hadListener
        state["failure"] = self.failure
        state["backgroundRefresh"] = UIApplication.shared.backgroundRefreshStatus == .available
        #if DEBUG
          state["stationRegistered"] = self.experiment.registered
          if let reason = self.experiment.failure { state["failure"] = reason }
        #endif
        result(state)
      }
    case "startManualDrive":
      guard visible, permission == "granted" else {
        result(false)
        return
      }
      if mode == .validating { stop() }
      if mode == .idle { begin(.manual, reason: "manual") }
      result(mode == .manual)
    default: result(permission)
    }
  }

  private func requestPermission(_ result: @escaping FlutterResult) {
    guard canPrompt, location.authorizationStatus == .notDetermined else {
      result(permission)
      return
    }
    let request = PermissionRequest(reply: result)
    let id = request.id
    pendingPermission = request
    let deadline = request.deadline
    Task { [weak self] in
      try await Task.sleep(until: deadline)
      self?.finishPermission(id, reply: "timeout")
    }
    refreshLocationServices {
      guard let pending = self.pendingPermission, pending.id == id else { return }
      if ContinuousClock.now >= pending.deadline {
        self.finishPermission(id, reply: "timeout")
      } else if self.visible && self.servicesEnabled
        && self.location.authorizationStatus == .notDetermined
      {
        self.location.requestWhenInUseAuthorization()
      } else {
        self.finishPermission(id, reply: self.permission)
      }
    }
  }

  private func finishPermission(_ id: UUID, reply: String) {
    guard let request = pendingPermission, request.id == id else { return }
    pendingPermission = nil
    request.reply(reply)
  }

  private func requestBackground(_ result: @escaping FlutterResult) {
    #if DEBUG
      guard canPrompt, supported, permission == "granted" else {
        result(false)
        return
      }
      if location.authorizationStatus == .authorizedAlways {
        result(true)
        return
      }
      pendingBackground = result
      location.requestAlwaysAuthorization()
      // Allow Once or refusing an upgrade may not produce an authorization callback.
      let timeout = DispatchWorkItem { [weak self] in self?.finishUpgrade() }
      upgradeTimeout = timeout
      DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: timeout)
    #else
      result(false)
    #endif
  }

  private func finishUpgrade() {
    upgradeTimeout?.cancel()
    upgradeTimeout = nil
    let callback = pendingBackground
    pendingBackground = nil
    callback?(location.authorizationStatus == .authorizedAlways && permission == "granted")
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    reconcile()
    finishVisibleRequests()
    sink?(["version": 1, "kind": "authorizationChanged"])
  }

  // A system sheet can report its choice before the Flutter scene is active.
  // Keep the user action eligible to continue only within its original deadline.
  @objc private func finishVisibleRequests() {
    if let request = pendingPermission {
      if ContinuousClock.now >= request.deadline {
        finishPermission(request.id, reply: "timeout")
      } else if visible && location.authorizationStatus != .notDetermined {
        finishPermission(request.id, reply: permission)
      }
    }
    guard visible, location.authorizationStatus != .notDetermined else { return }
    if location.authorizationStatus != .authorizedWhenInUse { finishUpgrade() }
  }

  private func reconcile() {
    #if DEBUG
      if optedIn && !eligible { disableAutomatic() }
    #endif
    if permission != "granted" { stop() }
  }

  #if DEBUG
    private var eligible: Bool {
      supported && permission == "granted" && location.authorizationStatus == .authorizedAlways
        && UIApplication.shared.backgroundRefreshStatus == .available
    }

    private func arm() {
      guard !automatic else { return }
      experiment.enable()
      automatic = true
      location.startMonitoringSignificantLocationChanges()
    }

    private func disableAutomatic() {
      guard optedIn || automatic else { return }
      optedIn = false
      automatic = false
      UserDefaults.standard.set(false, forKey: setting)
      location.stopMonitoringSignificantLocationChanges()
      experiment.disable()
      if mode == .validating { stop() }
    }

    private func validate(_ reason: String) {
      guard automatic, mode == .idle, eligible else { return }
      begin(.validating, reason: reason)
    }
  #endif

  private func begin(_ requested: Mode, reason: String) {
    alerts.cancelSpeech()
    mode = requested
    wake = reason
    failure = ""
    hadListener = false
    wakeToFixMs = nil
    startTime = Date()
    startedUptime = ProcessInfo.processInfo.systemUptime
    stationarySince = nil
    capture.begin(source: reason)
    location.activityType = .automotiveNavigation
    location.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    location.pausesLocationUpdatesAutomatically = false
    location.showsBackgroundLocationIndicator = true
    location.allowsBackgroundLocationUpdates = true
    location.startUpdatingLocation()
    let item = DispatchWorkItem { [weak self] in self?.stop() }
    expiry = item
    DispatchQueue.main.asyncAfter(
      deadline: .now() + (requested == .manual ? 6 * 3600 : 45), execute: item)
  }

  private func stop() {
    guard mode != .idle else { return }
    expiry?.cancel()
    expiry = nil
    mode = .idle
    location.stopUpdatingLocation()
    location.pausesLocationUpdatesAutomatically = true
    location.allowsBackgroundLocationUpdates = false
    location.desiredAccuracy = kCLLocationAccuracyHundredMeters
    // Drop trailing standard updates. Leave the low-power service registered
    // throughout, so stopping cannot generate a new initial fix and wake loop.
    startTime = Date()
    let stopped = capture.end()
    sink?(stopped)
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    reconcile()
    #if DEBUG
      if mode == .idle, let last = locations.last, last.timestamp > startTime,
        (-120...0).contains(last.timestamp.timeIntervalSinceNow)
      {
        validate("significantChange")
        return
      }
    #endif
    guard mode != .idle else { return }
    for fix in locations where fix.timestamp >= startTime {
      let now = Date()
      if fix.horizontalAccuracy > 0, fix.horizontalAccuracy <= 12, (0...70).contains(fix.speed),
        (0...3).contains(now.timeIntervalSince(fix.timestamp))
      {
        if wakeToFixMs == nil {
          wakeToFixMs = Int((ProcessInfo.processInfo.systemUptime - startedUptime) * 1000)
          hadListener = sink != nil
        }
        #if DEBUG
          if automatic, (0...1).contains(fix.speed) {
            if let since = stationarySince {
              if fix.timestamp.timeIntervalSince(since) >= 10 { experiment.anchor(fix.coordinate) }
            } else {
              stationarySince = fix.timestamp
            }
          } else {
            stationarySince = nil
          }
        #endif
      } else {
        stationarySince = nil
      }
      let payload = capture.record(location: fix, now: now)
      sink?(payload)
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    failure = "coreLocation.\((error as NSError).code)"
    if (error as? CLError)?.code == .denied {
      #if DEBUG
        disableAutomatic()
      #endif
      stop()
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}
