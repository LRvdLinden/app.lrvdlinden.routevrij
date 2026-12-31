import Foundation

/// Opslag op dit toestel. Niets hiervan gaat naar een server of naar iCloud.
enum Winkel {
    static let d = UserDefaults(suiteName: Routevrij.groep) ?? .standard
    static func lees<T: Decodable>(_ k: String, _ t: T.Type = T.self) -> T? { d.data(forKey: k).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    static func zet<T: Encodable>(_ k: String, _ v: T?) { if let v, let x = try? JSONEncoder().encode(v) { d.set(x, forKey: k) } else { d.removeObject(forKey: k) } }
}
