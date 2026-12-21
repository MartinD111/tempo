import CoreLocation
import XCTest

@testable import Runner

final class RunnerTests: XCTestCase {
  func testQueueIsBoundedOrderedAndSessionLocal() {
    var capture = TempoCapture()
    capture.begin(source: "manual")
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
    capture.begin(source: "stationaryExit")
    XCTAssertNotEqual(id, capture.sessionId)
    XCTAssertTrue(capture.after(0).isEmpty)
  }

  func testSensorTimeAndReceiptTimeAreDistinct() {
    var capture = TempoCapture()
    capture.begin(source: "manual")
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

  func testApproximateOrRestrictedCannotStartDrive() {
    XCTAssertEqual(TempoCapture.permission(.authorizedAlways, .reducedAccuracy), "approximate")
    XCTAssertEqual(TempoCapture.permission(.authorizedAlways, .fullAccuracy), "granted")
    #if os(iOS)
      XCTAssertEqual(TempoCapture.permission(.authorizedWhenInUse, .fullAccuracy), "granted")
    #endif
    XCTAssertEqual(TempoCapture.permission(.restricted, .fullAccuracy), "restricted")
    XCTAssertEqual(TempoCapture.permission(.denied, .fullAccuracy), "deniedForever")
  }
}
