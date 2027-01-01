import CoreLocation
import Observation
import WatchKit

/// De rit zoals de iPhone hem doorgeeft. De Watch toont, trilt en stuurt je knoppen terug.
@MainActor @Observable
final class WatchRit: NSObject, CLLocationManagerDelegate {
    static let shared = WatchRit()
    private(set) var bericht: RitBericht?
    /// Een nieuwe waarschuwing staat even groot in beeld.
    private(set) var groot: RitBericht.LetOp?
    private(set) var vraagt = false
    /// De opdracht waar we op wachten: "stop", of bij starten de bestemming.
    private(set) var bezig: String?
    var fout: String?
    private var gereden = 0.0                       // door de Watch zelf geteld sinds het laatste bericht
    @ObservationIgnored private var ontvangen = Date.distantPast
    @ObservationIgnored private var laatste: Int64 = 0
    @ObservationIgnored private var tikker = Tikker()
    @ObservationIgnored private var grootTaak: Task<Void, Never>?
    @ObservationIgnored private var trilTaak: Task<Void, Never>?
    @ObservationIgnored private let gps = CLLocationManager()
    @ObservationIgnored private var aan = false
    @ObservationIgnored private var gevraagd = false
    @ObservationIgnored private var fix: CLLocation?
    @ObservationIgnored private var klok: Task<Void, Never>?

    override init() { super.init(); gps.delegate = self; gps.desiredAccuracy = kCLLocationAccuracyNearestTenMeters; gps.activityType = .otherNavigation }

    var meters: Int { max(0, (bericht?.meters ?? 0) - Int(gereden)) }
    /// Al een tijdje niets gehoord: dan klopt de afslag niet meer.
    func isOud(_ nu: Date) -> Bool { nu.timeIntervalSince(ontvangen) > RitBericht.vers }

    func neem(_ d: Data?, live: Bool) { if let d, let b = try? JSONDecoder().decode(RitBericht.self, from: d) { neem(b, live: live) } }
    private func neem(_ b: RitBericht, live: Bool) {
        guard b.nr > laatste else { return }; laatste = b.nr
        // de context kan van een rit van eerder zijn
        let leeftijd = live ? 0 : max(0, Date.now.timeIntervalSince(b.at)), houdbaar: [RitBericht.Fase: TimeInterval] = [.rijden: 1800, .er: 1800, .pauze: 6 * 3600]
        guard b.fase != .uit, leeftijd < houdbaar[b.fase] ?? 0 else { sluit(); return }
        bericht = b; ontvangen = .now - leeftijd; gereden = 0
        tik(); volg()
    }
    /// Alleen op de Watch; de rit op je iPhone blijft staan.
    func sluit() { bericht = nil; groot = nil; grootTaak?.cancel(); stopVolgen() }

    // MARK: Trillen

    private func tik() {
        guard let b = bericht, !isOud(.now), let t = tikker.neem(b, meters: meters) else { return }
        tril(t)
        if t == .waarschuwing, let w = b.letOp {
            groot = w; grootTaak?.cancel(); grootTaak = Task { try? await Task.sleep(for: .seconds(5)); if !Task.isCancelled { groot = nil } }
        } else { groot = nil }      // de afslag gaat voor
    }
    /// Met de pols omlaag staat Apple alleen de navigatietikken toe, en alleen zolang de locatie doorloopt. Vandaar dan een, twee of drie keer.
    private func tril(_ t: Tikker.Tik) {
        let voor = WKApplication.shared().applicationState == .active
        switch t {
        case .links: speel(aan ? .navigationLeftTurn : .directionUp)
        case .rechts: speel(aan ? .navigationRightTurn : .directionDown)
        case .actie: speel(aan ? .navigationGenericManeuver : .start)
        case .waarschuwing: if voor || !aan { speel(.notification) } else { speel(.navigationGenericManeuver, 2) }
        case .aankomst: if voor || !aan { speel(.success) } else { speel(.navigationGenericManeuver, 3) }
        }
    }
    private func speel(_ h: WKHapticType, _ keer: Int = 1) {
        trilTaak?.cancel()
        trilTaak = Task { for i in 0..<keer { if i > 0 { try? await Task.sleep(for: .milliseconds(900)) }; if Task.isCancelled { return }; WKInterfaceDevice.current().play(h) } }
    }

    // MARK: Doorlopen met de pols omlaag

