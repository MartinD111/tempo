import CoreLocation
import Flutter
import UIKit

@MainActor
final class TempoNativeEngine: NSObject, @MainActor CLLocationManagerDelegate,
  @MainActor FlutterStreamHandler
{
  static let shared = TempoNativeEngine()
  private static let maxAutomatic: TimeInterval = 90 * 60
  private static let maxManual: TimeInterval = 6 * 3600
  private static let listenerWait: TimeInterval = 30
  private static let cooldown: TimeInterval = 10 * 60
  // Farther than this from every section, movement does not turn GPS on.
  private static let wakeReach: CLLocationDistance = 16_000
  private struct PermissionRequest {
    let id = UUID()
    let deadline = ContinuousClock.now + .seconds(10)
    let reply: FlutterResult
  }
  private let location = CLLocationManager()
  private let alerts = TempoAlerts.shared
  private var capture = TempoCapture()
  private var mode: TempoCapture.Mode { capture.mode }
  private var eventChannel: FlutterEventChannel?
  private var methodChannel: FlutterMethodChannel?
  private var sink: FlutterEventSink?
  private var pendingPermission: PermissionRequest?
  private var pendingBackground: FlutterResult?
  private var upgradeTimeout: DispatchWorkItem?
  private var expiry: DispatchWorkItem?
  private var listenerCheck: DispatchWorkItem?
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
    visible && !capture.driving && pendingPermission == nil && pendingBackground == nil
  }
  // `optedIn` is what the driver chose; `armed` is whether monitors are set up.
  private var supported = false
  private var optedIn = false
  /// The wake registrations are set up in this process.
  private var armed = false
  private let waker = TempoWake()
  private let setting = "tempo.automatic"
  private let blockedSetting = "tempo.blockedUntil"

  private override init() {
    super.init()
    location.delegate = self
    NotificationCenter.default.addObserver(
      self, selector: #selector(finishVisibleRequests), name: UIScene.didActivateNotification,
      object: nil)
    supported =
      CLLocationManager.significantLocationChangeMonitoringAvailable()
      && CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self)
    waker.onWake = { [weak self] reason in self?.validate(reason) }
    NotificationCenter.default.addObserver(
      self, selector: #selector(restore),
      name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(restore),
      name: UIApplication.backgroundRefreshStatusDidChangeNotification, object: nil)
  }

  /// Reads the driver's choice and arms the monitors if they are allowed.
  @objc func restore() {
    // No protected-data check: it is false while the phone is locked, which is
    // when most wakes happen. Before the first unlock this simply reads false.
    optedIn = UserDefaults.standard.bool(forKey: setting)
    reconcile(retry: true)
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
      if !enable {
        optedIn = false
        UserDefaults.standard.set(false, forKey: setting)
        disarm()
        result(true)
        return
      }
      guard canPrompt, eligible else {
        result(false)
        return
      }
      optedIn = true
      UserDefaults.standard.set(true, forKey: setting)
      arm(retry: true)
      result(armed)
    case "promoteAutomatic":
      // The title is for Android's notification; iOS shows the location indicator.
      result(promote())
    case "endAutomatic":
      result(endAutomatic(call.arguments as? String ?? ""))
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
        state["mode"] = self.mode.rawValue
        state["running"] = self.mode == .manual || self.mode == .automatic
        state["validating"] = self.mode == .validating
        state["automatic"] = self.armed && self.eligible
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
        state["stationRegistered"] = self.waker.registered
        state["registration"] = "\(self.waker.regions) regions"
        if let reason = self.waker.failure { state["failure"] = reason }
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
  }

  private func finishUpgrade() {
    upgradeTimeout?.cancel()
    upgradeTimeout = nil
    let callback = pendingBackground
    pendingBackground = nil
    callback?(location.authorizationStatus == .authorizedAlways && permission == "granted")
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    finishVisibleRequests()
    sink?(["version": 1, "kind": "authorizationChanged"])
  }

  // A system sheet can report its choice before the Flutter scene is active.
  // Keep the user action eligible to continue only within its original deadline.
  @objc private func finishVisibleRequests() {
    reconcile(retry: true)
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

  /// `retry` marks a change by the system or the driver, not just another fix.
  private func reconcile(retry: Bool = false) {
    switch TempoArming.plan(optedIn: optedIn, eligible: eligible) {
    case .register: arm(retry: retry)
    case .pause: if mode == .validating { stop() }
    case .remove: if armed { disarm() }
    }
    if permission != "granted" { stop() }
  }

  private var eligible: Bool {
    supported && permission == "granted" && location.authorizationStatus == .authorizedAlways
      && UIApplication.shared.backgroundRefreshStatus == .available
  }

  private func arm(retry: Bool) {
    if !armed {
      armed = true
      location.startMonitoringSignificantLocationChanges()
    } else if !retry {
      return
    }
    // Does nothing unless the region monitor stopped with a problem.
    waker.enable()
  }

  /// Removes every registration. Only for opting out.
  private func disarm() {
    armed = false
    location.stopMonitoringSignificantLocationChanges()
    waker.disable()
    if mode == .validating { stop() }
  }

  private func validate(_ reason: String) {
    let blockedUntil = UserDefaults.standard.double(forKey: blockedSetting)
    guard armed, mode == .idle, eligible, Date().timeIntervalSince1970 >= blockedUntil
    else { return }
    // Location first: it keeps the process alive while the engine starts.
    begin(.validating, reason: reason)
    (UIApplication.shared.delegate as? AppDelegate)?.startEngine()
  }

  private func promote() -> Bool {
    guard capture.promote() else { return false }
    listenerCheck?.cancel()
    expire(after: Self.maxAutomatic)
    return true
  }

  /// Ends a waiting wake or an automatic drive. Manual drives are untouched.
  private func endAutomatic(_ reason: String) -> Bool {
    guard mode == .validating || mode == .automatic else { return false }
    // The driver stopped a drive: do not start another one straight away.
    if reason == "user" {
      UserDefaults.standard.set(
        Date().timeIntervalSince1970 + Self.cooldown, forKey: blockedSetting)
    }
    stop()
    return true
  }

  private func expire(after limit: TimeInterval) {
    expiry?.cancel()
    let item = DispatchWorkItem { [weak self] in self?.stop() }
    expiry = item
    DispatchQueue.main.asyncAfter(deadline: .now() + limit, execute: item)
  }

  private func begin(_ requested: TempoCapture.Mode, reason: String) {
    alerts.cancelSpeech()
    wake = reason
    failure = ""
    hadListener = false
    wakeToFixMs = nil
    startTime = Date()
    startedUptime = ProcessInfo.processInfo.systemUptime
    stationarySince = nil
    capture.begin(requested)
    location.activityType = .automotiveNavigation
    location.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    location.pausesLocationUpdatesAutomatically = false
    location.showsBackgroundLocationIndicator = true
    location.allowsBackgroundLocationUpdates = true
    location.startUpdatingLocation()
    expire(after: requested == .manual ? Self.maxManual : TempoCapture.maxWake)
    guard requested == .validating else { return }
    // Without Dart there is nobody to decide what the wake becomes.
    let check = DispatchWorkItem { [weak self] in
      guard let self, self.mode == .validating, self.sink == nil else { return }
      self.stop()
    }
    listenerCheck = check
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.listenerWait, execute: check)
  }

  private func stop() {
    guard mode != .idle else { return }
    expiry?.cancel()
    expiry = nil
    listenerCheck?.cancel()
    listenerCheck = nil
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
    if mode == .idle, let last = locations.last, last.timestamp > startTime,
      (-120...0).contains(last.timestamp.timeIntervalSinceNow),
      TempoApproaches.isNear(last.coordinate, within: Self.wakeReach)
    {
      validate("significantChange")
      return
    }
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
        if armed, (0...1).contains(fix.speed) {
          if let since = stationarySince {
            if fix.timestamp.timeIntervalSince(since) >= 10 { waker.anchor(fix.coordinate) }
          } else {
            stationarySince = fix.timestamp
          }
        } else {
          stationarySince = nil
        }
      } else {
        stationarySince = nil
      }
      let payload = capture.record(location: fix, now: now)
      sink?(payload)
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    failure = "coreLocation.\((error as NSError).code)"
    if (error as? CLError)?.code == .denied { stop() }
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
