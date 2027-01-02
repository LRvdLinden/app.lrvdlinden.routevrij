import CarPlay
import MapKit
import SwiftUI

/// Navigeren op het scherm van de auto. CarPlay geeft een app alleen een eigen kaartvenster met het navigatierecht van Apple
/// (com.apple.developer.carplay-maps, toegekend op 31-12-2026). In het venster staat alleen de kaart: panelen, knoppen en rijstroken gaan
/// altijd via de sjablonen. Het soort afslag gaat als metadata mee voor het scherm achter het stuur (CarPlayAfslag.swift). Zie CARPLAY.md.
@MainActor
final class CarPlayNavi: NSObject, CPMapTemplateDelegate, CPSearchTemplateDelegate, CPInterfaceControllerDelegate, CPSessionConfigurationDelegate {
    private let regelaar: CPInterfaceController, venster: CPWindow, sjabloon = CPMapTemplate(), kaart = RitKaartView(), rit = Rit.shared
    private var sessie: CPNavigationSession?, stap = -1, versie = -1, stroken: CPManeuver?, klok: Task<Void, Never>?, manoeuvres: [CPManeuver] = [], afslagen: CarPlayAfslag?, eerder: [CarPlayAfslag] = [], schatting = "", metStroken = false, metDaarna = false
    private var fase = Rit.Fase.uit, knopstand = "", actief = true, pauze = false
    private let mee = Meerijden.shared, melder = Melder.shared
    private var auto: CPSessionConfiguration?, luisteraar: Luisteraar?, stemblad: CPVoiceControlTemplate?, zoektaak: Task<Void, Never>?, vondsten: [Vondst] = []
    /// Veel auto's zetten het toetsenbord uit zodra je rijdt. Dan is inspreken de weg.
    private var magTypen: Bool { !(auto?.limitedUserInterfaces.contains(.keyboard) ?? false) }
    /// De melding die nu in beeld staat, met een sleutel om hem te herkennen, en wat al gezien of weggetikt is.
    private var alarm: (sleutel: String, beeld: CPNavigationAlert)?, gezien: Set<String> = []

    init(_ c: CPInterfaceController, _ w: CPWindow) {
        regelaar = c; venster = w; super.init()
        w.rootViewController = CarPlayKaart(kaart)
        sjabloon.mapDelegate = self; sjabloon.guidanceBackgroundColor = UIColor(Color(vast: 0x44209A)); sjabloon.automaticallyHidesNavigationBar = true; sjabloon.hidesButtonsWithNavigationBar = false
        c.delegate = self; auto = CPSessionConfiguration(delegate: self)
        c.setRootTemplate(sjabloon, animated: false) { _, _ in }
        if rit.plek == nil { Staat.shared.locatie.start() }
        klok = Task { [weak self] in while !Task.isCancelled { self?.ververs(); try? await Task.sleep(for: .seconds(1)) } }
        knoppen()
    }
    func weg() { luisteraar?.stop(); zoektaak?.cancel(); klok?.cancel(); sessie?.cancelTrip(); actief = false; venster.rootViewController = nil }

    /// Hooguit twee knoppen links en twee rechts.
    private func knoppen() {
        func knop(_ t: String, _ f: @escaping @MainActor (CarPlayNavi) -> Void) -> CPBarButton { CPBarButton(title: t) { [weak self] _ in if let self { f(self) } } }
        func beeldknop(_ n: String, _ f: @escaping @MainActor (CarPlayNavi) -> Void) -> CPMapButton { let b = CPMapButton { [weak self] _ in if let self { f(self) } }; b.image = UIImage(systemName: n); return b }
        let melden = knop(tr("Melden")) { $0.toonMelden() }, meldknop = beeldknop("exclamationmark.bubble.fill") { $0.toonMelden() }
        sjabloon.automaticallyHidesNavigationBar = rit.fase == .rijden      // zonder rit moet Bestemming blijven staan
        if rit.fase == .rijden {
            sjabloon.leadingNavigationBarButtons = [knop(tr("Stop")) { $0.rit.stop() }, rit.gepauzeerd ? knop(tr("Hervat")) { $0.rit.hervat() } : knop(tr("Pauze")) { $0.rit.pauzeer() }]
            sjabloon.trailingNavigationBarButtons = [melden, knop(tr("Kaart")) { $0.toonKaart() }]
            sjabloon.mapButtons = [beeldknop("magnifyingglass") { $0.toonLangs() }, beeldknop(rit.stil ? "speaker.slash.fill" : "speaker.wave.2.fill") { $0.rit.stil.toggle(); $0.knoppen() },
                                   beeldknop("map") { $0.rit.overzicht.toggle(); if !$0.rit.overzicht { $0.kaart.terug() } }, meldknop]
        } else if rit.bezig {
            sjabloon.leadingNavigationBarButtons = [knop(tr("Stop")) { $0.rit.stop() }]; sjabloon.trailingNavigationBarButtons = []; sjabloon.mapButtons = []
        } else {
            sjabloon.leadingNavigationBarButtons = [knop(tr("Bestemming")) { $0.toonBestemmingen() }]
            sjabloon.trailingNavigationBarButtons = mee.aan ? [knop(tr("Stop")) { $0.mee.stop() }] : [knop(tr("Meerijden")) { $0.mee.start() }]
            sjabloon.mapButtons = [beeldknop("magnifyingglass") { $0.toonZoeken() }, beeldknop("mic.fill") { $0.spreek() }, beeldknop("square.3.layers.3d") { $0.toonKaart() }] + [meldknop]
        }
    }

