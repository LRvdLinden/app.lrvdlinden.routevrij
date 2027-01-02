import Foundation

/// Wat je onderweg kunt melden, in de volgorde van het meldscherm. De server kent alleen deze codes. Een flitser is een snelheidscontrole, nooit een alcoholcontrole.
enum MeldSoort: String, Codable, CaseIterable, Identifiable, Sendable {
    case flitser, flitspaal, pech, ongeval, werk, file, wegdek, obstakel, dier, persoon, spookrijder, glad, limiet, verkeerscamera, zicht
    var id: String { rawValue }
    var naam: String {
        switch self {
        case .flitser: tr("Flitser"); case .flitspaal: tr("Flitspaal"); case .pech: tr("Stilstaand voertuig"); case .ongeval: tr("Ongeval"); case .werk: tr("Werkzaamheden")
        case .file: tr("File"); case .wegdek: tr("Slecht wegdek"); case .obstakel: tr("Voorwerp"); case .dier: tr("Dier op de weg"); case .persoon: tr("Persoon op de weg")
        case .spookrijder: tr("Spookrijder"); case .glad: tr("Slipgevaar"); case .limiet: tr("Maximumsnelheid"); case .verkeerscamera: tr("Verkeerscamera"); case .zicht: tr("Slecht zicht")
        }
    }
    /// Voor het rooster in CarPlay, waar ongeveer 14 tekens passen.
    var kort: String {
        guard naam.count > 14 || self == .werk || self == .verkeerscamera else { return naam }
        return switch self {
        case .pech: tr("Pechauto"); case .werk: tr("Wegwerk"); case .wegdek: tr("Wegdek"); case .dier: tr("Dier"); case .persoon: tr("Persoon"); case .limiet: tr("Limiet"); case .verkeerscamera: tr("Camera"); default: naam
        }
    }
    var symbool: String {
        switch self {
        case .flitser, .flitspaal: "camera.fill"; case .file: "car.2.fill"; case .ongeval: "car.side.rear.and.collision.and.car.side.front"; case .pech: "car.side.fill"; case .werk: "cone.fill"
        case .wegdek: "road.lanes"; case .obstakel: "exclamationmark.triangle.fill"; case .dier: "pawprint.fill"; case .persoon: "figure.walk"; case .spookrijder: "arrow.uturn.down"
        case .glad: "snowflake"; case .limiet: "gauge.with.dots.needle.67percent"; case .verkeerscamera: "video.fill"; case .zicht: "cloud.fog.fill"
        }
    }
    /// Alleen in Nederland: waarschuwen voor controles mag elders niet, of we hebben er geen kaart van.
    var alleenNl: Bool { [.flitser, .flitspaal, .verkeerscamera].contains(self) }
    static let limieten = [15, 30, 50, 60, 70, 80, 90, 100, 110, 120, 130]
}
