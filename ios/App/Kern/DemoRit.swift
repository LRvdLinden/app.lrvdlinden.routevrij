#if DEBUG
import Foundation

/// Voorbeeldrit van Apeldoorn naar Amersfoort voor schermafbeeldingen. Echte route, verzonnen verkeer.
@MainActor enum DemoRit {
    /// Welk venster open moet in het voorbeeld.
    static var blad: RitScherm.Blad?
    static let garages: [Garage] = [.init(id: "1", naam: "Koestraat", lat: 52.1548, lon: 5.3905, m: 210, plekken: 420, vrij: 138), .init(id: "2", naam: "Beestenmarkt", lat: 52.1575, lon: 5.3935, m: 460, plekken: 350, vrij: 0),
                                    .init(id: "3", naam: "Stadhuisplein", lat: 52.154, lon: 5.381, m: 640, plekken: 280), .init(id: "4", naam: "Sint Jorisplein", lat: 52.1535, lon: 5.384, m: 690, plekken: 500, vrij: 61)]
    private static func voorbeelden() {
        let p = Plaatsen.shared
        p.thuis = Plek(id: Plek.thuisId, naam: tr("Thuis"), lat: 52.2138, lon: 5.9545); p.thuisAdres = "Lindelaan 12, Apeldoorn"; p.thuisVelden = AdresVelden(straat: "Lindelaan", nummer: "12", plaats: "Apeldoorn"); p.werk = Plek(id: Plek.werkId, naam: tr("Werk"), lat: 52.09, lon: 5.11); p.werkAdres = "Domplein 9, Utrecht"
        for x in [Plek.adres("Station Amersfoort Centraal", 52.1537, 5.3738), .adres("Paleis Het Loo", 52.2342, 5.9459), .adres("Kamp 12, Amersfoort", 52.1561, 5.3878)] { p.onthoud(x) }
        let f = Plek.adres(DemoTaal.zin("Oma en opa"), 52.0907, 5.1214); if !p.isFavoriet(f) { p.wissel(f) }
        p.routes = [BewaardeRoute(naam: DemoTaal.zin("Naar het strand"), doel: .adres("Scheveningen", 52.1136, 4.2809), stops: [f])]
    }
    static func start(_ s: String?) {
        guard let s else { return }
        voorbeelden(); guard s.hasPrefix("navi"), let a = try? JSONDecoder().decode(NaviAntwoord.self, from: Data(DemoTaal.antwoord(json).utf8)) else { return }
        // schermnaam → plek op de route in meters
        let op: [String: Double] = ["navistad": 5250, "navi": 11300, "navikruis": 17500, "navifile": 29000, "navirijstrook": 38700, "naviafslag": 42700, "navirotonde": 44640,
                                    "navitraject": 21600, "naviflits": 27200, "navibrug": 32700, "navivraag": 35200, "navipauze": 32700, "navimelden": 32700, "navimenu": 32700, "navilicht": 4700]
        let i = NaviInstellingen.shared
        i.icoon = ["navistad": .auto, "navibrug": .auto, "navilicht": .stip][s] ?? .pijl
        i.flits = ["navitraject", "naviflits", "navimee"].contains(s); i.teHard = s == "navitraject"
        if s.hasPrefix("naviinst") || s == "naviadres" { return }
        if s == "navibestemming" { Staat.shared.venster = .bestemming; return }
        let extra = ["navistops", "navivertrek", "navikeuze", "navikeuze2"].contains(s)
        var routes = a.routes
        routes[0].lichten = [4960, 5160, 5640]
        routes[0].flits = [.init(id: "t1", soort: "traject", op: 19000, lengte: 6000, limiet: 100), .init(id: "f1", soort: "flitspaal", op: 27650, limiet: 130), .init(id: "f2", soort: "flitser", op: 40100, limiet: 100, n: 3)]
        if ["navibrug", "navivraag"].contains(s) { let p = Spoor(routes[0]).plek(33900); routes[0].verkeer = [.init(id: "b1", soort: "brug", tekst: tr("Brug open"), lat: p.latitude, lon: p.longitude, op: 33900)] }
        if extra, routes.count > 1 { if let r = try? JSONDecoder().decode(NaviRoute.self, from: Data(DemoTaal.antwoord(binnendoor).utf8)) { routes.append(r); routes[2].kenmerk = "zonder snelweg"; routes[2].snelweg = false } }
        let rijdt = !extra, stad = Plek.adres("Kamp 12, Amersfoort", 52.1561, 5.3878)
        if s == "navimee" {
            let sp = Spoor(routes[0]); func bij(_ m: Double) -> (Double, Double) { let c = sp.plek(m); return (c.latitude, c.longitude) }
            let b = bij(33300), c = bij(34200), k = Spoor.koers(sp.plek(32700), sp.plek(33300))
            Meerijden.shared.demo([.init(id: "m1", soort: "obstakel", tekst: tr("Iets op de weg"), lat: b.0, lon: b.1, n: 4, gebruiker: true, mid: "m1"), .init(id: "m2", soort: "file", tekst: tr("Langzaam verkeer"), lat: c.0, lon: c.1)], bij: sp.plek(32700), koers: k, kmu: 88); return
        }
        Rit.shared.demo(routes, doel: stad, op: op[s] ?? 0, rijden: rijdt, kmu: ["navistad": 48, "navirotonde": 28, "navifile": 62, "navilicht": 43, "navitraject": 109][s] ?? 96)
        let nu = Date.now
        switch s {
        case "navitraject": Rit.shared.demoExtra(traject: .init(id: "t1", limiet: 100, van: 19000, tot: 25000, begin: nu.addingTimeInterval(-90), op: 21600, nu: nu))
        case "naviflits": Rit.shared.demoExtra(flits: routes[0].flits[1])
        case "navipauze": Rit.shared.demoExtra(pauze: true)
        case "navivraag": Melder.shared.demo(.init(id: "m", soort: "obstakel", tekst: tr("Iets op de weg"), tot: nu.addingTimeInterval(600)))
        case "navimelden": blad = .melden
        case "navimenu": blad = .menu
        case "navigarages": blad = .garages
        case "navivertrek": blad = .vertrek
        case "naviklaar", "naviparkeer", "naviteruglopen":
            let sp = Spoor(routes[0]); Rit.shared.demoAankomst(.init(seconden: 2710, meters: 45_700), op: sp.plek(sp.lengte - 240), geparkeerd: s == "naviparkeer")
        default: break
        }
        if ["navistops", "navikeuze2", "navibrug"].contains(s) {
            let sp = Spoor(routes[0]), p = sp.plek(14000), q = sp.plek(36000)
            Rit.shared.demoHalten((s == "navibrug" ? [] : [Halte(Plek.adres("Bakkerij De Molen", p.latitude, p.longitude))]) + [Halte(Plek.adres("Station Barneveld Noord", q.latitude, q.longitude))])
            if s == "navistops" { blad = .stops }
        }
        if s == "navifile", let r = a.routes.last { Rit.shared.demoVoorstel(.init(kop: tr("%1 minuten sneller", 6), tekst: tr("Via %1", r.via) + ". " + tr("We rijden zo om, tenzij je blijft."), ja: tr("Rijd om"), nee: tr("Blijf op deze route"), route: r, tot: .now.addingTimeInterval(20))) }
        if s == "naviheel" { Rit.shared.overzicht = true }
    }
}
#endif