    // MARK: Lijsten

    private func rij(_ naam: String, _ onder: String?, _ icoon: String, _ kies: @escaping @MainActor () async -> Void) -> CPListItem {
        let i = CPListItem(text: naam, detailText: onder, image: Self.tegel(icoon))
        i.handler = { _, klaar in Task { @MainActor in await kies(); klaar() } }       // zolang het loopt toont CarPlay een draaiend wieltje
        return i
    }
    /// Wit icoon op een paars vlak: leesbaar in licht, donker en als de rij gekozen is.
    private static func tegel(_ naam: String) -> UIImage? {
        let m = CPListItem.maximumImageSize.width, vlak = CGRect(x: 0, y: 0, width: m, height: m)
        guard let i = UIImage(systemName: naam, withConfiguration: UIImage.SymbolConfiguration(pointSize: m * 0.46, weight: .semibold))?.withTintColor(.white, renderingMode: .alwaysOriginal) else { return nil }
        let f = UIGraphicsImageRendererFormat(); f.scale = 3
        return UIGraphicsImageRenderer(size: vlak.size, format: f).image { _ in
            UIColor(Color(vast: 0x5B2CC9)).setFill(); UIBezierPath(roundedRect: vlak, cornerRadius: m * 0.26).fill()
            let s = min(1, m * 0.66 / max(i.size.width, i.size.height)), w = i.size.width * s, h = i.size.height * s
            i.draw(in: CGRect(x: (m - w) / 2, y: (m - h) / 2, width: w, height: h))
        }
    }
    private func deel(_ l: [CPListItem], _ kop: String?) -> CPListSection? { l.isEmpty ? nil : CPListSection(items: l, header: kop, sectionIndexTitle: nil) }
    private func open(_ titel: String, _ delen: [CPListSection?], leeg: String) {
        let t = CPListTemplate(title: titel, sections: delen.compactMap { $0 }); t.emptyViewTitleVariants = [leeg]
        regelaar.pushTemplate(t, animated: true) { _, _ in }
    }
    private func terugNaarKaart() { regelaar.popToRootTemplate(animated: true) { _, _ in } }
    private func rijd(_ p: Plek) { terugNaarKaart(); rit.begin(p) }

    // MARK: Zoeken en inspreken

