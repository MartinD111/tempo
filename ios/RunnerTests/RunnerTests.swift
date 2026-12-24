import CoreLocation
import XCTest

@testable import Runner

final class RunnerTests: XCTestCase {
  func testQueueIsBoundedOrderedAndSessionLocal() {
    var capture = TempoCapture()
    capture.begin(.manual)
    let id = capture.sessionId
    for _ in 1...100 {
      _ = capture.record(location: CLLocation(latitude: 0, longitude: 0))
    }
    XCTAssertEqual(capture.after(0).count, 32)
    XCTAssertEqual(capture.after(97).compactMap { $0["sequence"] as? Int }, [98, 99, 100])
    XCTAssertTrue(capture.after(100).isEmpty)
    let stop = capture.end()
    XCTAssertEqual(stop["kind"] as? String, "stopped")
    XCTAssertNil(stop["latitude"])
    XCTAssertEqual(capture.after(0).count, 1)
    capture.begin(.validating)
    XCTAssertNotEqual(id, capture.sessionId)
    XCTAssertTrue(capture.after(0).isEmpty)
  }

  func testSensorTimeAndReceiptTimeAreDistinct() {
    var capture = TempoCapture()
    capture.begin(.manual)
    let location = CLLocation(
      coordinate: .init(latitude: 0, longitude: 1), altitude: 0, horizontalAccuracy: 5,
      verticalAccuracy: 10, course: 90, speed: 12, timestamp: Date(timeIntervalSince1970: 123))
    let fix = capture.record(location: location, now: Date(timeIntervalSince1970: 125), uptime: 100)
    XCTAssertEqual(fix["timestampMs"] as? Int64, 123000)
    XCTAssertEqual(fix["receivedMs"] as? Int64, 125000)
    XCTAssertEqual(fix["monotonicMs"] as? Int64, 98000)
    XCTAssertEqual(fix["accuracyMeters"] as? Double, 5)
    XCTAssertEqual(fix["speedMps"] as? Double, 12)
  }

  func testWaitingWakeOutlastsAJamBeforeThePortal() {
    XCTAssertGreaterThanOrEqual(TempoCapture.maxWake, 45 * 60)
  }

  func testTemporaryLossPausesAndOnlyOptOutRemoves() {
    XCTAssertEqual(TempoArming.plan(optedIn: true, eligible: true), .register)
    XCTAssertEqual(TempoArming.plan(optedIn: true, eligible: false), .pause)
    XCTAssertEqual(TempoArming.plan(optedIn: false, eligible: true), .remove)
    XCTAssertEqual(TempoArming.plan(optedIn: false, eligible: false), .remove)
  }

  func testAWaitingWakeIsNotADrive() {
    var capture = TempoCapture()
    XCTAssertFalse(capture.driving)
    capture.begin(.validating)
    XCTAssertFalse(capture.driving)
    XCTAssertTrue(capture.promote())
    XCTAssertTrue(capture.driving)
    _ = capture.end()
    XCTAssertFalse(capture.driving)
    capture.begin(.manual)
    XCTAssertTrue(capture.driving)
  }

  func testApproximateOrRestrictedCannotStartDrive() {
    XCTAssertEqual(TempoCapture.permission(.authorizedAlways, .reducedAccuracy), "approximate")
    XCTAssertEqual(TempoCapture.permission(.authorizedAlways, .fullAccuracy), "granted")
    #if os(iOS)
      XCTAssertEqual(TempoCapture.permission(.authorizedWhenInUse, .fullAccuracy), "granted")
    #endif
    XCTAssertEqual(TempoCapture.permission(.restricted, .fullAccuracy), "restricted")
    XCTAssertEqual(TempoCapture.permission(.denied, .fullAccuracy), "deniedForever")
  }

  func testPromotionKeepsTheSessionAndItsSequence() {
    var capture = TempoCapture()
    capture.begin(.validating)
    let id = capture.sessionId
    let fix = CLLocation(latitude: 46, longitude: 14)
    XCTAssertEqual(capture.record(location: fix)["source"] as? String, "automatic")
    XCTAssertTrue(capture.promote())
    XCTAssertEqual(capture.mode, .automatic)
    XCTAssertEqual(capture.sessionId, id)
    XCTAssertEqual(capture.record(location: fix)["sequence"] as? Int, 2)
    XCTAssertEqual(capture.after(0).count, 2)
  }

