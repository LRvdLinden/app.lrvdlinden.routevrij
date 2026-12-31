import Foundation

enum Routevrij {
    static let site = URL(string: "https://routevrij.lrvdlinden.app")!
    /// Dezelfde server als Laadvrij; die bewaart geen routes.
    static let api = URL(string: "https://laadvrij.lrvdlinden.app/beheer/api")!
    static let groep = "group.app.lrvdlinden.routevrij"
    /// Een pagina van de site in de taal van de app. Nederlands staat op de hoofdplek.
    static func pagina(_ p: String) -> URL { site.appending(path: (Taal.code == "nl" ? "" : Taal.code + "/") + p + "/") }
}

/// Een plek om heen te gaan.
struct Plek: Codable, Hashable, Identifiable, Sendable { let id: String; let naam: String; let lat: Double; let lon: Double }

func meters(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
    let r = Double.pi / 180, x = (d - b) * r * cos((a + c) / 2 * r), y = (c - a) * r
    return 6_371_000 * (x * x + y * y).squareRoot()
}
