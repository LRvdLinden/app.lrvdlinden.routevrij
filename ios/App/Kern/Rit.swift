import AudioToolbox
import AVFoundation
import CoreLocation
import MapKit
import SwiftUI

/// Een tussenstop.
struct Halte: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let plek: Plek
    init(_ p: Plek) { id = UUID().uuidString; plek = p }
}
/// Een rit die nog niet klaar was toen de app dicht ging.
struct BewaardeRit: Codable, Sendable { let doel: Plek; let eind: Plek?; let halten: [Halte]; let vervoer: Vervoer; let at: Date }
/// Cijfers voor het aankomstscherm.
struct Verslag: Equatable { let seconden: Int; let meters: Double; var kmu: Int { seconden > 0 ? Int((meters / Double(seconden) * 3.6).rounded()) : 0 } }

/// Eén rit: van route kiezen tot aankomst. iPhone en CarPlay kijken naar hetzelfde object.
@MainActor @Observable
final class Rit: NSObject, CLLocationManagerDelegate {
    static let shared = Rit()
    enum Fase: Equatable { case uit, zoeken, kiezen, rijden, er, fout(String) }
    struct Voorstel: Identifiable { let id = UUID(); let kop: String, tekst: String, ja: String, nee: String; var route: NaviRoute; var tot: Date? }

    private(set) var fase: Fase = .uit
    private(set) var doel: Plek?
    private(set) var routes: [NaviRoute] = []
    private(set) var verkeerIn: [String] = []
    /// Alles waar je nog langs gaat, op volgorde.
    private(set) var halten: [Halte] = [] { didSet { if halten != oldValue { halteVersie += 1 } } }
    private(set) var halteVersie = 0
    static let maxStops = 9
    /// De halte waar je nu staat.
    private(set) var bij: Halte?
    private(set) var vervoer = Vervoer.auto
    /// De echte bestemming als je onderweg voor een parkeergarage koos.
    private(set) var eind: Plek?
    private(set) var verslag: Verslag?
    private(set) var geparkeerd = false
    var keuze = 0 { didSet { if fase == .kiezen { zet(keuze) } } }
    private(set) var route: NaviRoute?
    @ObservationIgnored private(set) var spoor: Spoor?
    /// Telt op bij elke nieuwe lijn, zodat de kaart weet wanneer hij opnieuw moet tekenen.
    private(set) var versie = 0
    private(set) var verkeerVersie = 0

    private(set) var op = 0.0                 // meters vanaf het begin van de route
    private(set) var plek: CLLocationCoordinate2D?
    private(set) var koers = 0.0
    private(set) var snelheid = 0.0           // km/u
    private(set) var stap = 1                 // de eerstvolgende handeling
    private(set) var totStap = 0.0
    private(set) var restMeters = 0.0
    private(set) var restSeconden = 0
    private(set) var limiet: Int?
    private(set) var straks: NaviMelding?     // het eerste dat eraan komt
    private(set) var zoekt = false
    private(set) var voorstel: Voorstel?
    /// Stem aan of uit staat bij de instellingen; hier als snelle weg voor de knoppen.
    var stil: Bool { get { NaviInstellingen.shared.stil } set { NaviInstellingen.shared.stil = newValue } }
    private(set) var gepauzeerd = false
    /// Flitspaal of controle binnen een kilometer; alleen als de gebruiker dat aanzet.
    private(set) var flits: NaviFlits?
    private(set) var traject: TrajectMeter?
    /// Het tekstbord dat eraan komt, en de hectometerpaal waar je nu langs rijdt.
    private(set) var tekstbord: NaviBord?
    private(set) var hecto: HectoPaal?
    @ObservationIgnored private var hectoOp = -1e9
    var overzicht = false

    @ObservationIgnored private let gps = CLLocationManager()
    @ObservationIgnored private let stem = Stem.shared
    @ObservationIgnored private var klok: Task<Void, Never>?
    @ObservationIgnored private var haal: Task<Void, Never>?
    @ObservationIgnored private var gezegd: Set<String> = []
    @ObservationIgnored private var vorigTot = Double.infinity
    @ObservationIgnored private var ernaast = 0
    @ObservationIgnored private var laatsteZoek = Date.distantPast
    @ObservationIgnored private var laatsteVerkeer = Date.distantPast
    @ObservationIgnored private var laatsteAnders = Date.distantPast
    @ObservationIgnored private var laatsteFix: CLLocation?
    @ObservationIgnored private var halteOp: [Double] = []                   // meters op de route, zelfde volgorde als halten
    @ObservationIgnored private var zoekNr = 0
    @ObservationIgnored private var moetOpnieuw = false
    @ObservationIgnored private var naPauze = false
    @ObservationIgnored private var vertrokken = Date.now
    @ObservationIgnored private var pauzeSinds: Date?
    @ObservationIgnored private var pauzeDuur = 0.0
    @ObservationIgnored private var gereden = 0.0
    @ObservationIgnored private var bewaardAt = Date.distantPast
    /// De rit waarmee `verder` begon, voor Opnieuw als er dan geen route komt.
    @ObservationIgnored private var hervatte: BewaardeRit?
    /// Zoveel halten passen in één vraag aan de server; de rest vragen we op zodra er plek is.
    private static let maxVia = 10
    @ObservationIgnored private var nietAlles = false

