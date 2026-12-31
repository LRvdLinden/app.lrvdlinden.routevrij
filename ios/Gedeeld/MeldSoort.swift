import Foundation

/// Wat je onderweg kunt melden. De server kent alleen deze codes. Een flitser is een snelheidscontrole, nooit een alcoholcontrole.
enum MeldSoort: String, Codable, CaseIterable, Identifiable, Sendable {
    case flitser, file, ongeval, pech, obstakel, zicht, glad
    var id: String { rawValue }
    var naam: String {
        switch self {
        case .flitser: tr("Flitser"); case .file: tr("File"); case .ongeval: tr("Ongeval"); case .pech: tr("Stilstaande auto")
        case .obstakel: tr("Iets op de weg"); case .zicht: tr("Slecht zicht"); case .glad: tr("Glad")
        }
    }
    var symbool: String {
        switch self {
        case .flitser: "camera.fill"; case .file: "car.2.fill"; case .ongeval: "car.side.rear.and.collision.and.car.side.front"; case .pech: "car.side.fill"
        case .obstakel: "exclamationmark.triangle.fill"; case .zicht: "cloud.fog.fill"; case .glad: "snowflake"
        }
    }
}
