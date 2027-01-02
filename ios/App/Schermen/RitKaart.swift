import MapKit
import SwiftUI

/// Apple Kaarten schuin van achter de auto, met de route, files en meldingen. Volgt de rit zelf; ook het scherm van CarPlay gebruikt hem.
@MainActor
final class RitKaartView: UIView, MKMapViewDelegate, UIGestureRecognizerDelegate {
    private final class Lijn: MKPolyline { var soort = "" }
    private final class Punt: MKPointAnnotation { var soort = "", nummer = 0 }
    let kaart = MKMapView()
    /// Ruimte die panelen innemen, zodat de auto en de hele route zichtbaar blijven.
    var rand = UIEdgeInsets(top: 230, left: 40, bottom: 200, right: 40) { didSet { if rand != oldValue { overzichtGezet = false; werkBij() } } }
    var losGemaakt: ((Bool) -> Void)?
    /// Het lage, brede scherm van de auto: jij hoger in beeld, en zonder route de kaart rond je plek.
    var opAutoscherm = false { didSet { kaart.removeAnnotation(auto); auto.title = nil; werkBij() } }
    private(set) var los = false { didSet { if los != oldValue { losGemaakt?(los) } } }
    private let rit = Rit.shared, auto = Punt(), autoBeeld = AutoBeeld()
    private var versie = -1, verkeerVersie = -1, bochtStap = -1, keuze = -1, overzichtGezet = false, actief = true, satelliet: Bool?

    private var halten: [String] = [], stijl = "", lichten: [Double] = [], meeVersie = -1, icoon: RitIcoon?
    private var haltenNu: [String] { rit.halten.map(\.id) }
    /// Alles uit de instellingen dat bepaalt wat er getekend wordt.
    private var stijlNu: String { let i = NaviInstellingen.shared; return [i.files, i.ongevallen, i.wegwerk, i.bruggen, i.flits, i.anderen].map { $0 ? "1" : "0" }.joined() }