    override init() {
        super.init(); gps.delegate = self; gps.desiredAccuracy = kCLLocationAccuracyBestForNavigation; gps.activityType = .automotiveNavigation; gps.pausesLocationUpdatesAutomatically = false
    }

    var bezig: Bool { fase != .uit }
    var huidig: NaviStap? { route.flatMap { $0.stappen.indices.contains(stap) ? $0.stappen[stap] : $0.stappen.last } }
    var daarna: NaviStap? { route.flatMap { $0.stappen.indices.contains(stap + 1) ? $0.stappen[stap + 1] : nil } }
    var aankomst: Date { Self.nu.addingTimeInterval(Double(restSeconden)) }
    /// In de voorbeeldschermen is het 09:41, net als in de statusbalk.
    static var nu: Date {
        #if DEBUG
        if Demo.scherm != nil { return Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: .now) ?? .now }
        #endif
        return .now
    }
    var vertraagd: Bool { komend.contains { $0.soort == "file" } }
    /// Files en meldingen die nog komen.
    var komend: [NaviMelding] { (route?.verkeer ?? []).filter { $0.soort != "verkeerscamera" && Double($0.op + ($0.lengte ?? 0)) > op && NaviInstellingen.shared.toont($0) && !Melder.shared.isEigen($0.mid) } }
    /// De eerstvolgende twee kruispunten met verkeerslichten.
    var lichten: [Double] { NaviInstellingen.shared.lichten ? Array((route?.lichten ?? []).map(Double.init).filter { $0 > op }.prefix(2)) : [] }
    // MARK: Beginnen en stoppen

    func begin(_ p: Plek, vervoer v: Vervoer = .auto, via: [Plek] = []) {
        Palen.shared.laad()
        wis(); Meerijden.shared.stop(); doel = p; vervoer = v; halten = via.prefix(Self.maxStops).map(Halte.init); fase = .zoeken
        haal = Task {
            guard let hier = await wachtOpPlek() else { return }
            do {
                let a = try await vraag(hier); guard !Task.isCancelled, fase == .zoeken, !a.routes.isEmpty else { if !Task.isCancelled { fase = .fout(Self.geenRoute) }; return }
                routes = a.routes; verkeerIn = a.verkeerIn; keuze = 0; zet(0); fase = .kiezen; Plaatsen.shared.onthoud(p)
            } catch { if !Task.isCancelled { fase = .fout(Self.geenRoute) } }
        }
    }
    /// Na een fout: nog eens, met dezelfde stops en hetzelfde vervoer.
    func opnieuw() {
        if let b = hervatte { verder(b); return }
        guard let d = doel else { return }
        let e = eind; begin(d, vervoer: vervoer, via: halten.map(\.plek)); eind = e
    }
    /// Onderweg laten we niemand typen.
    var magTypen: Bool { Meerijden.shared.aan ? Meerijden.shared.snelheid <= 8 : !(fase == .rijden && !gepauzeerd && vervoer != .lopen && snelheid > 8) }
    private static let geenRoute = tr("Er is nu geen route te vinden. Controleer je internet en probeer het opnieuw.")
    private var vers: Bool { laatsteFix.map { $0.timestamp.timeIntervalSinceNow > -20 && $0.horizontalAccuracy < 150 } ?? false }
    private func startGps() { gps.activityType = vervoer == .auto ? .automotiveNavigation : vervoer == .fiets ? .otherNavigation : .fitness; if gps.authorizationStatus == .notDetermined { gps.requestWhenInUseAuthorization() } else { gps.startUpdatingLocation() } }
    /// Wacht op een verse locatie, en legt anders uit wat er mis is.
    private func wachtOpPlek() async -> CLLocation? {
        startGps()
        var n = 0
        while n < 40, !vers, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(300)); if gps.authorizationStatus != .notDetermined { n += 1 }      // de vraag om toestemming mag even duren
            if [.denied, .restricted].contains(gps.authorizationStatus) { fase = .fout(tr("Routevrij heeft je locatie nodig om te navigeren. Geef toestemming en probeer het opnieuw.")); return nil }
        }
        guard !Task.isCancelled else { return nil }
        // een plek van een vorige rit is geen vertrekpunt
        guard let p = laatsteFix, p.timestamp.timeIntervalSinceNow > -300 else { fase = .fout(tr("We kunnen je locatie niet vinden. Probeer het buiten nog eens.")); return nil }
        return p
    }
    func start() {
        guard fase == .kiezen, !zoekt, route != nil else { return }
        vertrek()
    }
    private func vertrek() {
        fase = .rijden; overzicht = false; laatsteVerkeer = .now; laatsteAnders = .now; vertrokken = .now; gereden = 0; pauzeDuur = 0; verslag = nil; geparkeerd = false
        if let g = Vertrek.gepland, g.doel == doel { Vertrek.vergeet() }      // je bent al weg
        opWeg()
        if let s = huidig, let h = route?.stappen.first { let m = NaviTekst.gesproken(Double(h.m)); zeg(vervoer == .lopen ? tr("Loop %1 door. %2.", m, s.zin) : vervoer == .fiets ? tr("Fiets %1 door. %2.", m, s.zin) : tr("Rijd %1 door. %2.", m, s.zin)) }
        volg(); bewaar()
    }
    private func opWeg() {
        gps.allowsBackgroundLocationUpdates = true; gps.showsBackgroundLocationIndicator = true; UIApplication.shared.isIdleTimerDisabled = true
        klok?.cancel(); klok = Task { [weak self] in while !Task.isCancelled { try? await Task.sleep(for: .seconds(5)); await self?.tik() } }
    }
    private func rust() { klok?.cancel(); gps.allowsBackgroundLocationUpdates = false; UIApplication.shared.isIdleTimerDisabled = false }
    /// De gebruiker is klaar: ook de bewaarde rit gaat weg.
    func stop() {
        // lukte verdergaan niet, bijvoorbeeld zonder internet, dan blijft de rit bewaard voor straks
        if case .fout = fase, hervatte != nil {} else { Self.bewaard = nil }
        wis()
    }
    private func wis() {
        haal?.cancel(); rust(); halten = []; halteOp = []; bij = nil; stem.stop(); gps.stopUpdatingLocation()
        fase = .uit; routes = []; route = nil; spoor = nil; voorstel = nil; op = 0; stap = 1; gezegd = []; ernaast = 0; vorigTot = .infinity; zoekt = false; straks = nil; snelheid = 0; versie += 1
        vervoer = .auto; eind = nil; verslag = nil; geparkeerd = false; gepauzeerd = false; naPauze = false; moetOpnieuw = false; nietAlles = false; hervatte = nil; flits = nil; traject = nil; overzicht = false; Melder.shared.vraag = nil
    }

    // MARK: Pauzeren en later verder

    private static let sleutel = "navi.rit"
    /// Een onderbroken rit van hooguit 6 uur oud.
    static var bewaard: BewaardeRit? {
        get { let b: BewaardeRit? = Winkel.lees(sleutel); return b.flatMap { $0.at.timeIntervalSinceNow > -6 * 3600 ? $0 : nil } }
        set { Winkel.zet(sleutel, newValue) }
    }
    private func bewaar() {
        #if DEBUG
        if Demo.scherm != nil { return }
        #endif
        guard let doel, fase == .rijden else { return }; bewaardAt = .now
        Self.bewaard = BewaardeRit(doel: doel, eind: eind, halten: halten, vervoer: vervoer, at: .now)
    }
    func pauzeer() {
        guard fase == .rijden, !gepauzeerd else { return }
        gepauzeerd = true; pauzeSinds = .now; if zoekt { moetOpnieuw = true }; haal?.cancel(); zoekt = false; voorstel = nil; flits = nil; traject = nil; Melder.shared.vraag = nil; snelheid = 0; stem.stop(); rust(); gps.stopUpdatingLocation(); bewaar()
    }
    func hervat() {
        guard fase == .rijden, gepauzeerd else { return }
        if let p = pauzeSinds { pauzeDuur += Date.now.timeIntervalSince(p) }
        gepauzeerd = false; pauzeSinds = nil; naPauze = true; laatsteVerkeer = .distantPast; startGps(); opWeg(); bewaar()
    }
    /// Verder met de rit van voor het afsluiten: dezelfde stops en meteen rijden.
    func verder(_ b: BewaardeRit) {
        wis(); Meerijden.shared.stop(); hervatte = b; doel = b.doel; eind = b.eind; vervoer = b.vervoer; halten = b.halten; fase = .zoeken
        haal = Task {
            guard let hier = await wachtOpPlek() else { return }
            guard let a = try? await vraag(hier), !Task.isCancelled, !a.routes.isEmpty else { if !Task.isCancelled { fase = .fout(Self.geenRoute) }; return }
            routes = a.routes; verkeerIn = a.verkeerIn; keuze = 0; zet(0); fase = .kiezen; vertrek()
        }
    }

    // MARK: Route aanpassen

    /// Andere stops, voorkeuren of vervoer bij het kiezen: vraag de routes opnieuw en laat de oude zolang staan.
    func vernieuw() {
        if fase == .rijden { naWijziging(); return }
        guard fase == .kiezen, let h = laatsteFix else { return }
        haal?.cancel(); zoekNr += 1; let nr = zoekNr; zoekt = true
        haal = Task {
            defer { if nr == zoekNr { zoekt = false } }
            guard let a = try? await vraag(h), !a.routes.isEmpty else { if !Task.isCancelled { moetOpnieuw = true; Melder.shared.toon(tr("Een nieuwe route lukt nu niet. We proberen het zo opnieuw.")) }; return }
            guard !Task.isCancelled, nr == zoekNr, fase == .kiezen else { return }
            moetOpnieuw = false; routes = a.routes; verkeerIn = a.verkeerIn; keuze = 0
        }
    }
    func kies(_ v: Vervoer) { guard v != vervoer, fase == .kiezen else { return }; vervoer = v; vernieuw() }
    /// Nieuwe volgorde of minder stops, uit het scherm Stops.
    func zet(halten l: [Halte]) { guard l != halten else { return }; halten = l; halteOp = []; naWijziging() }
    private func naWijziging() { if fase == .kiezen { vernieuw() } else if fase == .rijden { bewaar(); if gepauzeerd { moetOpnieuw = true } else { herbereken(dwing: true) } } }

    func voegStopToe(_ p: Plek) {
        guard fase == .kiezen || fase == .rijden else { begin(p); return }
        guard halten.count < Self.maxStops else { Melder.shared.toon(tr("Je kunt hooguit %1 stops toevoegen.", Self.maxStops)); return }
        var l = halten; l.insert(Halte(p), at: plaats(p)); halten = l; halteOp = []
        Melder.shared.toon(tr("%1 is toegevoegd.", p.naam)); naWijziging()
    }
    /// Ligt de stop aan de route, dan op volgorde van de weg. Anders waar hij de minste omweg geeft.
    private func plaats(_ p: Plek) -> Int {
        guard !halten.isEmpty else { return 0 }
        if let spoor, let route, let r = spoor.raak(p.punt, koers: nil, vanaf: op, venster: .infinity), r.naast < 3000 {
            let l = halteOp.count == halten.count ? halteOp : plekken(halten, route, spoor); return l.firstIndex { $0 > r.op } ?? halten.count
        }
        guard let hier = plek ?? laatsteFix?.coordinate, let doel else { return halten.count }
        let k = [hier] + halten.map(\.plek.punt) + [doel.punt]
        return (0..<k.count - 1).min { a, b in om(k[a], p.punt, k[a + 1]) < om(k[b], p.punt, k[b + 1]) } ?? halten.count
    }
    private func om(_ a: CLLocationCoordinate2D, _ p: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double { Spoor.meters(a, p) + Spoor.meters(p, b) - Spoor.meters(a, b) }
    func slaStopOver() {
        guard fase == .rijden, let h = halten.first else { return }
        halten.removeFirst(); halteOp = Array(halteOp.dropFirst()); bij = nil; bewaar()
        Melder.shared.toon(tr("%1 overgeslagen.", h.plek.naam)); if gepauzeerd { moetOpnieuw = true } else { herbereken(dwing: true) }
    }
    /// Parkeergarage als bestemming; daarna wijzen we lopend de weg naar waar je echt heen wilt.
    func rijdNaar(garage g: Plek) {
        let e = eind ?? doel
        if fase == .er { begin(g); eind = e } else { doel = g; eind = e; naWijziging() }
    }
    func parkeer() {
        guard let p = laatsteFix?.coordinate ?? plek else { Melder.shared.toon(tr("We weten niet waar je staat. Probeer het buiten nog eens.")); return }
        Plaatsen.shared.parkeer(lat: p.latitude, lon: p.longitude); geparkeerd = true
        if fase != .er { Melder.shared.toon(tr("We onthouden waar je auto staat.")) }
    }
    /// Hoe ver je vanaf hier nog moet lopen; nil als je er al bent of niet met de auto kwam.
    var nogLopen: Double? {
        guard vervoer == .auto, let d = eind ?? doel, let p = laatsteFix?.coordinate ?? plek else { return nil }
        let m = Spoor.meters(p, d.punt); return m > 80 ? m : nil
    }
    func loopNaarDoel() { if let d = eind ?? doel { begin(d, vervoer: .lopen) } }
    func terugNaarAuto() { if let p = Plaatsen.shared.parkeerplek { begin(p, vervoer: .lopen) } }

    func meld(_ s: MeldSoort, _ waarde: Int? = nil) async -> Bool {
        if s == .limiet, waarde == nil { Melder.shared.toon(tr("Kies de snelheid in het meldscherm.")); return false }
        guard let p = await plekNu() else { Melder.shared.toon(tr("We weten niet waar je bent. Zet je locatie aan.")); return false }
        return await Melder.shared.meld(s, waarde, bij: p)
    }
    /// De beste locatie van dit moment, ook als er geen rit is.
    private func plekNu() async -> CLLocation? {
        func best() -> CLLocation? { [laatsteFix, Meerijden.shared.fix].compactMap { $0 }.filter { $0.timestamp.timeIntervalSinceNow > -30 && $0.horizontalAccuracy < 150 }.max { $0.timestamp < $1.timestamp } }
        if let p = best() { return p }
        startGps(); defer { if fase == .uit || gepauzeerd { gps.stopUpdatingLocation() } }
        for _ in 0..<20 { try? await Task.sleep(for: .milliseconds(300)); if [.authorizedWhenInUse, .authorizedAlways].contains(gps.authorizationStatus) { gps.startUpdatingLocation() }; if let p = best() { return p } }
        return nil
    }

    private func zet(_ i: Int) { guard routes.indices.contains(i) else { return }; neem(routes[i]) }
    private func neem(_ r: NaviRoute) {
        route = r; spoor = Spoor(r); op = 0; stap = min(1, r.stappen.count - 1); vorigTot = .infinity; ernaast = 0
        gezegd = gezegd.filter { !$0.hasPrefix("s") }; versie += 1; verkeerVersie += 1; nietAlles = halten.count > Self.maxVia; if let spoor { halteOp = plekken(halten, r, spoor) }
        if let p = laatsteFix { verwerk(p) } else { reken() }
    }

    /// Waar de halten op de route liggen: de server zet er een stap bij, anders zoeken we het dichtste punt.
    private func plekken(_ l: [Halte], _ r: NaviRoute, _ s: Spoor) -> [Double] {
        let i = r.stappen.indices.filter { ["stop"].contains(r.stappen[$0].soort) }
        // staan er meer stappen in, dan ben je de eerste al voorbij; wat niet in de vraag paste ligt voorbij het eind
        if !i.isEmpty, i.count >= min(l.count, Self.maxVia) { let k = Array(i.suffix(l.count)); return l.indices.map { $0 < k.count ? s.stapOp[k[$0]] : s.lengte } }
        var vorig = 0.0
        return l.map { h in vorig = max(vorig, s.raak(h.plek.punt, koers: nil, vanaf: vorig, venster: .infinity)?.op ?? vorig); return vorig }
    }
    // MARK: Server

    private func vraag(_ hier: CLLocation, via: [Halte]? = nil) async throws -> NaviAntwoord {
        // Alleen plekken en keuzes: geen toestelcode en geen namen van stops.
        struct Body: Encodable { let v = 3; let soorten = 2; let taal: String, van: [Double], naar: [Double], koers: Int?, via: [Via], vermijd: [String], modus: String, rustig: Bool, flits: Bool, borden: Bool }
        struct Via: Encodable { let p: [Double]; let soort = "stop" }
        guard let d = doel else { throw CancellationError() }
        let i = NaviInstellingen.shared, l = (via ?? halten).prefix(Self.maxVia).map { Via(p: [$0.plek.lat, $0.plek.lon]) }
        let a: NaviAntwoord = try await stuur("navi", Body(taal: Taal.code, van: [hier.coordinate.latitude, hier.coordinate.longitude], naar: [d.lat, d.lon], koers: hier.speed > 3 && hier.course >= 0 ? Int(hier.course) % 360 : nil, via: Array(l),
            vermijd: vervoer == .auto ? i.vermijd : i.geenVeer ? ["veer"] : [], modus: vervoer.rawValue, rustig: vervoer == .auto && i.rustig, flits: vervoer == .auto && i.flits, borden: vervoer == .auto && i.borden != .uit))
        return NaviAntwoord(routes: a.routes.filter { !$0.stappen.isEmpty }, verkeerIn: a.verkeerIn)
    }
    private func stuur<T: Decodable>(_ pad: String, _ b: some Encodable) async throws -> T {
        var r = URLRequest(url: Routevrij.api.appending(path: pad), timeoutInterval: 40); r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONEncoder().encode(b)
        return try JSONDecoder().decode(T.self, from: await Net.haal(r))
    }

    /// Elke paar seconden: is er nieuw verkeer, loopt een voorstel af?
    private func tik() async {
        guard fase == .rijden, !gepauzeerd, let route, let spoor else { return }
        if Date.now.timeIntervalSince(bewaardAt) > 60 { bewaar() }
        if moetOpnieuw, !zoekt, Date.now.timeIntervalSince(laatsteZoek) > 10 { herbereken(dwing: true) }
        guard vervoer == .auto else { return }
        if let v = voorstel, let t = v.tot, t < .now { neemVoorstel(); return }
        if Date.now.timeIntervalSince(laatsteVerkeer) > 120 {
            laatsteVerkeer = .now
            struct Body: Encodable { let v = 3; let soorten = 2; let taal: String, lijn: String, wegen: [String], landen: [String], flits: Bool, borden: Bool }
            let van = op, stuk = spoor.stuk(van, min(spoor.lengte, van + 150_000)), n = versie
            if stuk.count > 1, let v: NaviVerkeer = try? await stuur("navi/verkeer", Body(taal: Taal.code, lijn: Spoor.lijn(stuk), wegen: route.wegen, landen: route.landen, flits: NaviInstellingen.shared.flits, borden: NaviInstellingen.shared.borden != .uit)), n == versie, fase == .rijden {
                var r = route; r.verkeer = v.verkeer.map { var x = $0; x.op += Int(van); return x }; r.vertraging = v.vertraging
                if let f = v.flits { r.flits = f.map { var x = $0; x.op += Int(van); return x } }
                if let b = v.borden { r.borden = b.map { var x = $0; x.op += Int(van); return x } }
                self.route = r; verkeerIn = v.verkeerIn; verkeerVersie += 1; reken()
                if v.vertraging >= 240 || v.verkeer.contains(where: { $0.soort == "dicht" }) { await zoekSneller() }
            }
        }
    }

    private func zoekSneller() async {
        guard voorstel == nil, let h = laatsteFix, Date.now.timeIntervalSince(laatsteAnders) > 180 else { return }
        laatsteAnders = .now; let n = versie
        guard let a = try? await vraag(h), n == versie, fase == .rijden, !gepauzeerd, !zoekt, !moetOpnieuw, let b = a.routes.first else { return }
        let winst = restSeconden - b.totaal; guard winst >= 180 else { return }
        let min = Int((Double(winst) / 60).rounded()), auto = NaviInstellingen.shared.omrijden
        let via = b.via.isEmpty ? "" : tr("Via %1", b.via) + ". "
        voorstel = Voorstel(kop: tr("%1 minuten sneller", min), tekst: via + (auto ? tr("We rijden zo om, tenzij je blijft.") : tr("Wil je omrijden?")), ja: tr("Rijd om"), nee: tr("Blijf op deze route"), route: b, tot: auto ? .now.addingTimeInterval(20) : nil)
        zeg(tr("Er is een snellere route. Die scheelt %1 minuten.", min))
    }
    func neemVoorstel() {
        guard let v = voorstel else { return }; voorstel = nil
        neem(v.route); if let s = huidig { zeg(tr("Nieuwe route. Over %1, %2.", NaviTekst.gesproken(totStap), straksZin(s))) }
    }
    func wijsAf() { laatsteAnders = .now.addingTimeInterval(600); voorstel = nil }

    /// Nieuwe route vanaf hier, met dezelfde halten. Met `dwing` ook als er al een verzoek loopt, bijvoorbeeld na een nieuwe stop.
    private func herbereken(dwing: Bool = false) {
        guard dwing || !zoekt, let h = laatsteFix else { return }
        if dwing { haal?.cancel() }
        // een voorstel van voor deze wijziging kent je nieuwe stops niet
        voorstel = nil
        zoekNr += 1; let nr = zoekNr, moet = dwing || moetOpnieuw; zoekt = true; laatsteZoek = .now; moetOpnieuw = false
        haal = Task {
            defer { if nr == zoekNr { zoekt = false } }
            let a = try? await vraag(h)
            guard !Task.isCancelled, nr == zoekNr, fase == .rijden else { return }
            guard let a, let r = a.routes.first else { moetOpnieuw = moet; laatsteZoek = .now; return }
            verkeerIn = a.verkeerIn; neem(r); laatsteVerkeer = .now
            if fase == .rijden, let s = huidig { zeg(tr("Over %1, %2.", NaviTekst.gesproken(totStap), straksZin(s))) }
        }
    }

    // MARK: Volgen

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { if let p = l.last { Task { @MainActor in self.verwerk(p) } } }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { let s = m.authorizationStatus; Task { @MainActor in if self.fase == .zoeken, s == .authorizedWhenInUse || s == .authorizedAlways { self.gps.startUpdatingLocation() } } }

    private func verwerk(_ p: CLLocation) {
        guard p.horizontalAccuracy >= 0, p.horizontalAccuracy < 200 else { return }
        if fase == .rijden, !gepauzeerd, !naPauze, let v = laatsteFix { let d = p.distance(from: v); if d < 3000, d > 3 || p.speed > 0.5 { gereden += d } }
        laatsteFix = p; guard !gepauzeerd else { return }
        snelheid = max(0, p.speed) * 3.6
        if naPauze, p.timestamp.timeIntervalSinceNow > -10 { naPauze = false; if let oud = plek, Spoor.meters(oud, p.coordinate) > 150 { plek = p.coordinate; herbereken(dwing: true); return } }
        guard let spoor, fase == .rijden || fase == .kiezen else { plek = p.coordinate; return }
        let rijdt = p.speed > vervoer.beweegt && p.course >= 0
        guard let r = spoor.raak(p.coordinate, koers: rijdt ? p.course : nil, vanaf: op, venster: op == 0 ? 5000 : 2000) else { return }
        let marge = max(vervoer == .lopen ? 30 : 40, min(90, p.horizontalAccuracy * 1.3))
        if r.naast <= marge {
            ernaast = 0; op = max(r.op, op - 60)
            plek = r.punt; koers = r.koers
        } else {
            plek = p.coordinate; if rijdt { koers = p.course }
            ernaast += 1
            if fase == .rijden, bij == nil, ernaast >= 4, rijdt, Date.now.timeIntervalSince(laatsteZoek) > 10 { herbereken() }
        }
        reken()
    }
    private func volg() { if let p = laatsteFix { verwerk(p) } }

    private func reken() {
        guard let route, let spoor else { return }
        let vorige = stap
        while stap < route.stappen.count - 1, spoor.stapOp[stap] < op + 8 { stap += 1 }
        if stap != vorige { vorigTot = .infinity }
        totStap = max(0, spoor.stapOp[min(stap, spoor.stapOp.count - 1)] - op)
        restMeters = max(0, spoor.lengte - op)
        let hier = route.stappen[max(0, stap - 1)], deel = hier.m > 0 ? min(1, totStap / Double(hier.m)) : 0
        let files = route.verkeer.reduce(0.0) { t, x in
            guard let v = x.vertraging, let l = x.lengte, l > 0 else { return t }
            return t + Double(v) * max(0, min(1, (Double(x.op + l) - op) / Double(l)))
        }
        restSeconden = Int(Double(hier.s) * deel + route.stappen.dropFirst(stap).reduce(0) { $0 + Double($1.s) } + files)
        let i = max(0, spoor.index(op) - 1), l = route.limiet.last { $0.first ?? 0 <= i }?.last ?? 0
        // een matrixbord van de laatste 1500 meter gaat voor het vaste bord
        let bord = route.verkeer.last { $0.limiet != nil && Double($0.op) <= op && op - Double($0.op) < 1500 }?.limiet
        limiet = vervoer == .auto ? bord ?? (l > 0 ? l : nil) : nil
        straks = komend.first { $0.soort != "snelheid" && Double($0.op) - op < 5000 }
        tekstbord = vervoer == .auto ? route.bord(na: op, NaviInstellingen.shared.borden) : nil
        if vervoer == .auto, abs(op - hectoOp) > 20, let p = plek { hectoOp = op; hecto = Palen.shared.bij(p, koers: koers, weg: hier.weg) }
        guard fase == .rijden else { return }
        langsHalte()
        let dichtbij: Double = vervoer == .lopen ? 20 : 35
        if restMeters < dichtbij || (stap == route.stappen.count - 1 && restMeters < 60 && snelheid < 12 && vervoer != .lopen) { aangekomen(); return }
        flitsen(route); vraagBevestiging(route); leesBord()
        spreek(route)
    }

    /// Ben je bij een halte, of er al voorbij?
    private func langsHalte() {
        func ver(_ h: Halte) -> Double { laatsteFix.map { $0.distance(from: CLLocation(latitude: h.plek.lat, longitude: h.plek.lon)) } ?? .infinity }
        if let h = halten.first, snelheid < 15, ver(h) < (vervoer == .auto ? 90 : 40) {
            bij = h; halten.removeFirst(); halteOp = Array(halteOp.dropFirst()); bewaar()
            zeg(tr("Je bent bij je tussenstop, %1.", h.plek.naam))
        } else if halten.first != nil, let o = halteOp.first, op > o + 100 { halten.removeFirst(); halteOp = Array(halteOp.dropFirst()); bewaar() }     // langsgereden telt ook
        if nietAlles, halten.count <= Self.maxVia { nietAlles = false; herbereken(dwing: true) }
        if let h = bij, ver(h) > (vervoer == .auto ? 250 : 80) { bij = nil }
    }
    private func aangekomen() {
        fase = .er; rust(); Self.bewaard = nil; flits = nil; traject = nil; voorstel = nil; Melder.shared.vraag = nil
        verslag = Verslag(seconden: max(1, Int(Date.now.timeIntervalSince(vertrokken) - pauzeDuur)), meters: gereden)
        if doel?.id == Plek.autoId { Plaatsen.shared.vergeetAuto(); zeg(tr("Je bent bij je auto.")) } else { zeg(tr("Je bent er.")) }
    }

    /// Flitspalen en trajectcontroles, alleen als de gebruiker ze aanzette. De server geeft ze alleen in Nederland.
    private func flitsen(_ r: NaviRoute) {
        guard NaviInstellingen.shared.flits, vervoer == .auto, let p = laatsteFix else { flits = nil; traject = nil; return }
        if var t = traject { t.op = op; t.nu = p.timestamp; traject = op >= t.tot || op < t.van - 200 ? nil : t }
        else if let x = r.flits.first(where: { $0.soort == "traject" && op >= Double($0.op) && op < Double($0.op + ($0.lengte ?? 0)) - 100 }) {
            traject = TrajectMeter(id: x.id, limiet: x.limiet ?? limiet, van: op, tot: Double(x.op + (x.lengte ?? 0)), begin: p.timestamp, op: op, nu: p.timestamp)
        }
        flits = r.flits.first { Double($0.op) > op && Double($0.op) - op < 1000 && (NaviInstellingen.shared.anderen || $0.stemId == nil) && !Melder.shared.isEigen($0.stemId) }
        if let f = flits { let d = Double(f.op) - op; if d <= 600, d > 40, gezegd.insert("f" + f.id).inserted { zeg(NaviTekst.flits(f, over: d), waarschuwing: true) } }
    }
    /// Een waarschuwing op een tekstbord zeggen we één keer, op tijd om nog te kunnen kiezen.
    private func leesBord() {
        guard NaviInstellingen.shared.bordStem, let b = tekstbord, case let d = Double(b.op) - op, d > 150, d < max(900, snelheid * 15), let z = NaviTekst.bord(b, over: d), gezegd.insert("b" + b.id + (b.zin ?? "")).inserted else { return }
        zeg(z, waarschuwing: true)
    }
    /// Net langs een melding van gebruikers gereden: vraag of het er nog is.
    private func vraagBevestiging(_ r: NaviRoute) {
        guard NaviInstellingen.shared.bevestigen, NaviInstellingen.shared.anderen, Melder.shared.vraag == nil else { return }
        func net(_ o: Int, _ l: Int?) -> Bool { let e = Double(o + (l ?? 0)); return op > e + 60 && op < e + 500 }
        if let x = r.verkeer.first(where: { $0.mid != nil && net($0.op, $0.lengte) && Melder.shared.magVragen($0.mid) }) { Melder.shared.vraagNa(x.mid, x.soort, x.tekst) }
        else if NaviInstellingen.shared.flits, let x = r.flits.first(where: { net($0.op, nil) && Melder.shared.magVragen($0.stemId) }) { Melder.shared.vraagNa(x.stemId, x.soort, NaviTekst.standaard(x.soort)) }
    }

    /// De zin voor de stem. Ligt er een verkeerslicht bij de afslag, dan is dat het makkelijkste herkenningspunt.
    func zin(_ s: NaviStap) -> String {
        guard ["afslaan", "aanhouden", "keren"].contains(s.soort), NaviInstellingen.shared.lichten, let r = route, let i = r.stappen.firstIndex(of: s), let o = spoor?.stapOp[i], r.lichten.contains(where: { abs(Double($0) - o) <= 40 }) else { return s.zin }
        // in het Nederlands past het midden in de zin, in andere talen zetten we het ervoor
        guard Taal.code == "nl" else { return tr("Bij de verkeerslichten: %1", s.zin.klein) }
        guard ["Sla ", "Houd ", "Keer "].contains(where: { s.zin.hasPrefix($0) }), let g = s.zin.firstIndex(of: " ") else { return s.zin }
        return "\(s.zin[..<g])" + " bij de verkeerslichten" + "\(s.zin[g...])"
    }

    /// Bij aankomst en stops spreekt de app pas als je er echt bent.
    private static let punten: Set<String> = ["aankomst", "stop"]
    /// Voor achter "Over 800 meter,".
    private func straksZin(_ s: NaviStap) -> String {
        switch s.soort { case "aankomst": tr("ben je er"); case "stop": tr("ben je bij je tussenstop"); default: zin(s).klein }
    }
    private func spreek(_ r: NaviRoute) {
        guard let s = huidig else { return }
        let mom = NaviTekst.momenten(snelheid, vervoer)
        for (n, m) in mom.enumerated() where vorigTot > m && totStap <= m {
            let k = "s\(stap).\(n)"; guard gezegd.insert(k).inserted else { continue }
            if n == mom.count - 1 { if !Self.punten.contains(s.soort) { zeg(zin(s) + ".") }; break }
            let baan = n == 1 ? s.stroken.flatMap(NaviTekst.stroken) : nil
            if totStap > (n + 1 < mom.count ? mom[n + 1] * (vorigTot == .infinity ? 1.9 : 1.15) : 0) { zeg(tr("Over %1, %2.", NaviTekst.gesproken(totStap), straksZin(s)) + (baan.map { " \($0)." } ?? "")) }
            break
        }
        vorigTot = totStap
        // een spookrijder gaat voor alles en komt je tegemoet: ver van tevoren waarschuwen
        if let x = komend.first(where: { $0.soort == "spookrijder" }), Double(x.op) - op < 5000, gezegd.insert("v" + x.id).inserted { zeg(NaviTekst.letOp(x, over: max(10, Double(x.op) - op)), waarschuwing: true); return }
        for x in komend where ["file", "ongeval", "pech", "obstakel", "kruis", "dicht", "brug", "zicht", "glad", "dier", "persoon", "wegdek", "hulpdienst"].contains(x.soort) {
            let d = Double(x.op) - op; if d > max(600, snelheid * 15) { break }
            guard d > 100, gezegd.insert("v" + x.id).inserted else { continue }
            zeg(NaviTekst.letOp(x, over: d), waarschuwing: true); break
        }
    }
    private func zeg(_ t: String, waarschuwing: Bool = false) { stem.zeg(t, waarschuwing: waarschuwing) }

    #if DEBUG
    /// Voor schermafbeeldingen en de proefrit in de simulator.
    func demo(_ r: [NaviRoute], doel d: Plek, op m: Double, rijden: Bool, kmu: Double = 96) {
        stop(); doel = d; routes = r; verkeerIn = ["NL"]; stil = false; fase = .kiezen; laatsteFix = nil; keuze = 0; zet(0); guard rijden, let spoor else { return }
        laatsteVerkeer = .distantFuture; fase = .rijden; op = m; plek = spoor.plek(m); koers = Spoor.koers(spoor.plek(m), spoor.plek(m + 15)); snelheid = kmu; stap = 1; reken()
    }
    func demoVoorstel(_ v: Voorstel) { voorstel = v }
    func demoHalten(_ l: [Halte]) { halten = l; if let route, let spoor { halteOp = plekken(l, route, spoor) }; versie += 1 }
    func demoExtra(flits f: NaviFlits? = nil, traject t: TrajectMeter? = nil, pauze: Bool = false) { flits = f; traject = t; if pauze { gepauzeerd = true; snelheid = 0 } }
    func demoAankomst(_ v: Verslag, op p: CLLocationCoordinate2D? = nil, geparkeerd g: Bool = false) { if let spoor { op = spoor.lengte }; plek = p ?? spoor?.punten.last; fase = .er; verslag = v; geparkeerd = g }
    #endif
}

