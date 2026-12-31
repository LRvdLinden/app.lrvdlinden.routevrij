import ActivityKit
import Observation
import UIKit

/// Houdt de Live Activity gelijk met de rit. Werkt zonder server: tijdens het rijden draait de app door op de locatie.
@MainActor
final class RitActiviteit {
    static let shared = RitActiviteit()
    private var activiteit: Activity<RitAttributen>?
    private var klok: Task<Void, Never>?
    private var vorig: RitAttributen.ContentState?
    private var tijd = Date.distantPast
    private var begonnen = false
    private var wachtrij: Task<Void, Never>?
    private var rit: Rit { .shared }

    /// Bij het starten van de app. Wat er dan nog staat is van een rit die is afgebroken.
    func start() {
        guard !begonnen else { return }; begonnen = true
        let oud = Activity<RitAttributen>.activities
        if !oud.isEmpty { achter { for a in oud { await a.end(nil, dismissalPolicy: .immediate) } } }
        kijk()
    }
    private func kijk() {
        withObservationTracking { _ = (rit.fase, rit.gepauzeerd, rit.zoekt, rit.stap) } onChange: { Task { @MainActor in Self.shared.wissel(); Self.shared.kijk() } }
    }
    private func wissel() {
        switch rit.fase {
        case .rijden:
            bij(nu: true)
            if rit.gepauzeerd { klok?.cancel(); klok = nil }
            else if klok == nil { klok = Task { [weak self] in while !Task.isCancelled { try? await Task.sleep(for: .seconds(3)); if !Task.isCancelled { self?.bij() } } } }
        case .er: klok?.cancel(); klok = nil; aangekomen()
        default: klok?.cancel(); klok = nil; weg()
        }
    }

    private func bij(nu: Bool = false) {
        guard rit.fase == .rijden, let s = stand() else { return }
        guard let a = activiteit, a.activityState == .active || a.activityState == .stale else {
            // weggeveegd door de gebruiker: dan niet opnieuw opdringen
            guard activiteit == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            activiteit = try? Activity.request(attributes: RitAttributen(naam: rit.doel?.naam ?? ""), content: inhoud(s), pushType: nil)
            if activiteit != nil { vorig = s; tijd = .now }
            return
        }
        let sinds = Date.now.timeIntervalSince(tijd)
        // Ver van een afslag is om de tien seconden genoeg. Eens per minuut sowieso, anders denkt iOS dat de rit stilligt.
        guard sinds > 60 || (s != vorig && (nu || sinds >= (rit.totStap > 2000 && s.letOp == vorig?.letOp ? 10 : 3))) else { return }
        vorig = s; tijd = .now
        let c = inhoud(s); achter { await a.update(c) }
    }
    private func inhoud(_ s: RitAttributen.ContentState) -> ActivityContent<RitAttributen.ContentState> {
        ActivityContent(state: s, staleDate: .now + (s.fase == .pauze ? 6 * 3600 : 180), relevanceScore: 100)
    }
    private func aangekomen() {
        guard let a = activiteit else { return }
        var s = vorig ?? .init(fase: .er, aankomst: .now); s.fase = .er; s.aankomst = .now; s.letOp = nil; s.afstand = ""
        let c = ActivityContent(state: s, staleDate: nil); vorig = s
        achter { await a.end(c, dismissalPolicy: .after(.now + 600)) }
    }
    private func weg() {
        guard let a = activiteit else { return }
        activiteit = nil; vorig = nil; tijd = .distantPast
        achter { await a.end(nil, dismissalPolicy: .immediate) }
    }
    /// Op volgorde, zodat een late update nooit na het einde aankomt.
    private func achter(_ f: @escaping @Sendable () async -> Void) {
        // na pauze, stop of aankomst staat de locatie uit en zou iOS de app meteen stilzetten
        let v = wachtrij, tijd = UIApplication.shared.beginBackgroundTask()
        wachtrij = Task { await v?.value; await f(); UIApplication.shared.endBackgroundTask(tijd) }
    }
    /// Voor een knop die de app in de achtergrond wekt: pas klaar als de activiteit is bijgewerkt.
    func klaar() async { wissel(); await wachtrij?.value }

    private func stand() -> RitAttributen.ContentState? {
        guard let s = rit.huidig else { return nil }
        // op hele minuten, anders verandert de stand bij elke meting
        let er = Date(timeIntervalSince1970: (rit.aankomst.timeIntervalSince1970 / 60).rounded() * 60)
        return .init(fase: rit.gepauzeerd ? .pauze : rit.zoekt ? .zoekt : .rijden, soort: s.soort, pijl: s.pijl, kop: s.kop, straat: s.sub.isEmpty ? s.weg : s.sub, afstand: NaviTekst.afstand(rit.totStap),
                     aankomst: er, duur: NaviScherm.duur(rit.restSeconden), rest: NaviTekst.afstand(rit.restMeters), letOp: letOp())
    }
    private func letOp() -> RitAttributen.ContentState.LetOp? {
        if let t = rit.traject {
            let g = t.gemiddeld.map { NaviTekst.gemiddeld($0, t.limiet) }
            return .init(icoon: NaviTekst.symbool("traject"), tekst: g ?? tr("Trajectcontrole"), afstand: nil, fel: t.teHard)
        }
        if let f = rit.flits {
            let d = Double(f.op) - rit.op
            return .init(icoon: NaviTekst.symbool(f.soort), tekst: NaviTekst.standaard(f.soort), afstand: NaviTekst.afstand(d), fel: d < 600)
        }
        guard let x = rit.straks else { return nil }
        let d = Double(x.op) - rit.op
        return .init(icoon: NaviTekst.symbool(x.soort), tekst: NaviTekst.melding(x), afstand: d > 50 && x.soort != "hulpdienst" ? NaviTekst.afstand(d) : nil, fel: x.soort == "hulpdienst")
    }
}

extension NaviTekst {
    static func gemiddeld(_ g: Int, _ max: Int?) -> String { max.map { tr("Gemiddeld %1 km/u, maximaal %2", g, $0) } ?? tr("Gemiddeld %1 km/u", g) }
    /// SF-symbool bij een melding, voor plekken waar onze eigen verkeersborden niet kunnen.
    static func symbool(_ soort: String) -> String {
        switch soort {
        case "werk": "cone.fill"
        case "dicht": "nosign"
        case "kruis": "xmark"
        case "snelheid": "speedometer"
        case "brug": "water.waves"
        case "hulpdienst": "light.beacon.max.fill"
        case "flitspaal", "roodlicht", "flitser": "camera.fill"
        case "traject": "gauge.with.dots.needle.67percent"
        default: MeldSoort(rawValue: soort)?.symbool ?? "exclamationmark.triangle.fill"
        }
    }
}
