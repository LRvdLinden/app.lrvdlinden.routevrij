import CoreLocation
import UIKit

/// Een tekstbord boven of langs de weg, met wat er nu op staat (NDW). De server leest het plaatje; `klopt` zegt of elk teken herkend is.
struct NaviBord: Hashable, Identifiable, Sendable {
    struct Tijd: Hashable, Decodable, Sendable { let weg: String, naar: String; var min: Int? }
    let id: String, soort: String, regels: [String], lat: Double, lon: Double
    /// Meters op de route.
    var op = 0, koers: Int?, zin: String?, beeld: Data?, tijden: [Tijd] = []
    /// Weg dicht, omleiding of werk.
    var letOp: Bool { soort == "letop" }
    var plaatje: UIImage? { beeld.flatMap(UIImage.init(data:)) }
}
extension NaviBord: Decodable {
    private enum K: String, CodingKey { case id, bord, regels, lat, lon, op, koers, zin, beeld, tijden }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        self.init(id: try c.decode(String.self, forKey: .id), soort: (try? c.decode(String.self, forKey: .bord)) ?? "info", regels: (try? c.decode([String].self, forKey: .regels)) ?? [], lat: try c.decode(Double.self, forKey: .lat), lon: try c.decode(Double.self, forKey: .lon),
                  op: (try? c.decode(Int.self, forKey: .op)) ?? 0, koers: try? c.decode(Int.self, forKey: .koers), zin: try? c.decode(String.self, forKey: .zin), beeld: try? c.decode(Data.self, forKey: .beeld), tijden: (try? c.decode([Tijd].self, forKey: .tijden)) ?? [])
    }
}

enum BordKeuze: String, CaseIterable, Identifiable {
    case belangrijk, alles, uit
    var id: String { rawValue }
    var naam: String { switch self { case .belangrijk: tr("Alleen als het belangrijk is"); case .alles: tr("Alle borden"); case .uit: tr("Uit") } }
    func toont(_ b: NaviBord) -> Bool { self == .alles || self == .belangrijk && b.letOp }
}

extension NaviTekst {
    /// Wat de stem zegt. Alleen bij een waarschuwing waarvan elk teken gelezen is.
    static func bord(_ b: NaviBord, over d: Double) -> String? { b.letOp ? b.zin.map { tr("Let op. Over %1 staat op het bord: %2.", gesproken(d), $0) } : nil }
}
extension NaviRoute {
    /// Het eerstvolgende bord dat je wilt zien. Een waarschuwing tonen we eerder dan een reistijd.
    func bord(na op: Double, _ k: BordKeuze) -> NaviBord? { borden.first { let d = Double($0.op) - op; return d > -15 && d < ($0.letOp ? 2500 : 1200) && k.toont($0) } }
    /// Over welke weg van het bord jouw route gaat. Alleen als dat er precies één is.
    func rij(_ b: NaviBord, spoor: Spoor?) -> Int? {
        guard let spoor else { return nil }
        let w = Set(stappen.indices.filter { spoor.stapOp.indices.contains($0) && spoor.stapOp[$0] < Double(b.op) + 25_000 && ($0 + 1 >= spoor.stapOp.count || spoor.stapOp[$0 + 1] > Double(b.op)) }.flatMap { [stappen[$0].weg, stappen[$0].bord ?? ""] }.map { $0.uppercased() })
        let r = b.tijden.indices.filter { !b.tijden[$0].weg.isEmpty && w.contains(b.tijden[$0].weg.uppercased()) }
        return r.count == 1 ? r[0] : nil
    }
}
