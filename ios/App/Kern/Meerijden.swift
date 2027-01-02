import CoreLocation
import UIKit

/// Rijden zonder route: de kaart volgt je en je hoort files, meldingen, open bruggen en (als je dat aanzet) flitspalen op je weg.
/// Vraagt elke minuut of na 4 km wat er om je heen is.
@MainActor @Observable
final class Meerijden: NSObject, CLLocationManagerDelegate {
    static let shared = Meerijden()

    private(set) var aan = false
    /// De eerstvolgende waarschuwing op je weg; `op` is hoeveel meter dat nog is.
    private(set) var straks: NaviMelding?
    private(set) var plek: CLLocationCoordinate2D?
    private(set) var koers = 0.0
    private(set) var snelheid = 0.0
    private(set) var traject: TrajectMeter?
    private(set) var tekstbord: NaviBord?
    private(set) var hecto: HectoPaal?
    @ObservationIgnored private var borden: [NaviBord] = []
    /// Buiten Nederland hebben we alleen verkeer waar dat open data is.
    private(set) var inNl = true
    private(set) var fout: String?
    /// Weten we wat er om je heen is? Zonder verbinding zeggen we niet dat de weg vrij is.
    private(set) var bekend = false
    /// Alles om je heen, voor de kaart. `versie` telt op als dat verandert.
    private(set) var rond: [NaviMelding] = []
    private(set) var versie = 0

    @ObservationIgnored private(set) var fix: CLLocation?
    @ObservationIgnored private let gps = CLLocationManager()
    @ObservationIgnored private var klok: Task<Void, Never>?
    @ObservationIgnored private var gehaald: (at: Date, plek: CLLocation, flits: Bool)?
    @ObservationIgnored private var haalt = false
    @ObservationIgnored private var trajecten: [(flits: NaviFlits, spoor: Spoor)] = []
    @ObservationIgnored private var gezegd: Set<String> = []
    @ObservationIgnored private var naderde: Set<String> = []

    override init() { super.init(); gps.delegate = self; gps.desiredAccuracy = kCLLocationAccuracyBestForNavigation; gps.activityType = .automotiveNavigation; gps.pausesLocationUpdatesAutomatically = false }

    func start() {
        guard !aan, !Rit.shared.bezig else { return }
        Palen.shared.laad(); tekstbord = nil; hecto = nil; borden = []
        aan = true; fout = nil; gezegd = []; naderde = []; rond = []; trajecten = []; gehaald = nil; fix = nil; plek = nil; bekend = false; inNl = true; versie += 1
        if gps.authorizationStatus == .notDetermined { gps.requestWhenInUseAuthorization() } else { begin() }
        UIApplication.shared.isIdleTimerDisabled = true
        klok = Task { [weak self] in while !Task.isCancelled { await self?.haal(); try? await Task.sleep(for: .seconds(10)) } }
    }
    private func begin() {
        guard [.authorizedWhenInUse, .authorizedAlways].contains(gps.authorizationStatus) else { fout = tr("Routevrij heeft je locatie nodig om te navigeren. Geef toestemming en probeer het opnieuw."); return }
        fout = nil; gps.startUpdatingLocation(); gps.allowsBackgroundLocationUpdates = true; gps.showsBackgroundLocationIndicator = true
    }
    func stop() {
        guard aan else { return }
        aan = false; klok?.cancel(); gps.stopUpdatingLocation(); gps.allowsBackgroundLocationUpdates = false; UIApplication.shared.isIdleTimerDisabled = false
        straks = nil; traject = nil; rond = []; snelheid = 0; versie += 1; Stem.shared.stop(); Melder.shared.vraag = nil
    }

    private func haal() async {
        guard aan, !haalt, let p = fix else { return }
        let f = NaviInstellingen.shared.flits
        if let g = gehaald, Date.now.timeIntervalSince(g.at) < 60, p.distance(from: g.plek) < 4000, g.flits == f { return }
        haalt = true; defer { haalt = false }
        struct Body: Encodable { let v = 3; let soorten = 2; let taal: String, lat, lon: Double, koers: Int?, straal = 15_000, flits: Bool, borden: Bool }
        var r = URLRequest(url: Routevrij.api.appending(path: "navi/rond"), timeoutInterval: 20); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONEncoder().encode(Body(taal: Taal.code, lat: p.coordinate.latitude, lon: p.coordinate.longitude, koers: p.speed > 3 && p.course >= 0 ? Int(p.course) % 360 : nil, flits: f, borden: NaviInstellingen.shared.borden != .uit))
        guard let d = try? await Net.haal(r), let a = try? JSONDecoder().decode(NaviRond.self, from: d), aan else { if gehaald.map({ Date.now.timeIntervalSince($0.at) > 300 }) ?? true { bekend = false }; return }
        gehaald = (.now, p, f); bekend = a.verkeerIn.map { !$0.isEmpty } ?? true; inNl = a.inNl ?? true
        let fl = f && inNl ? a.flits ?? [] : []
        trajecten = []
        for x in fl where x.soort == "traject" { if let t = x.lijn { let s = Spoor(punten: Spoor.uit(t)); if s.lengte > 200 { trajecten.append((x, s)) } } }
        if let t = traject, !trajecten.contains(where: { $0.flits.id == t.id }) { traject = nil }
        // een trajectcontrole begint bij het eerste punt van zijn lijn
        let camera = fl.compactMap { x -> NaviMelding? in
            let c = x.lijn.flatMap { Spoor.uit($0).first }
            guard let la = c?.latitude ?? x.lat, let lo = c?.longitude ?? x.lon else { return nil }
            return NaviMelding(id: x.id, soort: x.soort, tekst: NaviTekst.standaard(x.soort), lat: la, lon: lo, lengte: x.lengte, limiet: x.limiet, koers: x.koers, n: x.n, gebruiker: x.stemId != nil, mid: x.stemId)
        }
        borden = a.borden ?? []
        zet(a.verkeer.filter { $0.soort != "snelheid" } + camera)
    }
    private func zet(_ l: [NaviMelding]) { rond = l; versie += 1; reken() }