    /// Onderweg wordt het een tussenstop, anders de bestemming.
    private func kies(_ p: Plek) { if rit.fase == .rijden { terugNaarKaart(); rit.voegStopToe(p) } else { rijd(p) } }
    private func toonZoeken() {
        guard magTypen else { spreek(); return }
        let t = CPSearchTemplate(); t.delegate = self; vondsten = []
        regelaar.pushTemplate(t, animated: true) { _, _ in }
    }
    private func vondstRij(_ v: Vondst) -> CPListItem {
        let ver = Staat.shared.locatie.meters(v.plek.lat, v.plek.lon).map(ritAfstand)
        return rij(v.plek.naam, [ver, v.adres].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "), "mappin") { [weak self] in self?.kies(v.plek) }
    }
    private func toonVondsten(_ l: [Vondst], _ titel: String) { open(titel, [deel(l.prefix(min(12, CPListTemplate.maximumItemCount)).map(vondstRij), nil)], leeg: tr("Niets gevonden")) }
    private func bericht(_ t: String) {
        guard regelaar.presentedTemplate == nil else { return }
        regelaar.presentTemplate(CPAlertTemplate(titleVariants: [t], actions: [CPAlertAction(title: tr("Oké"), style: .default) { [weak self] _ in self?.regelaar.dismissTemplate(animated: true) { _, _ in } }]), animated: true) { _, _ in }
    }
    private func spreek() {
        guard regelaar.presentedTemplate == nil, luisteraar == nil else { return }
        let l = Luisteraar(); luisteraar = l
        Task {
            guard await Luisteraar.toestemming() else { luisteraar = nil; bericht(tr("Routevrij mag de microfoon niet gebruiken")); return }
            Stem.shared.stop(); Stem.shared.luistert = true
            let b = beeld(MicBeeld()), t = CPVoiceControlTemplate(voiceControlStates: [CPVoiceControlState(identifier: "luister", titleVariants: [tr("Waar wil je heen?")], image: b, repeats: false), CPVoiceControlState(identifier: "zoek", titleVariants: [tr("Even zoeken")], image: b, repeats: false)])
            stemblad = t; regelaar.presentTemplate(t, animated: true) { _, _ in }; t.activateVoiceControlState(withIdentifier: "luister")
            let tekst = await l.hoor(); Stem.shared.luistert = false
            let open = stemblad != nil                    // nil: de bestuurder sloot het scherm
            if open, tekst != nil { t.activateVoiceControlState(withIdentifier: "zoek") }
            let actie = open ? await verwerk(tekst) : nil
            luisteraar = nil
            guard stemblad != nil else { return }; stemblad = nil
            regelaar.dismissTemplate(animated: true) { _, _ in Task { @MainActor in actie?() } }
        }
    }
    private func verwerk(_ t: String?) async -> (@MainActor () -> Void)? {
        guard let t else { return { [weak self] in self?.bericht(tr("Ik heb je niet verstaan")) } }
        let z = Zoeken.schoon(t), k = z.lowercased(), p = Plaatsen.shared
        if ["huis", "thuis", "mijn huis", "hause", "zuhause", "nach hause", "maison", "la maison", "à la maison", "home"].contains(k), let h = p.thuis { return { [weak self] in self?.kies(h) } }
        if ["werk", "mijn werk", "het werk", "arbeit", "zur arbeit", "travail", "au travail", "work"].contains(k), let w = p.werk { return { [weak self] in self?.kies(w) } }
        if let f = p.favorieten.first(where: { $0.naam.lowercased() == k }) { return { [weak self] in self?.kies(f) } }
        if k.contains(tr("waar ben ik")) || k == "hectometerpaal" {
            await Palen.shared.wacht(); let p = (rit.plek ?? Staat.shared.locatie.plek?.coordinate).flatMap { Palen.shared.bij($0, koers: rit.fase == .rijden ? rit.koers : nil, straal: 300) }
            return { [weak self] in self?.bericht(p.map { "\($0.naam), \($0.gemeente)" } ?? tr("Er is geen hectometerpaal bij je in de buurt.")); if let p { Stem.shared.zeg(tr("Je bent bij hectometerpaal %1. Gemeente %2.", p.gesproken, p.gemeente), waarschuwing: true) } }
        }
        let l = await Zoeken.zoek(z)
        if l.count == 1 { return { [weak self] in self?.kies(l[0].plek) } }
        return { [weak self] in if l.isEmpty { self?.bericht(tr("Niets gevonden voor %1", z)) } else { self?.toonVondsten(l, z) } }
    }
    nonisolated func searchTemplate(_ t: CPSearchTemplate, updatedSearchText s: String, completionHandler: @escaping ([CPListItem]) -> Void) {
        nonisolated(unsafe) let klaar = completionHandler
        Task { @MainActor in
            zoektaak?.cancel()
            guard s.trimmingCharacters(in: .whitespaces).count > 2 else { vondsten = []; klaar([]); return }
            zoektaak = Task {
                try? await Task.sleep(for: .milliseconds(350)); if Task.isCancelled { klaar([]); return }
                let l = await Zoeken.zoek(s); if Task.isCancelled { klaar([]); return }
                vondsten = l; klaar(l.prefix(12).map { v in let i = vondstRij(v); i.userInfo = v.plek; return i })
            }
        }
    }
    nonisolated func searchTemplate(_ t: CPSearchTemplate, selectedResult i: CPListItem, completionHandler: @escaping () -> Void) {
        nonisolated(unsafe) let klaar = completionHandler; let p = MainActor.assumeIsolated { i.userInfo as? Plek }
        Task { @MainActor in if let p { kies(p) }; klaar() }
    }
    nonisolated func searchTemplateSearchButtonPressed(_ t: CPSearchTemplate) { Task { @MainActor in toonVondsten(vondsten, tr("Gevonden")) } }
    nonisolated func templateDidDisappear(_ t: CPTemplate, animated: Bool) { Task { @MainActor in if let s = stemblad, s === t { stemblad = nil; luisteraar?.stop() } } }
    nonisolated func sessionConfiguration(_ s: CPSessionConfiguration, limitedUserInterfacesChanged l: CPLimitableUserInterface) {}

    private func zoekRijen() -> [CPListItem] {
        [rij(tr("Zeg waar je heen wilt"), nil, "mic.fill") { [weak self] in self?.spreek() }] + (magTypen ? [rij(tr("Zoek een adres of plaats"), nil, "magnifyingglass") { [weak self] in self?.toonZoeken() }] : [])
    }
    private func inDeBuurt() -> [CPListItem] {
        let l: [(String, String, [MKPointOfInterestCategory])] = [(tr("Tankstation"), "fuelpump.fill", [.gasStation]), (tr("Parkeren"), "parkingsign", [.parking]), (tr("Supermarkt"), "cart.fill", [.foodMarket]), (tr("Eten"), "fork.knife", [.restaurant])]
        return l.map { n, i, s in rij(n, nil, i) { [weak self] in let v = await Zoeken.rond(s); self?.toonVondsten(v, n) } }
    }

    private func toonBestemmingen() {
        let p = Plaatsen.shared, zoek = zoekRijen(), buurt = inDeBuurt(), max = CPListTemplate.maximumItemCount - zoek.count
        var vast: [CPListItem] = []
        if let t = p.thuis { vast.append(rij(tr("Thuis"), p.thuisAdres, "house.fill") { [weak self] in self?.rijd(t) }) }
        if let w = p.werk { vast.append(rij(tr("Werk"), p.werkAdres, "briefcase.fill") { [weak self] in self?.rijd(w) }) }
        func rijen(_ l: [Plek], _ icoon: String, _ n: Int) -> [CPListItem] { l.prefix(Swift.max(0, n)).map { x in rij(x.naam, nil, icoon) { [weak self] in self?.rijd(x) } } }
        let fav = rijen(p.favorieten, "star.fill", min(6, max - vast.count))
        open(tr("Bestemming"), [deel(zoek, nil), deel(vast, tr("Jouw plekken")), deel(fav, tr("Favorieten")), deel(rijen(p.recent.filter { !p.isFavoriet($0) }, "clock", min(6, max - vast.count - fav.count - buurt.count)), tr("Recent")), deel(buurt, tr("In de buurt"))], leeg: tr("Nog geen bestemmingen"))
    }
    /// Dezelfde ronde knoppen als op de iPhone. CarPlay toont er hooguit acht; past niet alles, dan is de laatste "Volgende".
    private func toonMelden(vanaf n: Int = 0) {
        let over = Array(Melder.keuzes.dropFirst(n)), deze = over.count > 8 ? Array(over.prefix(7)) : over
        var knoppen = deze.map { s in
            CPGridButton(titleVariants: [s.kort], image: Self.rond(UIImage(named: "verkeer_" + s.rawValue))) { [weak self] _ in
                if s == .limiet { self?.toonLimieten() } else { Task { @MainActor in _ = await Rit.shared.meld(s); self?.terugNaarKaart() } }
            }
        }
        if over.count > deze.count { knoppen.append(CPGridButton(titleVariants: [tr("Volgende")], image: Self.rond(Self.pijl)) { [weak self] _ in self?.toonMelden(vanaf: n + deze.count) }) }
        regelaar.pushTemplate(CPGridTemplate(title: tr("Melden"), gridButtons: knoppen), animated: true) { _, _ in }
    }
    /// Witte knop met een paarse pijl.
    private static let pijl: UIImage = {
        let v = CGRect(x: 0, y: 0, width: 80, height: 80), f = UIGraphicsImageRendererFormat(); f.scale = 3
        return UIGraphicsImageRenderer(size: v.size, format: f).image { _ in
            UIColor.white.setFill(); UIBezierPath(ovalIn: v).fill()
            let p = UIBezierPath(); p.move(to: CGPoint(x: 23, y: 40)); p.addLine(to: CGPoint(x: 57, y: 40)); p.move(to: CGPoint(x: 43, y: 26)); p.addLine(to: CGPoint(x: 57, y: 40)); p.addLine(to: CGPoint(x: 43, y: 54))
            p.lineWidth = 7; p.lineCapStyle = .round; p.lineJoinStyle = .round; UIColor(Color(vast: 0x5B2CC9)).setStroke(); p.stroke()
        }
    }()
    private func toonLimieten() {
        regelaar.pushTemplate(CPGridTemplate(title: tr("Welke snelheid geldt hier?"), gridButtons: [30, 50, 60, 70, 80, 100, 120, 130].map { n in
            CPGridButton(titleVariants: ["\(n)"], image: Self.rond(nil, n)) { [weak self] _ in Task { @MainActor in _ = await Rit.shared.meld(.limiet, n); self?.terugNaarKaart() } }
        }), animated: true) { _, _ in }
    }
    /// Icoon op de maat van CarPlay, of een rond bord met een snelheid.
    private static func rond(_ i: UIImage?, _ n: Int? = nil) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 3; let v = CGRect(x: 0, y: 0, width: 44, height: 44)
        return UIGraphicsImageRenderer(size: v.size, format: f).image { _ in
            if let i { i.draw(in: v); return }
            UIColor(Color(vast: 0xC3261C)).setFill(); UIBezierPath(ovalIn: v).fill(); UIColor.white.setFill(); UIBezierPath(ovalIn: v.insetBy(dx: 5, dy: 5)).fill()
            let t = NSAttributedString(string: "\(n ?? 0)", attributes: [.font: UIFont.systemFont(ofSize: 16, weight: .heavy), .foregroundColor: UIColor.black]), m = t.size(); t.draw(at: CGPoint(x: 22 - m.width / 2, y: 22 - m.height / 2))
        }
    }
    private func toonKaart() {
        let i = NaviInstellingen.shared
        open(tr("Kaart"), [deel(KaartSoort.allCases.map { s in rij(s.naam, i.kaart == s ? tr("Gekozen") : nil, s.symbool) { [weak self] in i.kaart = s; self?.terugNaarKaart() } }, nil)], leeg: "")
    }
    /// Een tussenstop langs het stuk dat nog komt.
    private func toonLangs() {
        var stop: [CPListItem] = []
        if let h = rit.halten.first { stop.append(rij(tr("Volgende stop overslaan"), h.plek.naam, "forward.end.fill") { [weak self] in self?.rit.slaStopOver(); self?.terugNaarKaart() }) }
        let soorten = LangsSoort.allCases.map { s in
            rij(s.naam, nil, s.symbool) { [weak self] in
                let l = await Langs.zoek(s); guard let self else { return }
                let rijen = (l ?? []).prefix(CPListTemplate.maximumItemCount).map { x in
                    self.rij(x.plek.naam, [tr("Over %1", NaviTekst.afstand(x.over)), x.extra].filter { !$0.isEmpty }.joined(separator: ", "), s.symbool) { [weak self] in self?.terugNaarKaart(); self?.rit.voegStopToe(x.plek) }
                }
                self.open(s.naam, [self.deel(Array(rijen), nil)], leeg: l == nil ? tr("Zoeken lukt nu niet") : tr("Niets gevonden langs je route"))
            }
        }
        open(tr("Langs de route"), [deel(stop, nil), deel(zoekRijen(), nil), deel(soorten, nil)], leeg: "")
    }

