import CoreLocation
import UIKit

/// Melden en bevestigen, voor de rit en voor Meerijden. We sturen soort, plek, richting en een willekeurige code; de server wist alles na 24 uur.
@MainActor @Observable
final class Melder {
    static let shared = Melder()
    struct Vraag: Identifiable, Equatable { let id: String, soort: String, tekst: String, tot: Date }

    /// Korte tekst onder in beeld, bijvoorbeeld "Dank je, gemeld".
    private(set) var bericht: String?
    /// "Is dit er nog?", acht seconden lang.
    var vraag: Vraag?
    @ObservationIgnored private var eigen: Set<String> = []
    @ObservationIgnored private var gevraagd: Set<String> = []
    @ObservationIgnored private var berichtTaak: Task<Void, Never>?

    /// Een willekeurig nummer, alleen bij een melding of een antwoord dat je zelf geeft. Elke dag een nieuw, zodat meldingen van verschillende dagen niet te koppelen zijn.
    static var nummer: String {
        let dag = Int(Date.now.timeIntervalSince1970 / 86_400)
        if let n = Winkel.d.string(forKey: "navi.nummer"), Winkel.d.integer(forKey: "navi.nummerDag") == dag { return n }
        let n = UUID().uuidString.lowercased(); Winkel.d.set(n, forKey: "navi.nummer"); Winkel.d.set(dag, forKey: "navi.nummerDag"); return n
    }

    /// Flitsers melden kan alleen in Nederland; daarbuiten is ervoor waarschuwen vaak verboden. De server beslist precies, hier volstaat grof.
    static var keuzes: [MeldSoort] {
        let p = Rit.shared.plek ?? Meerijden.shared.plek ?? Staat.shared.locatie.plek?.coordinate
        let nl = p.map { (50.75...53.6).contains($0.latitude) && (3.3...7.25).contains($0.longitude) } ?? (Taal.land == "NL")
        return MeldSoort.allCases.filter { !$0.alleenNl || nl }
    }

    func toon(_ t: String, _ tijd: Double = 4) {
        berichtTaak?.cancel(); bericht = t; UIAccessibility.post(notification: .announcement, argument: t)
        berichtTaak = Task { try? await Task.sleep(for: .seconds(tijd)); if !Task.isCancelled { bericht = nil } }
    }

    func meld(_ s: MeldSoort, _ waarde: Int? = nil, bij p: CLLocation) async -> Bool {
        struct Body: Encodable { let v = 3; let soort: String, lat, lon: Double, koers: Int?, waarde: Int?, install: String }
        struct Uit: Decodable { let mid: String? }
        let (d, code) = await stuur("navi/melding", Body(soort: s.rawValue, lat: p.coordinate.latitude, lon: p.coordinate.longitude, koers: p.speed > 3 && p.course >= 0 ? Int(p.course) % 360 : nil, waarde: waarde, install: Self.nummer))
        guard code == 200, let d else { toon(code == 400 && s.alleenNl ? tr("Dit melden kan alleen in Nederland.") : fout(d, code)); return false }
        if let m = (try? JSONDecoder().decode(Uit.self, from: d))?.mid { eigen.insert(m) }
        switch s {
        case .spookrijder, .persoon: toon(tr("Gemeld. Is er direct gevaar? Bel 112."), 9)
        case .limiet, .verkeerscamera: toon(tr("Dank je, we kijken het na."))
        default: toon(tr("Dank je, gemeld"))
        }
        return true
    }
    func antwoord(_ ja: Bool) {
        guard let v = vraag else { return }; vraag = nil
        struct Body: Encodable { let mid: String, ja: Bool, install: String }
        Task { let (_, code) = await stuur("navi/melding/stem", Body(mid: v.id, ja: ja, install: Self.nummer)); if code == 200 { toon(tr("Dank je wel")) } }
    }

    /// Je eigen melding hoef je niet te horen en niet te bevestigen.
    func isEigen(_ m: String?) -> Bool { m.map { eigen.contains($0) } ?? false }
    func magVragen(_ m: String?) -> Bool { m.map { !eigen.contains($0) && !gevraagd.contains($0) } ?? false }
    func vraagNa(_ m: String?, _ soort: String, _ tekst: String) {
        guard let m, gevraagd.insert(m).inserted else { return }
        vraag = Vraag(id: m, soort: soort, tekst: tekst, tot: .now.addingTimeInterval(8))
        Task { try? await Task.sleep(for: .seconds(8)); if vraag?.id == m { vraag = nil } }
    }

    private func stuur(_ pad: String, _ b: some Encodable) async -> (Data?, Int) {
        var r = URLRequest(url: Routevrij.api.appending(path: pad), timeoutInterval: 15); r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try? JSONEncoder().encode(b)
        guard let (d, a) = try? await Net.sessie.data(for: r) else { return (nil, 0) }
        return (d, (a as? HTTPURLResponse)?.statusCode ?? 0)
    }
    private func fout(_ d: Data?, _ code: Int) -> String {
        struct Uit: Decodable { let error: String }
        if Taal.code == "nl", let d, code >= 400, code < 500, code != 404, let u = try? JSONDecoder().decode(Uit.self, from: d) { return u.error }
        return code == 0 ? tr("Melden lukt niet zonder internet.") : tr("Melden lukt nu niet. Probeer het zo nog eens.")
    }
    #if DEBUG
    func demo(_ v: Vraag?, bericht b: String? = nil) { vraag = v; bericht = b }
    #endif
}