    // MARK: Volgen

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { if let p = l.last { Task { @MainActor in self.verwerk(p) } } }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { Task { @MainActor in if self.aan, self.gps.authorizationStatus != .notDetermined { self.begin() } } }

    private func verwerk(_ p: CLLocation) {
        guard aan, p.horizontalAccuracy >= 0, p.horizontalAccuracy < 200 else { return }
        let eerste = fix == nil; fix = p; plek = p.coordinate; snelheid = max(0, p.speed) * 3.6
        if p.speed > 3, p.course >= 0 { koers = p.course }
        if eerste { Task { await haal() } }
        reken()
    }
    /// Wat ligt er voor je, in jouw rijrichting?
    private func reken() {
        guard let plek else { return }
        let i = NaviInstellingen.shared
        func ver(_ x: NaviMelding) -> Double { Spoor.meters(plek, .init(latitude: x.lat, longitude: x.lon)) }
        /// Vooruit in een kegel, en niet voor de andere rijbaan.
        func voor(_ x: NaviMelding, _ d: Double) -> Bool {
            Spoor.hoek(Spoor.koers(plek, .init(latitude: x.lat, longitude: x.lon)), koers) < (d < 400 ? 50 : 22) && (x.koers.map { Spoor.hoek(Double($0), koers) < 60 } ?? true)
        }
        let l = rond.filter { i.toont($0) && !Melder.shared.isEigen($0.mid) }.map { ($0, ver($0)) }
        let vooruit = l.filter { $0.0.soort != "verkeerscamera" && $0.1 < ($0.0.soort == "spookrijder" ? 5000 : 3000) && voor($0.0, $0.1) }.sorted { $0.1 < $1.1 }
        let eerst = vooruit.first { $0.0.soort == "spookrijder" } ?? vooruit.first      // een spookrijder gaat voor alles
        straks = eerst.map { var x = $0.0; x.op = Int($0.1); return x }
        if let (x, d) = eerst, snelheid > 10 {
            if d < 300 { naderde.insert(x.id) }
            let grens = x.soort == "spookrijder" ? 5000 : NaviTekst.isFlits(x.soort) ? 600 : max(600, snelheid * 15)
            if d < grens, d > 80, x.soort != "werk", gezegd.insert(x.id).inserted {
                Stem.shared.zeg(NaviTekst.isFlits(x.soort) ? NaviTekst.flits(NaviFlits(id: x.id, soort: x.soort, limiet: x.limiet), over: d) : NaviTekst.letOp(x, over: d), waarschuwing: true)
            }
        }
        // tekstborden staan langs de weg: vooruit in een kegel en voor jouw rijrichting
        var dichtst = Double.infinity, bord: NaviBord?
        for b in borden where i.borden.toont(b) {
            let p = CLLocationCoordinate2D(latitude: b.lat, longitude: b.lon), d = Spoor.meters(plek, p); if d >= (b.letOp ? 1500 : 900) || d >= dichtst { continue }
            if Spoor.hoek(Spoor.koers(plek, p), koers) >= (d < 300 ? 45 : 15) { continue }
            if let k = b.koers, Spoor.hoek(Double(k), koers) >= 50 { continue }
            dichtst = d; var x = b; x.op = Int(d); bord = x
        }
        tekstbord = bord
        if i.bordStem, snelheid > 10, let b = tekstbord, b.op > 150, Double(b.op) < max(900, snelheid * 15), let z = NaviTekst.bord(b, over: Double(b.op)), gezegd.insert("b" + b.id + (b.zin ?? "")).inserted { Stem.shared.zeg(z, waarschuwing: true) }
        hecto = Palen.shared.bij(plek, koers: snelheid > 10 ? koers : nil)
        // net voorbij: is het er nog?
        if i.bevestigen, i.anderen, Melder.shared.vraag == nil, let (x, _) = l.first(where: { naderde.contains($0.0.id) && $0.1 > 80 && $0.1 < 700 && !voor($0.0, $0.1) && Melder.shared.magVragen($0.0.mid) }) { Melder.shared.vraagNa(x.mid, x.soort, x.tekst) }
        volgTraject()
    }
    private func volgTraject() {
        guard let p = fix, NaviInstellingen.shared.flits else { traject = nil; return }
        for (f, s) in trajecten where traject == nil || traject?.id == f.id {
            guard let r = s.raak(p.coordinate, koers: koers, vanaf: 0, venster: .infinity), r.naast < 45, Spoor.hoek(r.koers, koers) < 45, r.op > 1, r.op < s.lengte - 1 else { if traject?.id == f.id { traject = nil }; continue }
            if var t = traject { t.op = r.op; t.nu = p.timestamp; traject = t }
            else { traject = TrajectMeter(id: f.id, limiet: f.limiet, van: r.op, tot: s.lengte, begin: p.timestamp, op: r.op, nu: p.timestamp) }
            return
        }
    }

    #if DEBUG
    func demo(_ l: [NaviMelding], bij c: CLLocationCoordinate2D, koers k: Double, kmu: Double) { aan = true; bekend = true; plek = c; koers = k; snelheid = kmu; zet(l) }
    #endif
}