    // MARK: Volgen

    private func ververs() {
        guard actief else { return }
        let k = "\(rit.fase)\(rit.gepauzeerd)\(rit.stil)\(mee.aan)"
        if k != knopstand { knopstand = k; knoppen() }
        if fase != rit.fase { let oud = fase; fase = rit.fase; wissel(oud) }
        alarmen()
        guard rit.fase == .rijden, let route = rit.route else { return }
        if rit.gepauzeerd { if !pauze { pauze = true; sessie?.pauseTrip(for: .proceedToRoute, description: tr("Gepauzeerd")) }; return }
        if pauze { pauze = false; sessie?.cancelTrip(); sessie = nil }      // na een pauze begint CarPlay met een nieuwe sessie
        if sessie == nil { begin() }
        guard let sessie, let s = rit.huidig else { return }
        if versie != rit.versie {       // nieuwe rit of nieuwe route: alle afslagen in één keer doorgeven
            versie = rit.versie; stap = -1
            let a = CarPlayAfslag(route); if let afslagen { eerder.append(afslagen) }; afslagen = a      // de vorige blijven bestaan zolang de sessie ze kent
            if #available(iOS 17.4, *) { a.geef(aan: sessie) }
        }
        guard let alle = afslagen?.alle, alle.indices.contains(rit.stap) else { return }
        let banen = s.stroken != nil && rit.totStap < 2500       // net als op de iPhone: rijstroken pas als je er iets aan hebt
        let snelDaarna = !banen && rit.totStap < 1000 && s.m < 500 && rit.daarna != nil      // twee handelingen kort na elkaar
        if stap != rit.stap || metStroken != banen || metDaarna != snelDaarna {
            stap = rit.stap; metStroken = banen; metDaarna = snelDaarna
            let m = alle[rit.stap]; m.symbolImage = beeld(StapPijl(stap: s, maat: 44)); manoeuvres = [m]; stroken = nil
            if banen, let l = s.stroken {
                let x = CPManeuver(), b = beeld(StrokenBalk(stroken: l, hoogte: 18).frame(width: 120, height: 18)); x.instructionVariants = []; x.symbolSet = CPImageSet(lightContentImage: b, darkContentImage: b)
                stroken = x; manoeuvres.append(x)
            }
            if snelDaarna, let d = rit.daarna { let x = CPManeuver(); x.instructionVariants = [tr("Daarna: %1", d.kop), d.kop]; x.symbolImage = beeld(StapPijl(stap: d, maat: 18)); manoeuvres.append(x) }
            sessie.upcomingManeuvers = manoeuvres
        }
        if #available(iOS 17.4, *) { afslagen?.stand(sessie, stap: rit.stap, meters: rit.totStap, kmu: rit.snelheid) }
        // alleen doorgeven wat zichtbaar verandert
        let naarAfslag = maat(rit.totStap), rest = maat(rit.restMeters), nieuw = "\(rit.versie).\(stap) \(naarAfslag) \(rest) \(rit.restSeconden / 60) \(rit.vertraagd)"
        guard nieuw != schatting, let m = manoeuvres.first else { return }; schatting = nieuw
        sessie.updateEstimates(CPTravelEstimates(distanceRemaining: naarAfslag, timeRemaining: rit.snelheid > 5 ? rit.totStap / (rit.snelheid / 3.6) : 0), for: m)
        sjabloon.update(CPTravelEstimates(distanceRemaining: rest, timeRemaining: Double(rit.restSeconden)), for: sessie.trip, with: rit.vertraagd ? .orange : .green)
    }
    private func maat(_ m: Double) -> Measurement<UnitLength> { m >= 950 ? .init(value: (m / 100).rounded() / 10, unit: .kilometers) : .init(value: (m / 10).rounded() * 10, unit: .meters) }
    private func beeld(_ v: some View) -> UIImage { let r = ImageRenderer(content: v); r.scale = 3; return r.uiImage ?? UIImage() }

