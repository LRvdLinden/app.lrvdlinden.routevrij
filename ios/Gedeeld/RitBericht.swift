import Foundation

// Wat de iPhone tijdens een rit aan de Apple Watch vertelt, en wanneer de Watch trilt. Zonder scherm, zodat beide kanten hetzelfde rekenen.
// Er gaat nooit een locatie of coördinaat mee. Tijden en nummers zijn Int64: op oudere Watches is een Int maar 32 bits.

struct RitBericht: Codable, Equatable, Sendable {
    enum Fase: String, Codable, Sendable { case rijden, pauze, er, uit }
    struct Strook: Codable, Equatable, Sendable { let p: [String]; let g: Bool; var k: String? }
    /// `verder`: hoeveel meter na de eerstvolgende handeling.
    struct Stap: Codable, Equatable, Sendable { let soort, pijl, kop, weg: String; let verder: Int }
    /// `tik`: dichtbij genoeg om voor te trillen.
    struct LetOp: Codable, Equatable, Sendable { let id, soort, icoon, tekst: String; var meters: Int?; var fel = false; var tik = false }

    var fase = Fase.uit
    var rit: Int64 = 0, nr: Int64 = 0
    var at = Date.now
    /// Anders bij elke nieuwe handeling, ook na een nieuwe route.
    var stap = ""
    var soort = "", pijl = "recht", kop = "", weg = ""
    var meters = 0
    /// Vanaf hier trilt de Watch: de eerste keer en vlak voor de afslag. De iPhone kent je snelheid.
    var ver = 300, dichtbij = 60
    var stroken: [Strook] = [], baan: String?
    var aankomst = Date.now, seconden = 0, rest = 0
    var letOp: LetOp?
    var doel = "", vervoer = "auto"
    var zoekt = false, tikken = true
    var hierna: [Stap] = []
    /// Het hectometerpaaltje waar je langs rijdt: weg, zijde, getal en letter. Gaat alleen van je iPhone naar je eigen Watch.
    var paal: [String]?, gemeente: String?

    /// Ouder dan dit tonen we geen afslag meer.
    static let vers: TimeInterval = 20
    /// Verandert als de Watch meteen iets moet weten.
    var sleutel: String { "\(fase)|\(rit)|\(stap)|\(meters <= dichtbij ? 2 : meters <= ver ? 1 : 0)|\(letOp.map { $0.tik ? $0.id : "" } ?? "")|\(zoekt)|\(tikken)" }

    /// Van de Watch naar de iPhone.
    enum Opdracht: String { case stand, start, pauze, hervat, stop }
}

/// Bepaalt wanneer de Watch trilt: twee keer per handeling, een keer per waarschuwing en een keer bij aankomst.
struct Tikker {
    enum Tik: Equatable { case links, rechts, actie, waarschuwing, aankomst }
    private var gehad: Set<String> = [], rit: Int64 = -1

    mutating func neem(_ b: RitBericht, meters m: Int) -> Tik? {
        if b.rit != rit { rit = b.rit; gehad = [] }
        guard b.tikken else { return nil }
        if b.fase == .er { return gehad.insert("er").inserted ? .aankomst : nil }
        guard b.fase == .rijden, !b.zoekt else { return nil }
        let een = "1" + b.stap, twee = "2" + b.stap, punt = ["aankomst", "stop"].contains(b.soort)
        if m <= b.dichtbij {
            gehad.insert(een)
            if gehad.insert(twee).inserted, !punt { return Self.soort(b.soort, b.pijl) }
        } else if m <= b.ver, Double(m) > Double(b.dichtbij) * 1.5, gehad.insert(een).inserted { return Self.soort(b.soort, b.pijl) }     // vlak erna komt toch de tweede
        if let w = b.letOp, w.tik, gehad.insert("w" + w.id).inserted { return .waarschuwing }
        return nil
    }
    /// Een rotonde rijd je altijd rechts op, dus daar zegt links of rechts het verkeerde.
    static func soort(_ s: String, _ pijl: String) -> Tik {
        if ["rotonde", "aankomst", "stop"].contains(s) { return .actie }
        return pijl.contains("links") ? .links : pijl.contains("rechts") ? .rechts : .actie
    }
}

/// Op het scherm: 12 km, 1,2 km, 800 m, 40 m.
func ritAfstand(_ m: Double) -> String {
    if m >= 9950 { return "\(Int((m / 1000).rounded())) km" }
    if m >= 950 { return (m / 1000).formatted(.number.precision(.fractionLength(1)).locale(Taal.locale)) + " km" }
    return "\(max(0, m >= 250 ? Int((m / 50).rounded()) * 50 : Int((m / 10).rounded()) * 10)) m"
}
func ritDuur(_ s: Int) -> String { let m = max(1, Int((Double(s) / 60).rounded())); return m < 60 ? tr("%1 min", m) : m % 60 == 0 ? tr("%1 uur", m / 60) : tr("%1 u %2 min", m / 60, m % 60) }
