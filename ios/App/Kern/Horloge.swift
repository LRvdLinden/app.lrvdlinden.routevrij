import CoreLocation
import UIKit
import WatchConnectivity

/// De Apple Watch: geeft de rit door en voert uit wat je op de Watch tikt. De iPhone rekent, de Watch toont.
@MainActor
final class Horloge: NSObject {
    static let shared = Horloge()
    private enum Klaar { case naar(Plek), verder }
    /// Op de Watch gevraagd terwijl Routevrij hier niet open was; gaat door zodra je de app opent.
    private var klaargezet: (wat: Klaar, at: Date)?
    private var vorig = RitBericht(), verstuurd = Date.distantPast, context = Date.distantPast
    private var ritNr: Int64?, nummer: Int64 = 0
    private var klok: Task<Void, Never>?
    private var rit: Rit { .shared }

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self; WCSession.default.activate()
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in Task { @MainActor in await Horloge.shared.geopend() } }
        kijk(); kijkPlekken()
    }

    // MARK: Naar de Watch

    private var sessie: WCSession? {
        guard WCSession.isSupported() else { return nil }
        let s = WCSession.default; return s.activationState == .activated && s.isPaired && s.isWatchAppInstalled ? s : nil
    }
    /// De application context vervangt altijd alles, dus gaat alles samen.
    func stuurAlles() {
        guard let s = sessie else { return }
        var c: [String: Any] = ["plaatsen": plaatsen]; let j = JSONEncoder()
        if let d = try? j.encode(genummerd(maak())) { c["rit"] = d }
        context = .now; try? s.updateApplicationContext(c)
    }
    /// Alleen of ze zijn ingevuld, niet waar ze zijn.
    private var plaatsen: [String] { (Plaatsen.shared.thuis == nil ? [] : [Plek.thuisId]) + (Plaatsen.shared.werk == nil ? [] : [Plek.werkId]) }

    private func kijk() {
        withObservationTracking { _ = (rit.fase, rit.gepauzeerd, rit.zoekt, rit.stap, rit.versie, rit.op, rit.verkeerVersie, NaviInstellingen.shared.horloge) } onChange: { Task { @MainActor in Self.shared.kijk(); Self.shared.bij() } }
    }
    private func kijkPlekken() {
        withObservationTracking { _ = (Plaatsen.shared.thuis, Plaatsen.shared.werk) } onChange: { Task { @MainActor in Self.shared.kijkPlekken(); Self.shared.stuurAlles() } }
    }

    /// Meteen bij iets nieuws, anders hooguit elke twee seconden. Sta je stil, dan om de vier seconden, zodat de Watch weet dat we er nog zijn.
    private func bij() {
        let b = maak(), nieuw = b.sleutel != vorig.sleutel
        if b.fase == .rijden { if klok == nil { klok = Task { [weak self] in while !Task.isCancelled { try? await Task.sleep(for: .seconds(4)); if !Task.isCancelled { self?.bij() } } } } } else { klok?.cancel(); klok = nil }
        guard nieuw || (b.fase == .rijden && Date.now.timeIntervalSince(verstuurd) >= 2) else { return }
        let fase = b.fase != vorig.fase; vorig = b; verstuurd = .now
        guard let s = sessie else { return }
        // na stop, pauze of aankomst staat de locatie uit en zou iOS de app meteen stilzetten
        if fase, b.fase != .rijden { let t = UIApplication.shared.beginBackgroundTask(); Task { try? await Task.sleep(for: .seconds(3)); UIApplication.shared.endBackgroundTask(t) } }
        if s.isReachable, let d = try? JSONEncoder().encode(genummerd(b)) { s.sendMessage(["rit": d], replyHandler: nil) { _ in } }
        if fase || (!s.isReachable && (nieuw || Date.now.timeIntervalSince(context) > 30)) { stuurAlles() }
    }
    private func genummerd(_ b: RitBericht) -> RitBericht {
        var b = b; b.at = .now; nummer = max(nummer + 1, Int64(Date.now.timeIntervalSince1970 * 1000)); b.nr = nummer; return b
    }

    private func maak() -> RitBericht {
        var b = RitBericht(); let i = NaviInstellingen.shared
        b.tikken = i.horloge; b.doel = rit.doel?.naam ?? ""; b.vervoer = rit.vervoer.rawValue
        switch rit.fase {
        case .rijden: b.fase = rit.gepauzeerd ? .pauze : .rijden
        case .er: b.fase = .er
        default: ritNr = nil; b.doel = ""; return b
        }
        let nr = ritNr ?? Int64(Date.now.timeIntervalSince1970); ritNr = nr; b.rit = nr
        b.aankomst = rit.aankomst; b.seconden = rit.restSeconden; b.rest = Int(rit.restMeters)
        guard b.fase != .er, let s = rit.huidig, let route = rit.route, let spoor = rit.spoor else { return b }
        b.zoekt = rit.zoekt; b.stap = "\(rit.versie).\(rit.stap)"; b.soort = s.soort; b.pijl = s.pijl; b.weg = Self.weg(s); b.meters = Int(rit.totStap)
        b.kop = rit.totStap > 4000 && s.soort != "aankomst" ? tr("Blijf op deze weg") : s.kop
        if rit.vervoer == .auto { b.dichtbij = max(50, min(150, Int(rit.snelheid / 3.6 * 5))) } else { b.ver = 30; b.dichtbij = 10 }
        if let l = s.stroken, rit.totStap < 2500 { b.stroken = l.map { .init(p: $0.p, g: $0.g, k: $0.k) }; b.baan = NaviTekst.stroken(l) }
        if rit.stap < min(route.stappen.count, spoor.stapOp.count) {
            let l = rit.stap..<min(route.stappen.count, spoor.stapOp.count, rit.stap + 10)
            b.hierna = l.map { let x = route.stappen[$0]; return .init(soort: x.soort, pijl: x.pijl, kop: x.kop, weg: Self.weg(x), verder: Int(spoor.stapOp[$0] - spoor.stapOp[l.lowerBound])) }
        }
        b.letOp = letOp()
        if i.palen, let p = rit.hecto { b.paal = [p.weg, p.zijde, p.getal, p.letter]; b.gemeente = p.gemeente }
        return b
    }
    private static func weg(_ s: NaviStap) -> String {
        let n = s.sub.isEmpty ? s.weg : s.sub
        guard let b = s.bord, !b.isEmpty, !n.hasPrefix(b) else { return n }
        return n.isEmpty ? b : "\(b) \(n)"
    }
    /// Hetzelfde als op de iPhone. Flitspalen en trajectcontroles zijn er alleen als je die daar aanzette.
    private func letOp() -> RitBericht.LetOp? {
        if let t = rit.traject {
            let g = t.gemiddeld.map { NaviTekst.gemiddeld($0, t.limiet) }
            return .init(id: "t" + t.id, soort: "traject", icoon: NaviTekst.symbool("traject"), tekst: g ?? tr("Trajectcontrole"), fel: t.teHard, tik: true)
        }
        if let f = rit.flits { let d = Double(f.op) - rit.op; return .init(id: "f" + f.id, soort: f.soort, icoon: NaviTekst.symbool(f.soort), tekst: NaviTekst.standaard(f.soort), meters: Int(d), fel: d < 600, tik: d <= 600) }
        // zelfde grens als de stem; wegwerk melden we wel, maar zonder trillen
        let grens = max(600, rit.snelheid * 15), telt: Set<String> = ["file", "ongeval", "pech", "obstakel", "kruis", "dicht", "brug", "zicht", "glad", "dier", "persoon", "wegdek", "spookrijder", "hulpdienst"]
        func ver(_ x: NaviMelding) -> Double { Double(x.op) - rit.op }
        let dichtbij = rit.komend.first { telt.contains($0.soort) && ver($0) > 50 && ver($0) <= grens }
        if dichtbij == nil, let b = rit.tekstbord, b.letOp, let z = b.zin, case let d = Double(b.op) - rit.op, d > 50, d <= max(900, grens) { return .init(id: "b" + b.id, soort: "bord", icoon: "signpost.right.fill", tekst: z, meters: Int(d), fel: true, tik: true) }
        guard let x = dichtbij ?? rit.straks else { return nil }
        let d = ver(x), hulp = x.soort == "hulpdienst"
        return .init(id: "v" + x.id, soort: x.soort, icoon: NaviTekst.symbool(x.soort), tekst: NaviTekst.melding(x), meters: d > 50 && !hulp ? Int(d) : nil, fel: hulp, tik: dichtbij != nil)
    }

    // MARK: Van de Watch

    private func doe(_ o: RitBericht.Opdracht, _ naar: String) async -> (ok: Bool, tekst: String) {
        switch o {
        case .stand: return (true, "")
        case .start: return await begin(naar)
        case .stop: klaargezet = nil; await SnelStart.doe(.stop); return (true, "")
        case .pauze:
            guard rit.fase == .rijden else { return (false, tr("Er loopt nu geen rit.")) }
            await SnelStart.doe(.pauzeer); return (true, "")
        case .hervat:
            guard rit.gepauzeerd || (!rit.bezig && Rit.bewaard != nil) else { return (false, tr("Er loopt nu geen rit.")) }
            // op de achtergrond geeft iOS geen locatie meer na een pauze
            guard open else { klaargezet = (.verder, .now); return (false, tr("Pak je iPhone erbij en open Routevrij. Je rit gaat dan vanzelf verder.")) }
            verder(); return (true, "")
        }
    }
    private var open: Bool { UIApplication.shared.applicationState == .active }
    private func verder() { if rit.gepauzeerd { rit.hervat() } else if !rit.bezig, let b = Rit.bewaard { rit.verder(b) } }

    private func begin(_ naar: String) async -> (ok: Bool, tekst: String) {
        let p: Plek
        switch naar {
        case Plek.thuisId: guard let t = Plaatsen.shared.thuis else { return (false, tr("Vul eerst je thuisadres in op je iPhone.")) }; p = t
        case Plek.werkId: guard let w = Plaatsen.shared.werk else { return (false, tr("Vul eerst je werkadres in op je iPhone.")) }; p = w
        default: return (false, tr("Vul eerst je adressen in op je iPhone."))
        }
        guard UserDefaults.standard.bool(forKey: "onboarding.done") else { return (false, tr("Open Routevrij eerst een keer op je iPhone.")) }
        guard rit.fase != .rijden else { return (false, tr("Er loopt al een rit. Stop die eerst.")) }
        let mag = Staat.shared.locatie.toestemming
        guard mag != .denied, mag != .restricted else { return (false, tr("Zet je locatie voor Routevrij aan bij Instellingen op je iPhone.")) }
        // een rit starten mag van iOS alleen met de app open: daarbuiten krijgen we geen locatie
        guard open else {
            klaargezet = (.naar(p), .now)
            return (false, tr("Pak je iPhone erbij en open Routevrij. Je rit start dan vanzelf."))
        }
        if mag == .notDetermined { rijd(p); return (false, tr("Geef op je iPhone toestemming voor je locatie en start de navigatie daar.")) }
        do { rijd(p); try await SiriRit.vertrek(); return (true, "") }
        catch let f as SiriFout { return (false, f.tekst) }
        catch { return (false, tr("Starten lukt nu niet. Probeer het op je iPhone.")) }
    }
    private func rijd(_ p: Plek) { klaargezet = nil; Staat.shared.venster = nil; Staat.shared.rijd(p) }

    /// Routevrij is open: ga door met wat je op de Watch vroeg, als dat net was.
    private func geopend() async {
        guard let k = klaargezet else { return }; klaargezet = nil
        guard k.at.timeIntervalSinceNow > -300 else { return }
        switch k.wat {
        case .verder: verder()
        case .naar(let p): guard !rit.bezig else { return }; rijd(p); Melder.shared.toon(tr("Gestart vanaf je Watch")); try? await SiriRit.vertrek()
        }
    }
    fileprivate func beantwoord(_ o: String, _ naar: String) async -> [String: Any] {
        guard let w = RitBericht.Opdracht(rawValue: o) else { return ["ok": false, "tekst": "Werk Routevrij bij op je iPhone."] }
        let a = await doe(w, naar)
        var u: [String: Any] = ["ok": a.ok, "tekst": a.tekst, "plaatsen": plaatsen]
        if let d = try? JSONEncoder().encode(genummerd(maak())) { u["rit"] = d }
        return u
    }
    fileprivate func bereikbaar() { if vorig.fase != .uit { vorig = RitBericht(); verstuurd = .distantPast; bij() } }
}

private struct Antwoord: @unchecked Sendable { let stuur: ([String: Any]) -> Void }

extension Horloge: WCSessionDelegate {
    nonisolated func session(_ s: WCSession, activationDidCompleteWith a: WCSessionActivationState, error: Error?) { Task { @MainActor in self.stuurAlles() } }
    nonisolated func sessionDidBecomeInactive(_ s: WCSession) {}
    nonisolated func sessionDidDeactivate(_ s: WCSession) { s.activate() }
    nonisolated func sessionWatchStateDidChange(_ s: WCSession) { Task { @MainActor in self.stuurAlles() } }
    nonisolated func sessionReachabilityDidChange(_ s: WCSession) { Task { @MainActor in self.bereikbaar() } }
    nonisolated func session(_ s: WCSession, didReceiveMessage m: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        let o = m["opdracht"] as? String ?? "", n = m["naar"] as? String ?? "", a = Antwoord(stuur: replyHandler)
        Task { @MainActor in a.stuur(await self.beantwoord(o, n)) }
    }
}