    private func reis() -> CPTrip? {
        guard let d = rit.doel, !rit.routes.isEmpty else { return nil }
        let van = MKMapItem(placemark: MKPlacemark(coordinate: rit.plek ?? .init())), naar = MKMapItem(placemark: MKPlacemark(coordinate: .init(latitude: d.lat, longitude: d.lon))); naar.name = d.naam
        let k = rit.routes.enumerated().map { i, r in let c = CPRouteChoice(summaryVariants: [r.via.isEmpty ? tr("Route %1", i + 1) : tr("Via %1", r.via)], additionalInformationVariants: [kenmerk(r)], selectionSummaryVariants: [NaviScherm.duur(r.totaal)]); c.userInfo = i; return c }
        return CPTrip(origin: van, destination: naar, routeChoices: k)
    }
    private func kenmerk(_ r: NaviRoute) -> String {
        let l = [tr(r.kenmerk), r.vertraging >= 60 ? tr("%1 min file", r.vertraging / 60) : tr("geen files"), r.tol ? tr("bevat tol") : "", r.veer ? tr("met veerpont") : ""].filter { !$0.isEmpty }.joined(separator: ", ")
        return l.prefix(1).uppercased() + l.dropFirst()
    }
    private func wissel(_ oud: Rit.Fase) {
        switch fase {
        case .kiezen: if let t = reis() { sjabloon.showTripPreviews([t], selectedTrip: t, textConfiguration: CPTripPreviewTextConfiguration(startButtonTitle: tr("Start"), additionalRoutesButtonTitle: tr("Andere routes"), overviewButtonTitle: tr("Overzicht"))); if let r = rit.route { sjabloon.updateEstimates(CPTravelEstimates(distanceRemaining: maat(Double(r.m)), timeRemaining: Double(r.totaal)), for: t) } }
        case .rijden: sjabloon.hideTripPreviews(); begin()
        case .er: sessie?.finishTrip(); sessie = nil; melding(tr("Je bent er"), parkeren: rit.vervoer == .auto && !rit.geparkeerd)
        case .fout(let t): melding(t)
        case .uit: pauze = false; sjabloon.hideTripPreviews(); if oud != .er { sessie?.cancelTrip() }; sessie = nil; stap = -1
        case .zoeken: break
        }
    }
    private func begin() { guard sessie == nil, let t = reis() else { return }; stap = -1; versie = -1; schatting = ""; eerder = []; sessie = sjabloon.startNavigationSession(for: t) }
    private func melding(_ t: String, parkeren: Bool = false) {
        guard regelaar.presentedTemplate == nil else { return }
        func klaar(_ titel: String, _ f: @escaping @MainActor () -> Void) -> CPAlertAction { CPAlertAction(title: titel, style: .default) { [weak self] _ in f(); self?.regelaar.dismissTemplate(animated: true) { _, _ in }; self?.rit.stop() } }
        let knoppen = (parkeren ? [klaar(tr("Onthoud plek")) { Rit.shared.parkeer() }] : []) + [klaar(tr("Oké")) {}]
        regelaar.presentTemplate(CPAlertTemplate(titleVariants: [t], actions: knoppen), animated: true) { _, _ in }
    }

