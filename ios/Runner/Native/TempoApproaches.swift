import CoreLocation
import Foundation

#if canImport(Flutter)
  import Flutter
#endif

/// Wake regions upstream of each section, read from the catalog that Dart uses.
enum TempoApproaches {
  struct Region {
    let id: String
    let center: CLLocationCoordinate2D
    let radius: CLLocationDistance
  }

  private struct Catalog: Decodable {
    let sections: [Section]
    struct Section: Decodable {
      let id: String
      let approach: Approach?
    }
    struct Approach: Decodable {
      let target: [Double]?
      let regions: [Circle]
    }
    struct Circle: Decodable {
      let id: String
      let center: [Double]
      let radiusMeters: Double
    }
  }

  /// The catalog asset that Dart reads, from the app bundle.
  static var bundled: Data {
    #if canImport(Flutter)
      let key = FlutterDartProject.lookupKey(forAsset: "assets/data/catalog.json")
      if let path = Bundle.main.path(forResource: key, ofType: nil),
        let data = FileManager.default.contents(atPath: path)
      {
        return data
      }
    #endif
    return Data()
  }

  /// Same ids as Android. A catalog that does not decode gives no regions.
  static func parse(_ data: Data) -> [Region] {
    var regions: [Region] = []
    for section in sections(data) {
      for circle in section.approach?.regions ?? [] {
        guard let center = point(circle.center) else { return [] }
        regions.append(
          Region(id: "\(section.id)/\(circle.id)", center: center, radius: circle.radiusMeters))
      }
    }
    return regions
  }

  /// Whether any section entrance is this close.
  static func isNear(
    _ place: CLLocationCoordinate2D, within meters: CLLocationDistance, catalog: Data = bundled
  ) -> Bool {
    let here = CLLocation(latitude: place.latitude, longitude: place.longitude)
    return sections(catalog).contains { section in
      guard let target = point(section.approach?.target ?? []) else { return false }
      return here.distance(from: CLLocation(latitude: target.latitude, longitude: target.longitude))
        <= meters
    }
  }

  private static func sections(_ data: Data) -> [Catalog.Section] {
    (try? JSONDecoder().decode(Catalog.self, from: data))?.sections ?? []
  }

  private static func point(_ pair: [Double]) -> CLLocationCoordinate2D? {
    pair.count == 2 ? CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1]) : nil
  }
}
