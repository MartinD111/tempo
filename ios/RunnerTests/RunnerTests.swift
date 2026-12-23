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
    XCTAssertEqual(regions.count, 10)
    XCTAssertEqual(Set(regions.map(\.id)).count, 10)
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