    // MARK: Waarschuwingen

    /// Er past er één tegelijk in beeld. Een vraag gaat voor een waarschuwing; het gemiddelde van een trajectcontrole vult de rest van de tijd.
    private func alarmen() {
        if melder.bericht == nil { gezien = gezien.filter { !$0.hasPrefix("bericht") } }
        let nieuw = wens()
        if let nieuw, nieuw.sleutel == alarm?.sleutel {
            if nieuw.sleutel.hasPrefix("traject"), let a = alarm?.beeld, a.titleVariants != [nieuw.kop] || a.subtitleVariants != [nieuw.tekst] { a.updateTitleVariants([nieuw.kop], subtitleVariants: [nieuw.tekst]) }
            return
        }
        guard nieuw != nil || alarm != nil else { return }
        let stond = alarm != nil
        let beeld = nieuw.map { n in CPNavigationAlert(titleVariants: [n.kop], subtitleVariants: [n.tekst], image: UIImage(systemName: n.icoon), primaryAction: n.ja, secondaryAction: n.nee, duration: n.duur) }
        alarm = nieuw.flatMap { n in beeld.map { (n.sleutel, $0) } }
        guard stond else { if let beeld { sjabloon.present(navigationAlert: beeld, animated: true) }; return }
        sjabloon.dismissNavigationAlert(animated: false) { _ in Task { @MainActor [weak self] in if let self, let beeld, self.alarm?.beeld === beeld { self.sjabloon.present(navigationAlert: beeld, animated: true) } } }
    }
    private struct Wens { let sleutel, kop, tekst, icoon: String; let ja: CPAlertAction; var nee: CPAlertAction?; var duur: TimeInterval = 8 }
    private func wens() -> Wens? {
        func knop(_ t: String, _ stijl: CPAlertAction.Style = .default, _ f: @escaping @MainActor () -> Void = {}) -> CPAlertAction { CPAlertAction(title: t, style: stijl) { _ in f() } }
        func nieuw(_ s: String) -> Bool { !gezien.contains(s) }
        if let v = rit.voorstel, nieuw("voorstel\(v.id)") {
            return Wens(sleutel: "voorstel\(v.id)", kop: v.kop, tekst: v.tekst, icoon: "arrow.triangle.branch", ja: knop(v.ja) { Rit.shared.neemVoorstel() }, nee: knop(tr("Blijf"), .cancel) { Rit.shared.wijsAf() }, duur: 20)
        }
        if let v = melder.vraag, nieuw("vraag\(v.id)") {
            return Wens(sleutel: "vraag\(v.id)", kop: tr("Is dit er nog?"), tekst: v.tekst, icoon: NaviTekst.symbool(v.soort), ja: knop(tr("Ja")) { Melder.shared.antwoord(true) }, nee: knop(tr("Nee"), .cancel) { Melder.shared.antwoord(false) })
        }
        if let b = melder.bericht, nieuw("bericht\(b)") { return Wens(sleutel: "bericht\(b)", kop: b, tekst: "", icoon: "checkmark.bubble.fill", ja: knop(tr("Oké")), duur: 5) }
        if rit.gepauzeerd { return nil }
        if rit.fase == .rijden, let f = rit.flits, nieuw("flits\(f.id)") {
            let d = Double(f.op) - rit.op
            if d < 600 || alarm?.sleutel == "flits\(f.id)" { return flitsWens(f.id, f.soort, f.limiet, d) }
        }
        if let b = rit.fase == .rijden ? rit.tekstbord : mee.aan ? mee.tekstbord : nil, b.letOp, nieuw("bord\(b.id)") {
            let d = Double(b.op) - (rit.fase == .rijden ? rit.op : 0)
            if d > 0, d < 1200 || alarm?.sleutel == "bord\(b.id)" { return Wens(sleutel: "bord\(b.id)", kop: b.zin ?? b.regels.joined(separator: " "), tekst: tr("Bord over %1", NaviTekst.afstand(d)), icoon: "signpost.right.fill", ja: knop(tr("Oké")), duur: 10) }
        }
        let rijdt = rit.fase == .rijden, x = rijdt ? rit.straks : mee.aan ? mee.straks : nil, kmu = rijdt ? rit.snelheid : mee.snelheid
        if let x, nieuw("flits\(x.id)"), nieuw("weg\(x.id)") {
            let d = Double(x.op) - (rijdt ? rit.op : 0)
            if NaviTekst.isFlits(x.soort) { if d < 600 { return flitsWens(x.id, x.soort, x.limiet, d) } }
            else if x.soort != "werk", d > 0, d < max(600, kmu * 15) || alarm?.sleutel == "weg\(x.id)" {
                return Wens(sleutel: "weg\(x.id)", kop: NaviTekst.melding(x), tekst: x.soort == "hulpdienst" ? "" : tr("Over %1", NaviTekst.afstand(d)), icoon: NaviTekst.symbool(x.soort), ja: knop(tr("Oké")))
            }
        }
        if let t = rijdt ? rit.traject : mee.traject, nieuw("traject\(t.id)") {
            return Wens(sleutel: "traject\(t.id)", kop: t.gemiddeld.map { NaviTekst.gemiddeld($0, nil) } ?? tr("Trajectcontrole"), tekst: [t.limiet.map { t.teHard ? tr("Je rijdt te hard, maximaal %1", $0) : tr("Maximumsnelheid %1", $0) }, tr("Nog %1", NaviTekst.afstand(t.rest))].compactMap { $0 }.joined(separator: ", "),
                        icoon: NaviTekst.symbool("traject"), ja: knop(tr("Sluit")), duur: 0)      // 0: blijft staan tot het traject voorbij is
        }
        return nil
    }
    private func flitsWens(_ id: String, _ soort: String, _ limiet: Int?, _ d: Double) -> Wens {
        Wens(sleutel: "flits\(id)", kop: NaviTekst.standaard(soort), tekst: [tr("Over %1", NaviTekst.afstand(d)), limiet.map { tr("Maximumsnelheid %1", $0) }].compactMap { $0 }.joined(separator: ", "), icoon: NaviTekst.symbool(soort), ja: CPAlertAction(title: tr("Oké"), style: .default) { _ in })
    }