    init() {
        super.init(frame: .zero)
        kaart.delegate = self; kaart.showsCompass = false; kaart.showsUserLocation = false; kaart.isRotateEnabled = true; kaart.pointOfInterestFilter = .init(including: [.evCharger, .gasStation, .parking])
        zetKaart()
        kaart.frame = bounds; kaart.autoresizingMask = [.flexibleWidth, .flexibleHeight]; addSubview(kaart)
        for g in [UIPanGestureRecognizer(target: self, action: #selector(schuif)), UIPinchGestureRecognizer(target: self, action: #selector(schuif))] { g.delegate = self; kaart.addGestureRecognizer(g) }
        auto.soort = "auto"; volg()
    }
    required init?(coder: NSCoder) { nil }
    override func willMove(toWindow w: UIWindow?) { super.willMove(toWindow: w); actief = w != nil; if actief { overzichtGezet = false; volg() } }
    override func layoutSubviews() { super.layoutSubviews(); if rit.fase == .kiezen || rit.overzicht { overzichtGezet = false; werkBij() } }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }
    @objc private func schuif(_ g: UIGestureRecognizer) { if g.state == .began, rit.fase == .rijden || rit.fase == .uit { los = true } }
    func terug() { los = false; rit.overzicht = false; werkBij() }

    /// Gewone kaart of satellietbeeld. Files van Apple en tankstations staan op allebei.
    private func zetKaart() {
        let s = NaviInstellingen.shared.kaart == .satelliet; guard s != satelliet else { return }; satelliet = s
        if s { let c = MKHybridMapConfiguration(elevationStyle: .realistic); c.showsTraffic = true; c.pointOfInterestFilter = kaart.pointOfInterestFilter; kaart.preferredConfiguration = c }
        else { let c = MKStandardMapConfiguration(elevationStyle: .realistic, emphasisStyle: .muted); c.showsTraffic = true; c.pointOfInterestFilter = kaart.pointOfInterestFilter; kaart.preferredConfiguration = c }
    }
    private func volg() {
        guard actief else { return }
        withObservationTracking { werkBij() } onChange: { [weak self] in Task { @MainActor in self?.volg() } }
    }

    private func werkBij() {
        let r = rit, i = NaviInstellingen.shared, h = haltenNu, st = stijlNu
        zetKaart()
        if icoon != i.icoon { icoon = i.icoon; autoBeeld.icoon = i.icoon }
        if r.fase == .uit, Meerijden.shared.aan { rijMee(st); return }
        meeVersie = -1
        if opAutoscherm, r.fase == .uit { rust(); return }
        if versie != r.versie || verkeerVersie != r.verkeerVersie || keuze != r.keuze || halten != h || stijl != st { halten = h; stijl = st; versie = r.versie; verkeerVersie = r.verkeerVersie; keuze = r.keuze; bochtStap = -1; overzichtGezet = false; teken() }
        if lichten != r.lichten { lichten = r.lichten; tekenLichten() }
        if r.fase == .rijden, bochtStap != r.stap { bochtStap = r.stap; tekenBocht() }
        guard let p = r.plek else { if r.fase == .kiezen { toonAlles() }; return }
        if auto.title == nil { auto.title = tr("Jij"); auto.coordinate = p; kaart.addAnnotation(auto) }
        if r.fase == .kiezen || r.overzicht { auto.coordinate = p; autoBeeld.transform = CGAffineTransform(rotationAngle: (r.koers - kaart.camera.heading) * .pi / 180); toonAlles(); return }
        if r.fase == .er { toonAankomst(p); return }
        overzichtGezet = false
        let snel = r.snelheid, dichtbij = r.totStap < 350 && snel < 75
        volg(p, koers: r.koers, ver: r.vervoer == .lopen ? 280 : snel > 85 ? 950 : snel > 55 ? 700 : dichtbij ? 380 : 520)
    }
    /// Kaart achter je aan, met je rijrichting of het noorden boven, schuin of plat.
    private func volg(_ p: CLLocationCoordinate2D, koers k: Double, ver: Double) {
        let i = NaviInstellingen.shared, hoek = k * .pi / 180, voor = i.noordBoven ? 0 : ver * (i.schuin ? (opAutoscherm ? (rit.fase == .uit ? 0.07 : 0.13) : 0.24) : opAutoscherm ? 0.1 : 0.16) / 111_195, afstand = i.schuin ? ver : ver * 1.5
        let mid = CLLocationCoordinate2D(latitude: p.latitude + voor * cos(hoek), longitude: p.longitude + voor * sin(hoek) / cos(p.latitude * .pi / 180))
        UIView.animate(withDuration: 1, delay: 0, options: [.curveLinear, .beginFromCurrentState, .allowUserInteraction]) { [self] in
            auto.coordinate = p
            if los { autoBeeld.transform = CGAffineTransform(rotationAngle: (k - kaart.camera.heading) * .pi / 180) }
            else {
                autoBeeld.transform = i.noordBoven ? CGAffineTransform(rotationAngle: hoek) : .identity
                kaart.camera = MKMapCamera(lookingAtCenter: mid, fromDistance: afstand, pitch: i.schuin ? 62 : 0, heading: i.noordBoven ? 0 : k)
            }
        }
    }
    /// Autoscherm zonder route: de buurt waar je bent, of heel Nederland als we dat nog niet weten.
    private func rust() {
        if versie != -2 { versie = -2; stijl = ""; kaart.removeOverlays(kaart.overlays); kaart.removeAnnotations(kaart.annotations.filter { ($0 as? Punt)?.soort != "auto" }) }
        overzichtGezet = false
        guard let p = Staat.shared.locatie.plek?.coordinate ?? rit.plek else {
            kaart.camera = MKMapCamera(lookingAtCenter: .init(latitude: 52.15, longitude: 5.4), fromDistance: 420_000, pitch: 0, heading: 0); return
        }
        if auto.title == nil { auto.title = tr("Jij"); kaart.addAnnotation(auto) }
        auto.coordinate = p; autoBeeld.transform = .identity
        kaart.camera = MKMapCamera(lookingAtCenter: p, fromDistance: 1500, pitch: NaviInstellingen.shared.schuin ? 50 : 0, heading: 0)
    }
    /// Meerijden: geen route, wel alles wat er om je heen speelt.
    private func rijMee(_ st: String) {
        let m = Meerijden.shared
        if meeVersie != m.versie || stijl != st {
            meeVersie = m.versie; stijl = st; versie = -1
            kaart.removeOverlays(kaart.overlays); kaart.removeAnnotations(kaart.annotations.filter { ($0 as? Punt)?.soort != "auto" })
            for x in m.rond where NaviInstellingen.shared.toont(x) { punt(x.soort, NaviTekst.melding(x), .init(latitude: x.lat, longitude: x.lon)) }
        }
        guard let p = m.plek else { return }
        if auto.title == nil { auto.title = tr("Jij"); auto.coordinate = p; kaart.addAnnotation(auto) }
        volg(p, koers: m.koers, ver: m.snelheid > 85 ? 1500 : 1000)
    }
    /// Je bent er: jij en de finishvlag samen in beeld, boven het paneel.
    private func toonAankomst(_ p: CLLocationCoordinate2D) {
        guard !overzichtGezet, bounds.width > 0 else { return }; overzichtGezet = true
        auto.coordinate = p
        let punten = [p] + (rit.doel.map { [$0.punt] } ?? [])
        var vak = punten.reduce(MKMapRect.null) { $0.union(MKMapRect(origin: MKMapPoint($1), size: MKMapSize())) }
        let ruim = 120 * MKMapPointsPerMeterAtLatitude(p.latitude); vak = vak.insetBy(dx: -ruim, dy: -ruim)
        let c = MKMapCamera(); c.heading = 0; c.pitch = 0; c.centerCoordinate = p; c.centerCoordinateDistance = 900; kaart.camera = c
        var r = rand; r.top = max(r.top, 110); kaart.setVisibleMapRect(vak, edgePadding: r, animated: false)
        autoBeeld.transform = CGAffineTransform(rotationAngle: rit.koers * .pi / 180)
    }
    private func toonAlles() {
        guard !overzichtGezet, bounds.width > 0, let s = rit.spoor else { return }; overzichtGezet = true
        let l = rit.fase == .rijden ? s.stuk(rit.op, s.lengte) : s.punten; guard l.count > 1 else { return }
        let c = MKMapCamera(); c.heading = 0; c.pitch = 0; c.centerCoordinate = l[l.count / 2]; c.centerCoordinateDistance = 20_000; kaart.camera = c
        kaart.setVisibleMapRect(MKPolyline(coordinates: l, count: l.count).boundingMapRect, edgePadding: rand, animated: false)
    }

    private func lijn(_ p: [CLLocationCoordinate2D], _ soort: String) { guard p.count > 1 else { return }; let l = Lijn(coordinates: p, count: p.count); l.soort = soort; kaart.addOverlay(l, level: .aboveRoads) }
    @discardableResult private func punt(_ soort: String, _ titel: String, _ c: CLLocationCoordinate2D, nummer: Int = 0) -> Punt { let a = Punt(); a.soort = soort; a.nummer = nummer; a.title = titel; a.coordinate = c; kaart.addAnnotation(a); return a }
    private func teken() {
        kaart.removeOverlays(kaart.overlays); kaart.removeAnnotations(kaart.annotations.filter { ($0 as? Punt)?.soort != "auto" })
        guard let s = rit.spoor, let r = rit.route else { return }
        if rit.fase == .kiezen { for (i, x) in rit.routes.enumerated() where i != rit.keuze { lijn(Spoor.uit(x.lijn), "anders") } }
        lijn(s.punten, "rand"); lijn(s.punten, "route")
        for x in r.verkeer {
            if x.soort == "file", let l = x.lengte { lijn(s.stuk(Double(x.op), Double(x.op + l)), (x.kmu ?? 40) < 25 ? "stil" : "langzaam") }
            guard x.soort != "snelheid", NaviInstellingen.shared.toont(x) else { continue }
            punt(x.soort, NaviTekst.melding(x), x.soort == "file" ? s.plek(Double(x.op)) : .init(latitude: x.lat, longitude: x.lon))
        }
        if NaviInstellingen.shared.flits, rit.vervoer == .auto {
            for x in r.flits where NaviInstellingen.shared.anderen || x.stemId == nil {
                if x.soort == "traject", let l = x.lengte { lijn(s.stuk(Double(x.op), Double(x.op + l)), "traject") }
                punt(x.soort, NaviTekst.standaard(x.soort), s.plek(Double(x.op)))
            }
        }
        var n = 0
        for x in rit.halten { n += 1; punt("stop", x.plek.naam, x.plek.punt, nummer: n) }
        if let d = rit.doel { punt("finish", d.naam, d.punt) }
        lichten = []
    }
    /// Klein lichtje bij de eerstvolgende twee kruispunten.
    private func tekenLichten() {
        kaart.removeAnnotations(kaart.annotations.filter { ($0 as? Punt)?.soort == "licht" })
        guard rit.fase == .rijden, let s = rit.spoor else { return }
        for m in lichten { punt("licht", tr("Verkeerslichten"), s.plek(m)) }
    }
    private func tekenBocht() {
        kaart.removeOverlays(kaart.overlays.filter { ($0 as? Lijn)?.soort == "bocht" })
        guard let s = rit.spoor, let h = rit.huidig, !["aankomst", "stop"].contains(h.soort), s.stapOp.indices.contains(rit.stap) else { return }
        let m = s.stapOp[rit.stap]; lijn(s.stuk(max(0, m - 45), min(s.lengte, m + 45)), "bocht")
    }

    func mapView(_ v: MKMapView, rendererFor o: MKOverlay) -> MKOverlayRenderer {
        guard let l = o as? Lijn else { return MKOverlayRenderer(overlay: o) }
        let r = MKPolylineRenderer(polyline: l); r.lineCap = .round; r.lineJoin = .round
        let donker = traitCollection.userInterfaceStyle == .dark
        switch l.soort {
        case "rand": r.strokeColor = donker ? UIColor(Theme.inkt) : .white; r.lineWidth = 17
        case "anders": r.strokeColor = UIColor(Theme.vrijKlein).withAlphaComponent(0.35); r.lineWidth = 8
        case "langzaam": r.strokeColor = UIColor(Theme.oranje); r.lineWidth = 11
        case "stil": r.strokeColor = UIColor(red: 0.76, green: 0.15, blue: 0.11, alpha: 1); r.lineWidth = 11
        case "bocht": r.strokeColor = donker ? UIColor(Theme.paars) : UIColor(Theme.limoen); r.lineWidth = 6
        case "traject": r.strokeColor = donker ? UIColor(Theme.inkt) : .white; r.lineWidth = 4; r.lineDashPattern = [2, 12]
        default: r.strokeColor = donker ? UIColor(Theme.limoen) : UIColor(Theme.paars); r.lineWidth = 11
        }
        return r
    }
    func mapView(_ v: MKMapView, viewFor a: MKAnnotation) -> MKAnnotationView? {
        guard let p = a as? Punt else { return nil }
        if p.soort == "auto" { let x = MKAnnotationView(annotation: a, reuseIdentifier: nil); let maat: CGFloat = opAutoscherm ? 34 : 64; x.frame = CGRect(x: 0, y: 0, width: maat, height: maat); autoBeeld.transform = .identity; autoBeeld.frame = x.bounds; x.addSubview(autoBeeld); x.displayPriority = .required; x.zPriority = .max; return x }
        func eigen(_ i: UIImage, _ voor: MKFeatureDisplayPriority = .required) -> MKAnnotationView { let x = MKAnnotationView(annotation: a, reuseIdentifier: nil); x.image = i; x.displayPriority = voor; x.canShowCallout = true; return x }
        switch p.soort {
        case "finish":
            let m = opAutoscherm ? CGSize(width: 38, height: 41) : CGSize(width: 58, height: 62), x = eigen(RitTekening.beeld(m) { RitTekening.vlag($0) }); x.zPriority = .defaultSelected
            x.centerOffset = CGPoint(x: m.width * 0.34, y: -m.height * 0.45); return x        // de voet van de stok staat op de bestemming
        case "stop": return eigen(RitTekening.stop(p.nummer))
        case "licht": return eigen(RitTekening.licht, .defaultHigh)
        default: break
        }
        let x = MKAnnotationView(annotation: a, reuseIdentifier: nil); let b = UIImageView(image: UIImage(named: "verkeer_" + p.soort)); b.frame = CGRect(x: 0, y: 0, width: 38, height: 38); x.frame = b.bounds; x.addSubview(b); x.displayPriority = p.soort == "werk" ? .defaultLow : .defaultHigh; x.canShowCallout = true; return x
    }
}

/// Het icoon dat jou voorstelt; welk dat is kies je bij Instellingen > Navigatie.
private final class AutoBeeld: UIView {
    var icoon = RitIcoon.pijl { didSet { setNeedsDisplay() } }
    override init(frame: CGRect) { super.init(frame: frame); backgroundColor = .clear; isUserInteractionEnabled = false; layer.shadowOpacity = 0.35; layer.shadowRadius = 5; layer.shadowOffset = CGSize(width: 0, height: 4) }
    required init?(coder: NSCoder) { nil }
    override func draw(_ r: CGRect) { RitTekening.icoon(icoon, r) }
}

struct RitKaart: UIViewRepresentable {
    let rand: EdgeInsets
    @Binding var los: Bool
    let terug: Int
    final class Coordinator { var terug = 0 }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> RitKaartView { let v = RitKaartView(); v.losGemaakt = { l in Task { @MainActor in los = l } }; return v }
    func updateUIView(_ v: RitKaartView, context: Context) {
        v.rand = UIEdgeInsets(top: rand.top, left: rand.leading, bottom: rand.bottom, right: rand.trailing)
        if context.coordinator.terug != terug { context.coordinator.terug = terug; v.terug() }
    }
    static func dismantleUIView(_ v: RitKaartView, coordinator: Coordinator) { v.removeFromSuperview() }
}

/// Pijl voor een afslag of rijstrook.
struct Pijl: Shape {
    let soort: String
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height), spiegel = soort.contains("links")
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + ((spiegel ? 1 - x : x) - 0.5) * s, y: r.midY + (y - 0.5) * s) }
        return Path { w in
            switch soort {
            case "licht_rechts", "licht_links":
                w.move(to: p(0.34, 0.9)); w.addLine(to: p(0.34, 0.58)); w.addLine(to: p(0.72, 0.2)); w.move(to: p(0.4, 0.17)); w.addLine(to: p(0.75, 0.17)); w.addLine(to: p(0.75, 0.52))
            case "rechts", "links":
                w.move(to: p(0.24, 0.9)); w.addLine(to: p(0.24, 0.52)); w.addQuadCurve(to: p(0.38, 0.38), control: p(0.24, 0.38)); w.addLine(to: p(0.82, 0.38)); w.move(to: p(0.6, 0.14)); w.addLine(to: p(0.84, 0.38)); w.addLine(to: p(0.6, 0.62))
            case "scherp_rechts", "scherp_links":
                w.move(to: p(0.28, 0.9)); w.addLine(to: p(0.28, 0.22)); w.addLine(to: p(0.72, 0.72)); w.move(to: p(0.74, 0.4)); w.addLine(to: p(0.74, 0.75)); w.addLine(to: p(0.39, 0.75))
            case "keer":
                w.move(to: p(0.74, 0.9)); w.addLine(to: p(0.74, 0.38)); w.addArc(center: p(0.52, 0.38), radius: 0.22 * s, startAngle: .zero, endAngle: .degrees(180), clockwise: true); w.addLine(to: p(0.3, 0.68)); w.move(to: p(0.12, 0.5)); w.addLine(to: p(0.3, 0.7)); w.addLine(to: p(0.48, 0.5))
            default:
                w.move(to: p(0.5, 0.9)); w.addLine(to: p(0.5, 0.14)); w.move(to: p(0.22, 0.42)); w.addLine(to: p(0.5, 0.13)); w.addLine(to: p(0.78, 0.42))
            }
        }
    }
}
/// Rotonde van bovenaf, met de afslag die je neemt. Rechtsom binnenkomen, tegen de klok in rijden.
struct RotondePijl: Shape {
    let pijl: String
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height), m = CGPoint(x: r.midX, y: r.midY - 0.04 * s), q = 0.21 * s
        let hoek: Double = ["rechts": 0, "licht_rechts": -45, "scherp_rechts": 40, "recht": -90, "licht_links": -135, "links": -180, "scherp_links": -220, "keer": -255][pijl] ?? -90
        let e = hoek * .pi / 180
        func op(_ f: CGFloat, _ h: Double) -> CGPoint { CGPoint(x: m.x + f * CGFloat(cos(h)), y: m.y + f * CGFloat(sin(h))) }
        return Path { w in
            w.move(to: CGPoint(x: m.x, y: r.midY + 0.46 * s)); w.addLine(to: CGPoint(x: m.x, y: m.y + q))
            w.addArc(center: m, radius: q, startAngle: .degrees(90), endAngle: .degrees(hoek), clockwise: true)
            let t = op(0.46 * s, e); w.addLine(to: t)
            w.move(to: CGPoint(x: t.x + 0.17 * s * CGFloat(cos(e + 2.4)), y: t.y + 0.17 * s * CGFloat(sin(e + 2.4)))); w.addLine(to: t); w.addLine(to: CGPoint(x: t.x + 0.17 * s * CGFloat(cos(e - 2.4)), y: t.y + 0.17 * s * CGFloat(sin(e - 2.4))))
        }
    }
}
struct StapPijl: View {
    let stap: NaviStap; var maat: CGFloat = 60; var kleur = Color.white; var accent = Theme.limoen
    var body: some View {
        let dik = StrokeStyle(lineWidth: maat * 0.115, lineCap: .round, lineJoin: .round)
        ZStack {
            switch stap.soort {
            case "rotonde":
                Circle().stroke(kleur.opacity(0.35), lineWidth: maat * 0.115).frame(width: maat * 0.42, height: maat * 0.42).offset(y: -maat * 0.04)
                RotondePijl(pijl: stap.pijl).stroke(accent, style: dik)
            case "aankomst", "stop": Image(systemName: stap.soort == "stop" ? "mappin.circle.fill" : "flag.checkered").font(.system(size: maat * 0.58, weight: .semibold)).foregroundStyle(accent)
            case "afrit":
                Capsule().fill(kleur.opacity(0.4)).frame(width: maat * 0.115, height: maat * 0.78).offset(x: maat * (stap.pijl.contains("links") ? 0.16 : -0.16))
                Pijl(soort: stap.pijl).stroke(accent, style: dik)
            default: Pijl(soort: stap.pijl).stroke(kleur, style: dik)
            }
        }.frame(width: maat, height: maat).accessibilityHidden(true)
    }
}
struct StrokenBalk: View {
    let stroken: [NaviStrook]; var hoogte: CGFloat = 50
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(stroken.enumerated()), id: \.offset) { _, l in
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(l.g ? Theme.limoen : .white.opacity(0.14))
                    ForEach(l.p, id: \.self) { x in
                        let deze = l.g && (l.k ?? l.p.first) == x
                        Pijl(soort: x).stroke(l.g ? Theme.inkt.opacity(deze || l.p.count == 1 ? 1 : 0.28) : .white.opacity(0.7), style: StrokeStyle(lineWidth: hoogte * 0.075, lineCap: .round, lineJoin: .round)).frame(width: hoogte * 0.62, height: hoogte * 0.62)
                    }
                }.frame(maxWidth: 96).frame(height: hoogte)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(NaviTekst.stroken(stroken) ?? tr("Alle rijstroken goed"))
    }
}
struct KruisBalk: View {
    let stroken: [String]; var hoogte: CGFloat = 50
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(stroken.enumerated()), id: \.offset) { _, l in
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(l == "x" ? Color(vast: 0xFFE1DD) : Theme.limoen)
                    if l == "x" { Image(systemName: "xmark").font(.system(size: hoogte * 0.42, weight: .heavy)).foregroundStyle(Color(vast: 0xC3261C)) }
                    else if !l.isEmpty { Text(l).font(.system(size: hoogte * 0.42, weight: .bold)).foregroundStyle(Theme.inkt) }
                    else { Pijl(soort: "recht").stroke(Theme.inkt, style: StrokeStyle(lineWidth: hoogte * 0.075, lineCap: .round, lineJoin: .round)).frame(width: hoogte * 0.6, height: hoogte * 0.6) }
                }.frame(maxWidth: 96).frame(height: hoogte)
            }
        }.accessibilityHidden(true)
    }
}