/// Midden in een zin zonder hoofdletter. In het Duits kan het een zelfstandig naamwoord zijn: dan blijft hij staan.
extension String { var klein: String { Taal.code == "de" ? self : prefix(1).lowercased() + dropFirst() } }

/// Leest aanwijzingen voor en zet muziek of een podcast even zachter. De rit en Meerijden delen dezelfde stem.
@MainActor
final class Stem: NSObject {
    static let shared = Stem()
    private let s = AVSpeechSynthesizer()
    private var sinds = Date.distantPast
    /// De microfoon staat aan: dan zeggen we even niets.
    var luistert = false
    private lazy var taal = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == Taal.stem }.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: Taal.stem)
    override init() { super.init(); s.delegate = self }
    /// Een waarschuwing klinkt ook als je alleen waarschuwingen wilt horen.
    func zeg(_ t: String, waarschuwing: Bool = false) {
        let i = NaviInstellingen.shared
        #if DEBUG
        if Demo.scherm != nil { return }
        #endif
        guard !luistert, !i.stil, waarschuwing || !i.alleenWaarschuwen else { return }
        let a = AVAudioSession.sharedInstance()
        try? a.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        if a.promptStyle == .none { return }                  // tijdens bellen of Siri in de auto vraagt iOS om stil te zijn
        if a.promptStyle == .short { AudioServicesPlaySystemSound(1057); return }
        try? a.setActive(true)
        let u = AVSpeechUtterance(string: t); u.voice = taal; u.volume = i.volume.sterkte; u.prefersAssistiveTechnologySettings = false
        // twee zinnen op hetzelfde moment komen na elkaar, anders valt een flitspaal of afslag weg
        if s.isSpeaking, Date.now.timeIntervalSince(sinds) > 1 { s.stopSpeaking(at: .word) }
        sinds = .now
        s.speak(u)
    }
    func stop() { s.stopSpeaking(at: .immediate); klaar() }
    private func klaar() { if !s.isSpeaking { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } }
}
extension Stem: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ x: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { Task { @MainActor in self.klaar() } }
}