    /// Zolang de locatie doorloopt, laat watchOS de app draaien. Starten kan alleen met de app in beeld. De plek blijft op de Watch:
    /// we tellen er alleen de meters mee door als een bericht van de iPhone even uitblijft.
    func volg() {
        guard let b = bericht, b.fase == .rijden, b.tikken else {
            if aan { let er = bericht?.fase == .er; Task { if er { try? await Task.sleep(for: .seconds(4)) }; if bericht?.fase != .rijden || bericht?.tikken != true { stopVolgen() } } }
            return
        }
        guard !aan, WKApplication.shared().applicationState == .active else { return }
        switch gps.authorizationStatus {
        case .notDetermined: if !gevraagd { gevraagd = true; gps.requestWhenInUseAuthorization() }
        case .authorizedWhenInUse, .authorizedAlways:
            aan = true; fix = nil; gps.allowsBackgroundLocationUpdates = true; gps.startUpdatingLocation()
            klok = Task { [weak self] in while !Task.isCancelled { try? await Task.sleep(for: .seconds(10)); if !Task.isCancelled { await self?.waak() } } }
        default: break
        }
    }
    private func stopVolgen() { guard aan else { return }; aan = false; klok?.cancel(); gps.stopUpdatingLocation(); gps.allowsBackgroundLocationUpdates = false }
    /// Stil geworden: vraag de iPhone hoe het staat, en stop na vijf minuten om de batterij te sparen.
    private func waak() async {
        guard isOud(.now) else { return }
        if Date.now.timeIntervalSince(ontvangen) > 300 { stopVolgen() } else { await vraagStand() }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { Task { @MainActor in self.volg() } }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { if let p = l.last { Task { @MainActor in self.tel(p) } } }
    private func tel(_ p: CLLocation) {
        guard aan, p.horizontalAccuracy >= 0, p.horizontalAccuracy < 50 else { return }
        if let v = fix, p.speed > 1, v.timestamp >= ontvangen - 1 { gereden += min(200, p.distance(from: v)); tik() }
        fix = p
    }

    // MARK: Naar de iPhone

    func vraagStand() async { guard !vraagt else { return }; vraagt = true; _ = await Telefoon.shared.stuur(.stand); vraagt = false }
    func doe(_ o: RitBericht.Opdracht, naar: String = "") async {
        guard bezig == nil else { return }
        #if DEBUG
        if UserDefaults.standard.string(forKey: "scherm") != nil { return }
        #endif
        bezig = naar.isEmpty ? o.rawValue : naar; defer { bezig = nil }
        if let t = await Telefoon.shared.stuur(o, naar: naar) { fout = t }
    }

    #if DEBUG
    func demo(_ s: String) {
        let dag = Calendar.current.date(bySettingHour: 10, minute: 24, second: 0, of: .now) ?? .now
        var b = RitBericht(); b.fase = .rijden; b.doel = "Kamp 12, Amersfoort"; b.aankomst = dag; b.seconden = 2580; b.rest = 42_300; b.tikken = false
        b.soort = "afslaan"; b.pijl = "rechts"; b.kop = DemoTaal.zin("Sla rechtsaf"); b.weg = "Europaweg"; b.meters = 300
        b.hierna = [.init(soort: "afslaan", pijl: "rechts", kop: DemoTaal.zin("Sla rechtsaf"), weg: "Europaweg", verder: 0), .init(soort: "afrit", pijl: "licht_rechts", kop: DemoTaal.zin("Neem afslag 19"), weg: "A1 Amersfoort", verder: 3900), .init(soort: "aanhouden", pijl: "licht_links", kop: DemoTaal.zin("Houd links aan"), weg: "A1 Amersfoort", verder: 37_500),
                    .init(soort: "rotonde", pijl: "links", kop: DemoTaal.zin("Neem de derde afslag"), weg: "Stadsring", verder: 40_900), .init(soort: "aankomst", pijl: "recht", kop: tr("Je bent er"), weg: "", verder: 42_000)]
        switch s {
        case "ritstrook":
            b.soort = "aanhouden"; b.pijl = "licht_rechts"; b.kop = DemoTaal.zin("Houd rechts aan"); b.weg = "A28 Zwolle, Amersfoort"; b.meters = 800; b.seconden = 540; b.rest = 7_100; b.baan = tr("Kies een van de twee rechter rijstroken")
            b.stroken = [.init(p: ["recht"], g: false), .init(p: ["recht"], g: false), .init(p: ["licht_rechts"], g: true, k: "licht_rechts"), .init(p: ["licht_rechts"], g: true, k: "licht_rechts")]
        case "ritwaarschuwing", "ritrest":
            b.kop = tr("Blijf op deze weg"); b.weg = "A28 Zwolle, Amersfoort"; b.soort = "aanhouden"; b.pijl = "licht_rechts"; b.meters = 9_700; b.seconden = 1_020; b.rest = 16_400
            let w = RitBericht.LetOp(id: "v", soort: "file", icoon: "car.2.fill", tekst: tr("Langzaam verkeer"), meters: 800, tik: true)
            b.letOp = w; if s == "ritwaarschuwing" { groot = w }
        case "ritpauze": b.fase = .pauze
        case "riter": b.fase = .er
        case "ritoud": bericht = b; ontvangen = .distantPast; return
        default: break
        }
        bericht = b; ontvangen = .distantFuture
    }
    #endif
}
