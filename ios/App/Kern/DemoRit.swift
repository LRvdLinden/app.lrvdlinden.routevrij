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
        let op: [String: Double] = ["navistad": 5250, "navi": 11300, "navibord": 11300, "navibordtijd": 11300, "naviwaar": 11300, "navikruis": 17500, "navifile": 29000, "navirijstrook": 38700, "naviafslag": 42700, "navirotonde": 44640,
                                    "navitraject": 21600, "naviflits": 27200, "navibrug": 32700, "navivraag": 35200, "navipauze": 32700, "navimelden": 32700, "navimenu": 32700, "navilicht": 4700]
        let i = NaviInstellingen.shared
        i.icoon = ["navistad": .auto, "navibrug": .auto, "navilicht": .stip][s] ?? .pijl
        i.flits = ["navitraject", "naviflits", "navimee"].contains(s); i.teHard = s == "navitraject"
        i.kaart = s.hasSuffix("sat") ? .satelliet : s.hasSuffix("plat") ? .normaal : .drieD
        if s.hasPrefix("naviinst") || s == "naviadres" { return }
        if s == "navipaal" { Staat.shared.venster = .bestemming; return }
        if s == "navibestemming" { Staat.shared.venster = .bestemming; return }
        let extra = ["navistops", "navivertrek", "navikeuze", "navikeuze2"].contains(s)
        var routes = a.routes
        routes[0].lichten = [4960, 5160, 5640]
        routes[0].flits = [.init(id: "t1", soort: "traject", op: 19000, lengte: 6000, limiet: 100), .init(id: "f1", soort: "flitspaal", op: 27650, limiet: 130), .init(id: "f2", soort: "flitser", op: 40100, limiet: 100, n: 3)]
        if ["navibrug", "navivraag"].contains(s) { let p = Spoor(routes[0]).plek(33900); routes[0].verkeer = [.init(id: "b1", soort: "brug", tekst: tr("Brug open"), lat: p.latitude, lon: p.longitude, op: 33900)] }
        if extra, routes.count > 1 { if let r = try? JSONDecoder().decode(NaviRoute.self, from: Data(DemoTaal.antwoord(binnendoor).utf8)) { routes.append(r); routes[2].kenmerk = "zonder snelweg"; routes[2].snelweg = false } }
        Palen.shared.lees(); i.borden = .uit
        if s.hasPrefix("navibord") {
            i.borden = .alles; let tijd = s == "navibordtijd", m = 11300 + (tijd ? 600 : 800), p = Spoor(routes[0]).plek(Double(m))
            routes[0].verkeer = []; routes[0].borden = [NaviBord(id: "d", soort: tijd ? "tijd" : "letop", regels: [], lat: p.latitude, lon: p.longitude, op: m, zin: tijd ? nil : tr("N3 dicht richting Dordrecht: volg Breda"), beeld: Data(base64Encoded: tijd ? bordTijd : bordDicht), tijden: tijd ? [.init(weg: "A1", naar: "", min: 10), .init(weg: "N2", naar: "", min: 11)] : [])]
        }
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
        case "naviwaar": blad = .waar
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
    /// Echte borden van 1 januari 2027, voor de voorbeelden.
    private static let bordDicht = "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"
    private static let bordTijd = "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"
}
#endif