    // MARK: CPMapTemplateDelegate

    nonisolated func mapTemplate(_ t: CPMapTemplate, selectedPreviewFor trip: CPTrip, using r: CPRouteChoice) { let i = r.userInfo as? Int ?? 0; Task { @MainActor in Rit.shared.keuze = i } }
    nonisolated func mapTemplate(_ t: CPMapTemplate, startedTrip trip: CPTrip, using r: CPRouteChoice) { let i = r.userInfo as? Int ?? 0; Task { @MainActor in Rit.shared.keuze = i; Rit.shared.start() } }
    nonisolated func mapTemplateDidCancelNavigation(_ t: CPMapTemplate) { Task { @MainActor in Rit.shared.stop() } }
    /// Zelf vervangen we `alarm` eerst; staat hij er nog, dan tikte de bestuurder hem weg of was de tijd om.
    nonisolated func mapTemplate(_ t: CPMapTemplate, didDismiss a: CPNavigationAlert, dismissalContext c: CPNavigationAlert.DismissalContext) { Task { @MainActor in if let x = self.alarm, x.beeld === a { self.gezien.insert(x.sleutel); self.alarm = nil } } }
    nonisolated func mapTemplate(_ t: CPMapTemplate, shouldShowNotificationFor a: CPNavigationAlert) -> Bool { true }
    /// Geeft het soort afslag, de rijstroken en de wegnaam door aan de auto zelf (scherm achter het stuur, head-updisplay).
    nonisolated func mapTemplateShouldProvideNavigationMetadata(_ t: CPMapTemplate) -> Bool { true }
    nonisolated func mapTemplate(_ t: CPMapTemplate, displayStyleFor m: CPManeuver) -> CPManeuverDisplayStyle { MainActor.assumeIsolated { m === stroken ? .symbolOnly : [] } }
    nonisolated func mapTemplate(_ t: CPMapTemplate, shouldShowNotificationFor m: CPManeuver) -> Bool { true }
}

