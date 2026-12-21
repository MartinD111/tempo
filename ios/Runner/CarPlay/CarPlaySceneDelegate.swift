import CarPlay
import UIKit

/// Apple CarPlay scene delegate serving two automotive-safe Slovenian templates:
/// 1. `Vožnja` (`CPInformationTemplate`) — live average speed, limit, smart pacing & tunnel status
/// 2. `Odseki` (`CPListTemplate`) — Slovenian A1/A2/H4 average-speed sections grouped by highway
@available(iOS 14.0, *)
class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var interfaceController: CPInterfaceController?
  private var driveTemplate: CPInformationTemplate?
  private var sectionsTemplate: CPListTemplate?

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didConnect interfaceController: CPInterfaceController
  ) {
    self.interfaceController = interfaceController

    let drive = CPInformationTemplate(
      title: "TEMPO",
      layout: .leading,
      items: buildDriveItems(from: CarPlayBridge.shared.telemetry),
      actions: []
    )
    drive.tabTitle = "Vožnja"
    drive.tabImage = UIImage(systemName: "speedometer")
    self.driveTemplate = drive

    let sections = CPListTemplate(
      title: "Odseki",
      sections: buildHighwaySections(from: CarPlayBridge.shared.sections)
    )
    sections.tabTitle = "Odseki"
    sections.tabImage = UIImage(systemName: "road.lanes")
    self.sectionsTemplate = sections

    let tabBar = CPTabBarTemplate(templates: [drive, sections])
    interfaceController.setRootTemplate(tabBar, animated: true, completion: nil)

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleTelemetryUpdate),
      name: .carPlayTelemetryDidUpdate,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleSectionsUpdate),
      name: .carPlaySectionsDidUpdate,
      object: nil
    )
  }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didDisconnectInterfaceController interfaceController: CPInterfaceController
  ) {
    NotificationCenter.default.removeObserver(self)
    self.interfaceController = nil
    self.driveTemplate = nil
    self.sectionsTemplate = nil
  }

  @objc private func handleTelemetryUpdate() {
    guard let driveTemplate else { return }
    driveTemplate.items = buildDriveItems(from: CarPlayBridge.shared.telemetry)
  }

  @objc private func handleSectionsUpdate() {
    guard let sectionsTemplate else { return }
    sectionsTemplate.updateSections(
      buildHighwaySections(from: CarPlayBridge.shared.sections)
    )
  }

  private func buildDriveItems(from t: CarPlayTelemetry) -> [CPInformationItem] {
    if t.phase == "active" || t.phase == "completed" {
      let sectionTitle = "\(t.sectionHighway) \(t.sectionName)".trimmingCharacters(in: .whitespaces)
      let avgTitle = t.phase == "completed" ? "Končno povprečje" : "Povprečna hitrost"
      let speedDetail = "\(t.averageSpeedKmh) km/h (omejitev \(t.speedLimitKmh) km/h)"
      let currentDetail = t.inTunnel
        ? "Tunel · čakam GPS (čas teče)"
        : "\(t.currentSpeedKmh) km/h"
      let remDetail = "\(t.remainingKmText) · \(t.remainingTimeText)"

      return [
        CPInformationItem(title: "Odsek", detail: sectionTitle),
        CPInformationItem(title: avgTitle, detail: speedDetail),
        CPInformationItem(title: "Priporočilo", detail: t.pacingLabel),
        CPInformationItem(title: "Trenutna hitrost", detail: currentDetail),
        CPInformationItem(title: "Preostalo", detail: remDetail),
      ]
    } else {
      let nextDetail: String
      if !t.sectionName.isEmpty {
        nextDetail = "\(t.sectionHighway) \(t.sectionName) (\(t.approachText), \(t.speedLimitKmh) km/h)"
      } else {
        nextDetail = "Ni aktivnega odseka"
      }

      return [
        CPInformationItem(title: "Stanje", detail: "Pripravljenost"),
        CPInformationItem(title: "Trenutna hitrost", detail: "\(t.currentSpeedKmh) km/h"),
        CPInformationItem(title: "Naslednji odsek", detail: nextDetail),
        CPInformationItem(title: "GPS", detail: t.gpsLabel),
      ]
    }
  }

  private func buildHighwaySections(from items: [CarPlaySectionItem]) -> [CPListSection] {
    let grouped = Dictionary(grouping: items, by: { $0.highway })
    let order = ["A1", "A2"]
    return order.compactMap { hw in
      guard let group = grouped[hw], !group.isEmpty else { return nil }
      let rows: [CPListItem] = group.map { sec in
        let kmText = String(format: "%.1f", sec.lengthKm).replacingOccurrences(of: ".", with: ",")
        return CPListItem(
          text: sec.name,
          detailText: "\(sec.direction) · \(kmText) km · Omejitev \(sec.speedLimitKmh) km/h"
        )
      }
      return CPListSection(items: rows, header: "Avtocesta \(hw)", sectionIndexTitle: hw)
    }
  }
}
