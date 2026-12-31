import CoreLocation
import MapKit

/// Waar je onderweg naar kunt zoeken.
enum LangsSoort: String, CaseIterable, Identifiable {
    case koffie, toilet, supermarkt, eten
    var id: String { rawValue }
    var naam: String { switch self { case .koffie: tr("Koffie"); case .toilet: tr("Toilet"); case .supermarkt: tr("Supermarkt"); case .eten: tr("Eten") } }
    var symbool: String { switch self { case .koffie: "cup.and.saucer.fill"; case .toilet: "toilet.fill"; case .supermarkt: "cart.fill"; case .eten: "fork.knife" } }
    fileprivate var soorten: [MKPointOfInterestCategory] { switch self { case .koffie: [.cafe, .bakery]; case .toilet: [.restroom, .gasStation]; case .supermarkt: [.foodMarket]; case .eten: [.restaurant] } }
}
struct LangsPlek: Identifiable, Hashable { let plek: Plek; let over: Double; let naast: Double; var extra = ""; var id: String { plek.id } }

enum Langs {
    /// Zoekt met Apple Kaarten in een paar gebieden langs het stuk dat nog komt. Hooguit 20, op volgorde van de weg.
    @MainActor static func zoek(_ s: LangsSoort) async -> [LangsPlek]? {
        let rit = Rit.shared
        guard let spoor = rit.spoor else { return nil }
        let van = rit.op, rest = min(spoor.lengte - van, 120_000); guard rest > 100 else { return [] }
        let marge: Double = rit.vervoer == .lopen ? 300 : rit.vervoer == .fiets ? 600 : 1500
        func langs(_ p: Plek, _ extra: String = "") -> LangsPlek? {
            guard let r = spoor.raak(p.punt, koers: nil, vanaf: van + 120, venster: rest), r.naast < marge, r.op > van + 100 else { return nil }
            return LangsPlek(plek: p, over: r.op - van, naast: r.naast, extra: extra)
        }
        let n = max(1, min(6, Int((rest / 9000).rounded(.up)))), straal = max(1500, min(6000, rest / Double(n) / 2 + 1000)), soorten = s.soorten
        var gevonden: [String: LangsPlek] = [:], gelukt = false
        await withTaskGroup(of: [Plek]?.self) { g in
            for i in 0..<n {
                let c = spoor.plek(van + rest * (Double(i) + 0.5) / Double(n))
                g.addTask {
                    let q = MKLocalPointsOfInterestRequest(center: c, radius: straal); q.pointOfInterestFilter = MKPointOfInterestFilter(including: soorten)
                    guard let r = try? await MKLocalSearch(request: q).start() else { return nil }
                    return r.mapItems.compactMap { m in m.name.map { Plek.adres($0, m.placemark.coordinate.latitude, m.placemark.coordinate.longitude) } }
                }
            }
            for await l in g { if let l { gelukt = true; for p in l { if let x = langs(p) { gevonden[p.id] = x } } } }
        }
        return gelukt ? Array(gevonden.values.sorted { $0.over < $1.over }.prefix(20)) : nil
    }
}

/// Parkeergarage bij je bestemming. `vrij` is er alleen als de garage dat live doorgeeft.
struct Garage: Decodable, Hashable, Identifiable, Sendable {
    let id: String, naam: String, lat: Double, lon: Double
    var m: Double?, plekken: Int?, vrij: Int?, open: Bool?
    var plek: Plek { Plek(id: "garage:" + id, naam: naam, lat: lat, lon: lon) }
}
extension Net {
    /// Met POST, zodat je bestemming niet in het adres van het verzoek staat.
    static func garages(_ p: Plek) async throws -> [Garage] {
        struct Body: Encodable { let lat, lon: Double; let straal = 1500 }
        struct Uit: Decodable { let garages: [Garage] }
        var r = URLRequest(url: Routevrij.api.appending(path: "parkeren"), timeoutInterval: 20); r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONEncoder().encode(Body(lat: p.lat, lon: p.lon))
        return try JSONDecoder().decode(Uit.self, from: await haal(r)).garages
    }
}