  func testOnlyAWaitingWakeCanBePromoted() {
    var capture = TempoCapture()
    XCTAssertFalse(capture.promote())
    capture.begin(.manual)
    XCTAssertFalse(capture.promote())
    capture.begin(.validating)
    XCTAssertTrue(capture.promote())
    XCTAssertFalse(capture.promote())
    _ = capture.end()
    XCTAssertEqual(capture.mode, .idle)
    XCTAssertFalse(capture.promote())
  }

  func testReadsEveryApproachRegionFromTheCatalog() throws {
    let regions = TempoApproaches.parse(try catalog())
    XCTAssertEqual(regions.count, 14)
    XCTAssertEqual(Set(regions.map(\.id)).count, 14)
    let near = try XCTUnwrap(regions.first { $0.id == "a1-logatec-vrhnika-lj/near" })
    XCTAssertEqual(near.center.latitude, 45.89926, accuracy: 1e-9)
    XCTAssertEqual(near.center.longitude, 14.25576, accuracy: 1e-9)
    XCTAssertEqual(near.radius, 2500)
  }

  func testBadCatalogGivesNoRegions() {
    let broken = #"{"sections":[{"id":"x","approach":{"regions":[{"id":"far"}]}}]}"#
    for text in ["not json", "{}", broken] {
      XCTAssertTrue(TempoApproaches.parse(Data(text.utf8)).isEmpty, text)
    }
  }

  func testNearMeansCloseToASectionEntrance() throws {
    let data = try catalog()
    let domzale = CLLocationCoordinate2D(latitude: 46.1381, longitude: 14.5939)
    let maribor = CLLocationCoordinate2D(latitude: 46.5547, longitude: 15.6459)
    XCTAssertTrue(TempoApproaches.isNear(domzale, within: 16000, catalog: data))
    XCTAssertFalse(TempoApproaches.isNear(maribor, within: 16000, catalog: data))
  }

  private func catalog() throws -> Data {
    #if canImport(Flutter)
      return TempoApproaches.bundled  // The asset shipped inside the app.
    #else
      let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      return try Data(contentsOf: repo.appendingPathComponent("assets/data/catalog.json"))
    #endif
  }
}

@MainActor
private final class FakeActivitySystem: TempoActivitySystem {
  var canStart = true
  var refuses = false
  var dismissed = false
  var log: [String] = []
  var shown: TempoCarView?
  var slow = false

  func start(_ view: TempoCarView) -> Bool {
    log.append("start")
    if refuses { return false }
    shown = view
    return true
  }
  func update(_ view: TempoCarView, popUp: Bool) async {
    if slow { try? await Task.sleep(for: .milliseconds(50)) }
    log.append(popUp ? "popup" : "update")
    shown = view
  }
  func end(_ result: TempoCarView?) async {
    log.append(result == nil ? "end" : "end \(result!.averageKmh ?? -1)")
    shown = result
  }
  func endLeftovers() async { log.append("leftovers") }
}

@MainActor
final class LiveActivityTests: XCTestCase {
  private func view(_ average: Int?, phase: String = "measuring", over: Bool = false)
    -> TempoCarView
  {
    var map: [String: Any] = [
      "phase": phase, "status": "Merjenje poteka", "language": "sl", "overLimit": over,
      "sectionAverage": true, "limitKmh": 100, "currentKmh": NSNull(),
    ]
    if let average { map["averageKmh"] = average }
    return TempoCarView(map: map)!
  }

  func testUnknownValuesAreDashesAndAStandstillIsZero() {
    let unknown = view(nil)
    XCTAssertEqual(unknown.average(stale: false), "—")
    XCTAssertEqual(unknown.current(stale: false), "—")
    XCTAssertEqual(unknown.remaining, nil)
    let still = TempoCarView(map: ["phase": "measuring", "status": "", "currentKmh": 0])!
    XCTAssertEqual(still.current(stale: false), "0")
    XCTAssertNil(TempoCarView(map: ["status": "x"]))
    XCTAssertNil(TempoCarView(map: nil))
  }