/// Het venster van CarPlay: de kaart, met alleen je snelheid en het limietbord erop. CarPlay vertelt zelf welk deel vrij is van panelen en knoppen.
private final class CarPlayKaart: UIViewController {
    private let kaart: RitKaartView
    init(_ k: RitKaartView) { kaart = k; k.opAutoscherm = true; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }
    override func loadView() { view = kaart }
    override func viewDidLoad() {
        super.viewDidLoad()
        // alleen om te kijken, zonder tikken en binnen het vrije deel: dan mag het van Apple (CARPLAY.md)
        let h = UIHostingController(rootView: CarPlaySnelheid()); h.sizingOptions = .intrinsicContentSize; h.safeAreaRegions = []
        let v: UIView = h.view; v.backgroundColor = .clear; v.isUserInteractionEnabled = false; v.translatesAutoresizingMaskIntoConstraints = false
        addChild(h); view.addSubview(v); h.didMove(toParent: self); let g = view.safeAreaLayoutGuide
        // 26: het logo van Apple Kaarten en "Juridische informatie" eronder moeten leesbaar blijven
        NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 8), v.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -26)])
    }
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        let s = view.safeAreaInsets; kaart.rand = UIEdgeInsets(top: s.top + 24, left: s.left + 24, bottom: s.bottom + 24, right: s.right + 24)
    }
}

/// Je snelheid met het bord ernaast, tijdens een rit en bij Meerijden. Zelfde regels als op de iPhone, kleiner.
private struct CarPlaySnelheid: View {
    private var rit: Rit { .shared }
    private var mee: Meerijden { .shared }
    var body: some View {
        let rijdt = rit.fase == .rijden && !rit.gepauzeerd && rit.vervoer != .lopen
        if rijdt || (rit.fase == .uit && mee.aan) {
            let kmu = rijdt ? rit.snelheid : mee.snelheid, l = (rijdt ? rit.limiet : mee.traject?.limiet).flatMap { $0 > 0 && $0 < 999 ? $0 : nil }
            let hard = NaviInstellingen.shared.teHard && (l.map { kmu > Double($0) + 5 } ?? false)
            HStack(spacing: 7) {
                if let l { SnelheidBord(limiet: l, maat: 38) }
                VStack(spacing: -2) { Text(verbatim: "\(Int(kmu.rounded()))").font(.system(size: 19, weight: .bold)).monospacedDigit(); Text(tr("km/u")).font(.system(size: 9, weight: .semibold)).foregroundStyle(hard ? .white : Theme.grijs) }
                    .foregroundStyle(hard ? .white : Theme.tekst).frame(minWidth: 34).padding(.leading, l == nil ? 6 : 0).padding(.trailing, 8)
            }.padding(3).frame(minHeight: 44).background(hard ? Color(vast: 0xC3261C) : Theme.vlak, in: Capsule()).fixedSize().dynamicTypeSize(.large)
        }
    }
}

/// Het beeld bij "Waar wil je heen?".
private struct MicBeeld: View {
    var body: some View {
        ZStack { Circle().fill(Color(vast: 0x5B2CC9)); Image(systemName: "mic.fill").font(.system(size: 60, weight: .semibold)).foregroundStyle(Color(vast: 0xCDF24E)) }.frame(width: 140, height: 140).padding(5)
    }
}
