import Foundation

/// One view of a drive, exactly as Dart sent it. Shared with the widget.
struct TempoCarView: Codable, Hashable {
  var phase: String
  var status: String
  var language: String
  var sectionName: String?
  var limitKmh: Int?
  var averageKmh: Int?
  var sectionAverage: Bool
  var currentKmh: Int?
  var remaining: String?
  var overLimit: Bool
  /// Nil when there is no verdict: at the limit or without a section average.
  var averageOver: Bool?
  var alerts: Bool

  init?(map: [String: Any]?) {
    guard let map, let phase = map["phase"] as? String else { return nil }
    self.phase = phase
    status = map["status"] as? String ?? ""
    language = map["language"] as? String ?? "sl"
    sectionName = map["sectionName"] as? String
    limitKmh = map["limitKmh"] as? Int
    averageKmh = map["averageKmh"] as? Int
    sectionAverage = map["sectionAverage"] as? Bool ?? false
    currentKmh = map["currentKmh"] as? Int
    remaining = map["remaining"] as? String
    overLimit = map["overLimit"] as? Bool ?? false
    averageOver = map["averageOver"] as? Bool
    alerts = map["alerts"] as? Bool ?? false
  }

  static let unknown = "—"

  // A stale view keeps its section and limit. Its speeds are no longer true.
  func average(stale: Bool) -> String { Self.text(averageKmh, stale) }
  func current(stale: Bool) -> String { Self.text(currentKmh, stale) }
  func warns(stale: Bool) -> Bool { overLimit && !stale }
  func averageWarns(stale: Bool) -> Bool { averageOver == true && !stale }
  /// Before a section the way to it matters more than the trip average.
  func distanceToStart(stale: Bool) -> String? {
    phase == "approaching" && !stale ? remaining : nil
  }
  func headline(stale: Bool) -> String {
    stale ? word("Ni svežih podatkov", "No fresh data") : status
  }

  var averageLabel: String {
    sectionAverage
      ? word("Povprečje odseka", "Section average") : word("Povprečje vožnje", "Trip average")
  }
  /// For CarPlay, where the full label would be cut before its last word.
  var shortAverageLabel: String {
    sectionAverage ? word("Povpr. odseka", "Section avg") : word("Povpr. vožnje", "Trip avg")
  }
  var currentLabel: String { word("Trenutna", "Current") }
  var limitLabel: String { word("Omejitev", "Limit") }
  var startLabel: String { word("Do začetka", "To the start") }

  var popUpTitle: String {
    "\(word("Povprečje", "Average")) \(average(stale: false)) km/h"
  }
  var popUpBody: String {
    let advice = word(
      "Hitrost zmanjšaj postopoma, ko je varno.", "Slow down gradually when safe.")
    guard let limitKmh else { return advice }
    return "\(limitLabel) \(limitKmh) km/h. \(advice)"
  }
  var completed: Bool { phase == "completed" }

  private func word(_ sl: String, _ en: String) -> String { language == "en" ? en : sl }
  private static func text(_ kmh: Int?, _ stale: Bool) -> String {
    guard let kmh, !stale else { return unknown }
    return "\(kmh)"
  }
}