  func testAStaleViewShowsNoOldSpeedAndNoWarning() {
    let old = view(104, over: true)
    XCTAssertEqual(old.average(stale: false), "104")
    XCTAssertTrue(old.warns(stale: false))
    XCTAssertEqual(old.average(stale: true), "—")
    XCTAssertFalse(old.warns(stale: true))
    XCTAssertEqual(old.headline(stale: true), "Ni svežih podatkov")
    XCTAssertEqual(old.headline(stale: false), "Merjenje poteka")
  }

  func testLabelsFollowTheAppLanguage() {
    let en = TempoCarView(map: ["phase": "waiting", "status": "", "language": "en"])!
    XCTAssertEqual(en.averageLabel, "Trip average")
    XCTAssertEqual(view(90).averageLabel, "Povprečje odseka")
    XCTAssertEqual(view(90).shortAverageLabel, "Povpr. odseka")
    XCTAssertEqual(en.shortAverageLabel, "Trip avg")
    XCTAssertEqual(en.headline(stale: true), "No fresh data")
  }

  func testAViewSurvivesEncoding() throws {
    let before = view(97)
    let after = try JSONDecoder().decode(TempoCarView.self, from: JSONEncoder().encode(before))
    XCTAssertEqual(before, after)
  }

  func testADriveStartsOnceUpdatesAndKeepsTheResult() async {
    let system = FakeActivitySystem()
    let live = TempoLiveActivity(system)
    live.update(view(90))
    await live.settled()
    live.update(view(91))
    await live.settled()
    live.end(view(92, phase: "completed"))
    await live.settled()
    XCTAssertEqual(system.log, ["leftovers", "start", "update", "end 92"])
  }

  func testNothingStartsInTheBackgroundButAnOpenAppCatchesUp() async {
    let system = FakeActivitySystem()
    system.canStart = false
    let live = TempoLiveActivity(system)
    live.update(view(90))
    await live.settled()
    XCTAssertEqual(system.log, [])
    system.canStart = true
    live.update(view(91))
    await live.settled()
    XCTAssertEqual(system.log, ["leftovers", "start"])
  }

  func testAnEndWithoutACardDoesNothing() async {
    let system = FakeActivitySystem()
    let live = TempoLiveActivity(system)
    live.end(view(90))
    await live.settled()
    XCTAssertEqual(system.log, [])
  }

  func testARefusedCardIsNotAskedForAgainInTheSameDrive() async {
    let system = FakeActivitySystem()
    system.refuses = true
    let live = TempoLiveActivity(system)
    for average in 90...93 {
      live.update(view(average))
      await live.settled()
    }
    XCTAssertEqual(system.log.filter { $0 == "start" }.count, 1)
    live.end(nil)
    system.refuses = false
    live.update(view(80))
    await live.settled()
    XCTAssertEqual(system.log.last, "start")
    XCTAssertEqual(system.shown, view(80))
  }

  func testACardTheDriverRemovedStaysAwayUntilTheNextDrive() async {
    let system = FakeActivitySystem()
    let live = TempoLiveActivity(system)
    live.update(view(90))
    await live.settled()
    system.dismissed = true
    live.update(view(91))
    await live.settled()
    live.update(view(92))
    await live.settled()
    XCTAssertEqual(system.log, ["leftovers", "start"])
    live.end(nil)
    system.dismissed = false
    live.update(view(80))
    await live.settled()
    XCTAssertEqual(system.log, ["leftovers", "start", "leftovers", "start"])
  }

  func testASlowSystemGetsOnlyTheLatestViewAndNeverOneAfterTheEnd() async {
    let system = FakeActivitySystem()
    system.slow = true
    let live = TempoLiveActivity(system)
    live.update(view(90))
    await live.settled()
    live.update(view(91))
    try? await Task.sleep(for: .milliseconds(10))
    for average in 92...99 { live.update(view(average)) }
    await live.settled()
    XCTAssertEqual(system.log.filter { $0 == "update" }.count, 2)
    XCTAssertEqual(system.shown, view(99))
    live.update(view(100))
    live.end(nil)
    await live.settled()
    XCTAssertEqual(system.log.last, "end")
    XCTAssertNil(system.shown)
  }

  private func pace(
    _ average: Int?, over: Bool?, section: String = "A", alerts: Bool = true
  ) -> TempoCarView {
    var map: [String: Any] = [
      "phase": "measuring", "status": "", "language": "sl", "limitKmh": 100,
      "sectionName": section, "sectionAverage": average != nil, "alerts": alerts,
    ]
    if let average { map["averageKmh"] = average }
    if let over { map["averageOver"] = over }
    return TempoCarView(map: map)!
  }

  /// What the system was asked for after the card was put up.
  private func log(_ views: [TempoCarView]) async -> [String] {
    let system = FakeActivitySystem()
    let live = TempoLiveActivity(system)
    live.update(pace(nil, over: nil))
    for view in views {
      await live.settled()
      live.update(view)
    }
    await live.settled()
    return Array(system.log.dropFirst(2))
  }

  func testTheAveragePopsUpOnceWhenItPassesTheLimit() async {
    let log = await log([
      pace(99, over: false), pace(101, over: true), pace(102, over: true), pace(103, over: true),
    ])
    XCTAssertEqual(log, ["update", "popup", "update", "update"])
  }

  func testItPopsUpAgainOnlyAfterTheAverageWasBelowTheLimit() async {
    let log = await log([
      pace(101, over: true), pace(100, over: nil), pace(101, over: true),
      pace(99, over: false), pace(101, over: true),
    ])
    XCTAssertEqual(log, ["popup", "update", "update", "update", "popup"])
  }

  func testLostGPSDoesNotRepeatThePopUp() async {
    let log = await log([
      pace(101, over: true), pace(nil, over: nil), pace(102, over: true),
    ])
    XCTAssertEqual(log, ["popup", "update", "update"])
  }

  func testANewSectionPopsUpOnItsOwn() async {
    let log = await log([pace(101, over: true), pace(105, over: true, section: "B")])
    XCTAssertEqual(log, ["popup", "popup"])
  }

  func testNothingPopsUpWithAlertsOff() async {
    let log = await log([pace(101, over: true, alerts: false)])
    XCTAssertEqual(log, ["update"])
  }

  func testAPopUpWaitingBehindASlowSystemIsNotLost() async {
    let system = FakeActivitySystem()
    system.slow = true
    let live = TempoLiveActivity(system)
    live.update(pace(98, over: false))
    await live.settled()
    live.update(pace(99, over: false))
    try? await Task.sleep(for: .milliseconds(10))
    for average in 101...104 { live.update(pace(average, over: true)) }
    await live.settled()
    XCTAssertEqual(Array(system.log.dropFirst(2)), ["update", "popup"])
  }

  func testTheNextDrivePopsUpAgain() async {
    let system = FakeActivitySystem()
    let live = TempoLiveActivity(system)
    for _ in 1...2 {
      live.update(pace(101, over: true))
      await live.settled()
      live.update(pace(102, over: true))
      await live.settled()
      live.end(nil)
      await live.settled()
    }
    XCTAssertEqual(system.log.filter { $0 == "popup" }.count, 2)
  }

  func testThePopUpSaysTheAverageAndTheLimit() {
    let sl = pace(104, over: true)
    XCTAssertEqual(sl.popUpTitle, "Povprečje 104 km/h")
    XCTAssertEqual(sl.popUpBody, "Omejitev 100 km/h. Hitrost zmanjšaj postopoma, ko je varno.")
  }

  func testApproachingShowsTheDistanceInsteadOfTheTripAverage() {
    var map: [String: Any] = [
      "phase": "approaching", "status": "", "averageKmh": 74, "remaining": "0,6 km",
    ]
    let view = TempoCarView(map: map)!
    XCTAssertEqual(view.distanceToStart(stale: false), "0,6 km")
    XCTAssertNil(view.distanceToStart(stale: true))
    map["phase"] = "measuring"
    XCTAssertNil(TempoCarView(map: map)!.distanceToStart(stale: false))
  }
}
