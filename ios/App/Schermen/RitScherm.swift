import MapKit
import SwiftUI

/// Navigeren in Routevrij: route kiezen, rijden, aankomen.
struct RitScherm: View {
    @Environment(\.horizontalSizeClass) private var breedte
    @State private var los = false
    @State private var terug = 0
    @State private var blad: Blad?
    @State private var wanneer = Wanneer.nu
    @State private var tijdstip = Date.now
    @State private var hoogte: CGFloat = 800
    @State private var bewaren = false
    @State private var naam = ""
    enum Blad: Identifiable { case menu, waar, melden, stops, vertrek, voorkeuren, garages; var id: Self { self } }
    @State private var boven: CGFloat = 200
    @State private var onder: CGFloat = 200
    @State private var keuzehoogte: CGFloat = 300
    private let rit = Rit.shared

    var body: some View {
        ZStack {
            RitKaart(rand: EdgeInsets(top: breed ? 60 : rit.fase == .rijden ? boven + 90 : 40, leading: breed ? 460 : 44, bottom: breed ? 60 : onder + 30, trailing: 44), los: $los, terug: terug).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Group { if rit.fase == .rijden { if rit.gepauzeerd { pauze } else { kop } } }.meet { boven = $0 }
                Spacer(minLength: 0)
                BerichtBalk().frame(maxWidth: .infinity)
                if rit.fase == .rijden, !rit.gepauzeerd { rijknoppen }
                onderkant.meet { onder = $0 }
            }
            .frame(maxWidth: breed ? 420 : .infinity).frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, breed ? 20 : 0).padding(.bottom, breed ? 12 : 0)
        }
        .meet { hoogte = $0 }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(.spring(duration: 0.4), value: Melder.shared.vraag).animation(.spring(duration: 0.4), value: rit.gepauzeerd).animation(.spring(duration: 0.4), value: rit.flits?.id).animation(.spring(duration: 0.4), value: rit.tekstbord?.id).animation(.spring(duration: 0.4), value: rit.traject?.id)
        .sensoryFeedback(.warning, trigger: rit.flits?.id).sensoryFeedback(.success, trigger: rit.fase) { _, n in n == .er }
        .animation(.spring(duration: 0.4), value: rit.fase).animation(.spring(duration: 0.4), value: rit.voorstel?.id).animation(.easeInOut(duration: 0.25), value: rit.stap)
        .sensoryFeedback(.selection, trigger: rit.stap).sensoryFeedback(.warning, trigger: rit.voorstel?.id)
        .persistentSystemOverlays(.hidden)
        .sheet(item: $blad, content: venster)
        .onChange(of: NaviInstellingen.shared.routeSleutel) { rit.vernieuw() }
        .onChange(of: NaviInstellingen.shared.flits) { rit.vernieuw() }
        .alert(tr("Route opslaan"), isPresented: $bewaren) {
            TextField(tr("Naam"), text: $naam)
            Button(tr("Bewaar")) { let n = naam.trimmingCharacters(in: .whitespaces); if let d = rit.doel { Plaatsen.shared.routes.insert(BewaardeRoute(naam: n.isEmpty ? d.naam : n, doel: d, stops: rit.halten.map(\.plek), vervoer: rit.vervoer), at: 0); Melder.shared.toon(tr("Route opgeslagen")) } }
            Button(tr("Annuleren"), role: .cancel) {}
        } message: { Text(verbatim: rit.doel?.naam ?? "") }
        #if DEBUG
        .task { if let b = DemoRit.blad { try? await Task.sleep(for: .seconds(2)); blad = b } }
        #endif
    }
    private var breed: Bool { breedte == .regular }

    @ViewBuilder private func venster(_ b: Blad) -> some View {
        switch b {
        case .waar: WaarBenIk().presentationDetents([.large]).presentationCornerRadius(32)
        case .menu: RitMenu().presentationDetents([.medium, .large]).presentationCornerRadius(32)
        case .melden: MeldScherm().presentationDetents([.large]).presentationCornerRadius(32)
        case .stops: Stops()
        case .vertrek: VertrekScherm(wanneer: $wanneer, tijd: $tijdstip, duur: rit.route?.totaal ?? 0).presentationDetents([.medium, .large]).presentationCornerRadius(32)
        case .voorkeuren: NavigationStack { NaviInstellingenScherm(sluitbaar: true) }
        case .garages: Garages()
        }
    }

    // MARK: Boven

    private var pauze: some View {
        regel { HStack(spacing: 16) { Image(systemName: "pause.fill").font(.system(size: 28, weight: .bold)).foregroundStyle(Theme.inkt).frame(width: 60, height: 60).background(Theme.limoen, in: RoundedRectangle(cornerRadius: 20, style: .continuous)); VStack(alignment: .leading, spacing: 2) { Text(tr("Gepauzeerd")).font(.groot(30, .largeTitle)); if let d = rit.doel { Text(verbatim: d.naam).font(.headline).lineLimit(2) } } } }.accessibilityElement(children: .combine).padding(.horizontal, breed ? 0 : 12)
    }

    @ViewBuilder private var kop: some View {
        let kruis = rit.straks.flatMap { $0.soort == "kruis" && Double($0.op) - rit.op < min(1500, rit.totStap) ? $0 : nil }
        VStack(alignment: .leading, spacing: 8) {
            if rit.zoekt { regel { HStack(spacing: 14) { ProgressView().tint(.white); Text(tr("Nieuwe route zoeken")).font(.title3.weight(.semibold)) }.frame(maxWidth: .infinity, alignment: .leading) } }
            else if let k = kruis, let l = k.stroken {
                regel {
                    HStack(spacing: 16) {
                        Image("verkeer_kruis").resizable().frame(width: 60, height: 60)
                        VStack(alignment: .leading, spacing: 4) { Text(NaviTekst.afstand(Double(k.op) - rit.op)).font(.groot(38, .largeTitle)); Text(NaviTekst.kruis(l)).font(.title3.weight(.semibold)) }
                    }
                    KruisBalk(stroken: l)
                }
            } else if let s = rit.huidig {
                regel {
                    HStack(spacing: 16) {
                        StapPijl(stap: s)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(NaviTekst.afstand(rit.totStap)).font(.groot(38, .largeTitle)).contentTransition(.numericText())
                            Text(rit.totStap > 4000 && s.soort != "aankomst" ? tr("Blijf op deze weg") : s.kop).font(.title3.weight(.semibold))
                            if !s.sub.isEmpty || s.bord != nil { HStack(spacing: 6) { if let b = s.bord { Schild(weg: b) } else if !s.weg.isEmpty, s.weg != s.sub { Schild(weg: s.weg) }; Text(s.sub).font(.headline).lineLimit(2) } }
                        }
                        Spacer(minLength: 0)
                    }
                    if let l = s.stroken, rit.totStap < 2500 { StrokenBalk(stroken: l) }
                }
                .accessibilityElement(children: .combine)
            }
            if let t = rit.traject { TrajectBalk(t: t, snelheid: rit.snelheid) }
            else if let f = rit.flits { FlitsKaart(soort: f.soort, limiet: f.limiet, over: Double(f.op) - rit.op) }
            if let b = rit.tekstbord, rit.flits == nil, kruis == nil { BordKaart(bord: b, over: Double(b.op) - rit.op, mijn: rit.route?.rij(b, spoor: rit.spoor)).transition(.move(edge: .top).combined(with: .opacity)) }
            HStack(spacing: 8) {
                if let d = rit.daarna, rit.totStap < 600, d.m >= 0, let h = rit.huidig, h.m < 400, d.soort != "aankomst" { hap { Text(tr("Daarna")).foregroundStyle(Theme.grijs); StapPijl(stap: d, maat: 24, kleur: Theme.tekst, accent: Theme.accent); Text(d.kop).lineLimit(1) } }
                if let x = rit.straks, kruis == nil, rit.flits == nil || rit.traject != nil { hap { Image("verkeer_" + x.soort).resizable().frame(width: 30, height: 30); Text(Double(x.op) > rit.op ? tr("%1, over %2", NaviTekst.melding(x), NaviTekst.afstand(Double(x.op) - rit.op)) : NaviTekst.melding(x)).lineLimit(2) } }
            }
        }
        .padding(.horizontal, breed ? 0 : 12)
    }
    private func regel(@ViewBuilder _ v: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14, content: v).foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(vast: 0x44209A), in: RoundedRectangle(cornerRadius: 30, style: .continuous)).shadow(color: .black.opacity(0.22), radius: 16, y: 8)
    }
    private func hap(@ViewBuilder _ v: () -> some View) -> some View { HStack(spacing: 8, content: v).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.tekst).padding(.horizontal, 12).padding(.vertical, 8).background(Theme.vlak, in: Capsule()).shadow(color: .black.opacity(0.12), radius: 8, y: 3) }
    private var rijknoppen: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                if NaviInstellingen.shared.palen, let p = rit.hecto { PaalKnop(paal: p) { blad = .waar } }
                Snelheid(kmu: rit.snelheid, limiet: rit.limiet)
            }
            Spacer()
            VStack(spacing: 12) {
                KaartKnop(keuze: Binding(get: { NaviInstellingen.shared.kaart }, set: { NaviInstellingen.shared.kaart = $0 }))
                RondeKnop(icoon: rit.stil ? "speaker.slash.fill" : "speaker.wave.2.fill", uitleg: rit.stil ? tr("Stem aan") : tr("Stem uit")) { rit.stil.toggle() }
                if los || rit.overzicht { RondeKnop(icoon: "location.north.fill", uitleg: tr("Terug naar de rit"), actief: true) { terug += 1 } }
                else { RondeKnop(icoon: "map", uitleg: tr("Hele route")) { rit.overzicht = true } }
                if rit.vervoer != .lopen { MeldKnop { blad = .melden } }
            }
        }.padding(.horizontal, breed ? 0 : 16)
    }

    // MARK: Onder

    @ViewBuilder private var onderkant: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch rit.fase {
            case .zoeken: HStack(spacing: 14) { ProgressView(); Text(tr("Route zoeken")).font(.headline); Spacer(); sluit }
            case .fout(let t): Text(t).font(.headline); HStack { if rit.doel != nil { Button(tr("Opnieuw")) { rit.opnieuw() }.buttonStyle(Knop()) }; Button(tr("Sluit")) { rit.stop() }.buttonStyle(Knop(stil: true)) }
            case .kiezen:
                // zo hoog als nodig: drie routes passen ook met langere Duitse en Franse namen, en er blijft kaart over; de startknop staat altijd in beeld
                ScrollView { VStack(alignment: .leading, spacing: 14) { kiezen }.meet { keuzehoogte = $0 } }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).frame(height: min(keuzehoogte, breed ? 560 : max(250, hoogte - 280)))
                Button(tr("Start navigatie")) { rit.start() }.buttonStyle(Knop()).disabled(rit.zoekt)
            case .rijden: if rit.gepauzeerd { gepauzeerd } else if let q = Melder.shared.vraag { VraagKaart(vraag: q) } else if let v = rit.voorstel { voorstel(v) } else { voet }
            case .er: Aankomst { blad = .garages }
            case .uit: EmptyView()
            }
        }
        .foregroundStyle(Theme.tekst).padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { UnevenRoundedRectangle(topLeadingRadius: 32, bottomLeadingRadius: breed ? 32 : 0, bottomTrailingRadius: breed ? 32 : 0, topTrailingRadius: 32, style: .continuous).fill(Theme.vlak).ignoresSafeArea(edges: breed ? [] : .bottom).shadow(color: .black.opacity(0.14), radius: 18, y: -4) }
    }
    private var sluit: some View { Button { rit.stop() } label: { Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44).background(Theme.grond, in: Circle()) }.buttonStyle(.plain).accessibilityLabel(tr("Sluit")) }

    @ViewBuilder private var kiezen: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) { Text(tr("Naar %1", rit.doel?.naam ?? "")).font(.groot(26, .title2)) }
            Spacer(); sluit
        }
        VervoerKeuze(keuze: Binding(get: { rit.vervoer }, set: { rit.kies($0) }), vlak: Theme.grond)
        wensen
        if rit.zoekt { HStack(spacing: 10) { ProgressView(); Text(tr("Nieuwe route zoeken")).font(.subheadline.weight(.semibold)) }.padding(.vertical, 6) }
        ForEach(Array(rit.routes.enumerated()), id: \.offset) { i, r in
            let aan = rit.keuze == i
            Button { rit.keuze = i } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) { Text(r.via.isEmpty ? tr("Route %1", i + 1) : tr("Via %1", r.via)).font(.headline).multilineTextAlignment(.leading); Text(onderschrift(r, eerste: i == 0)).font(.subheadline).foregroundStyle(aan ? Theme.vrijKlein : Theme.grijs).multilineTextAlignment(.leading) }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) { Text(NaviScherm.duur(r.totaal)).font(.groot(23, .title3)).foregroundStyle(aan ? Theme.vrijTekst : Theme.tekst); Text(NaviTekst.afstand(Double(r.m))).font(.subheadline).foregroundStyle(aan ? Theme.vrijKlein : Theme.grijs) }
                }.padding(14).background(aan ? Theme.vrijVlak : Theme.grond, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }.buttonStyle(.plain).accessibilityAddTraits(aan ? .isSelected : [])
        }
        ForEach(waarschuwing, id: \.self) { Text($0).font(.subheadline).foregroundStyle(Theme.bezetTekst) }
        if let t = zonderVerkeer { Text(t).font(.footnote).foregroundStyle(Theme.grijs) }
    }
    /// Stops, vertrektijd, voorkeuren en bewaren.
    private var wensen: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                wens(rit.halten.isEmpty ? tr("Stop toevoegen") : rit.halten.count == 1 ? tr("1 stop") : tr("%1 stops", rit.halten.count), "mappin.and.ellipse", aan: !rit.halten.isEmpty) { blad = .stops }
                wens(vertrektekst, "clock", aan: wanneer != .nu) { blad = .vertrek }
                wens(tr("Voorkeuren"), "slider.horizontal.3", aan: !NaviInstellingen.shared.routeSleutel.isEmpty) { blad = .voorkeuren }
                if rit.vervoer == .auto { wens(tr("Parkeergarages"), "parkingsign.circle", aan: false) { blad = .garages } }
                wens(tr("Route opslaan"), "bookmark", aan: false) { naam = rit.doel?.naam ?? ""; bewaren = true }
            }.padding(.horizontal, 18)
        }.scrollIndicators(.hidden).padding(.horizontal, -18)
    }
    private func wens(_ t: String, _ icoon: String, aan: Bool, _ klik: @escaping () -> Void) -> some View {
        Button(action: klik) { Label(t, systemImage: icoon).font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 14).frame(minHeight: 44).foregroundStyle(aan ? Theme.vrijTekst : Theme.tekst).background(aan ? Theme.vrijVlak : Theme.grond, in: Capsule()).contentShape(Capsule()) }.buttonStyle(.plain)
    }
    private var vertrektekst: String {
        let d = wanneer == .aankomst ? tijdstip.addingTimeInterval(-Double(rit.route?.totaal ?? 0)) : tijdstip
        return wanneer == .nu ? tr("Nu vertrekken") : tr("Vertrek om %1", Vertrek.tijd(d))
    }
    /// Zegt eerlijk wanneer een voorkeur niet lukt.
    private var waarschuwing: [String] {
        guard let r = rit.route, rit.vervoer == .auto else { return [] }
        let i = NaviInstellingen.shared
        var u: [String] = []
        if i.geenTol, r.tol { u.append(tr("Zonder tol lukt niet helemaal.")) }
        if i.geenVeer, r.veer { u.append(tr("Zonder veerpont lukt niet helemaal.")) }
        if i.geenSnelweg, r.snelweg, r.kenmerk != "zonder snelweg" { u.append(tr("Zonder snelweg lukt niet helemaal.")) }
        if r.landen.contains("CH") { u.append(tr("Je route gaat door Zwitserland. Daar mag een app die voor flitsers kan waarschuwen niet op je telefoon staan, ook niet als dat uit staat. Verwijder Routevrij voor de grens.")) }
        return u
    }
    private func onderschrift(_ r: NaviRoute, eerste: Bool) -> String {
        let file = r.verkeer.filter { $0.soort == "file" }.count, ong = r.verkeer.contains { $0.soort == "ongeval" }, dicht = r.verkeer.contains { $0.soort == "dicht" }
        var d: [String] = eerste ? [tr("snelste")] : []
        if !r.kenmerk.isEmpty { d.append(tr(r.kenmerk)) }
        if r.tol { d.append(tr("bevat tol")) }
        if r.veer { d.append(tr("met veerpont")) }
        if dicht { d.append(tr("weg afgesloten")) }
        if r.vertraging >= 60 { d.append(tr("%1 min file", r.vertraging / 60)) } else if file == 0, rit.vervoer == .auto { d.append(tr("geen files")) }
        if ong { d.append(tr("ongeval")) }
        let t = d.joined(separator: ", "); return t.prefix(1).uppercased() + t.dropFirst()
    }
    private var zonderVerkeer: String? {
        guard let r = rit.route else { return nil }
        guard rit.vervoer == .auto else { return nil }
        if r.landen.contains("BE"), rit.verkeerIn.contains("BE"), Set(r.landen).isSubset(of: Set(rit.verkeerIn)) { return tr("In België hebben we alleen verkeer voor Vlaanderen.") }
        let l = r.landen.filter { !rit.verkeerIn.contains($0) }.map(AdresVelden.naam)
        return l.isEmpty ? nil : tr("Live files en ongevallen hebben we niet voor %1.", l.formatted(.list(type: .and).locale(Taal.locale)))
    }
    private var voet: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 2) { Text(rit.aankomst, format: .dateTime.hour().minute()).font(.groot(30, .title)).contentTransition(.numericText()); Text("\(NaviScherm.duur(rit.restSeconden)), \(NaviTekst.afstand(rit.restMeters))").font(.callout.weight(.semibold)).foregroundStyle(Theme.grijs) }
                Spacer()
                Button { blad = .menu } label: { Image(systemName: "ellipsis").font(.title3.bold()).foregroundStyle(Theme.tekst).frame(width: 56, height: 54).background(Theme.grond, in: RoundedRectangle(cornerRadius: 18, style: .continuous)) }.buttonStyle(.plain).accessibilityLabel(tr("Menu van de rit"))
                Button(tr("Stop")) { rit.stop() }.lineLimit(1).font(.headline).foregroundStyle(Theme.bezetTekst).padding(.horizontal, 22).frame(minHeight: 54).background(Theme.bezetVlak, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).buttonStyle(.plain)
            }.accessibilityElement(children: .contain)
            if let h = rit.bij { rij("mappin.circle.fill", tr("Je bent bij je tussenstop, %1.", h.plek.naam)) }
            else if let h = rit.halten.first { rij("mappin.circle.fill", tr("Eerst langs %1", h.plek.naam)) }
        }
    }
    private func rij(_ icoon: String, _ t: String) -> some View { HStack(spacing: 9) { Image(systemName: icoon); Text(t).lineLimit(2); Spacer(minLength: 0) }.font(.callout.weight(.bold)).foregroundStyle(Theme.vrijTekst).padding(.horizontal, 14).padding(.vertical, 11).background(Theme.vrijVlak, in: RoundedRectangle(cornerRadius: 16, style: .continuous)) }
    @ViewBuilder private func voorstel(_ v: Rit.Voorstel) -> some View {
        VStack(alignment: .leading, spacing: 4) { Text(v.kop).font(.groot(26, .title2)); Text(v.tekst).foregroundStyle(Theme.grijs) }.accessibilityElement(children: .combine)
        Button { rit.neemVoorstel() } label: {
            HStack(spacing: 10) { Text(v.ja); if let t = v.tot { TimelineView(.periodic(from: .now, by: 1)) { x in Text("\(max(0, Int(t.timeIntervalSince(x.date).rounded())))").monospacedDigit().opacity(0.75) } } }
        }.buttonStyle(Knop())
        Button(v.nee) { rit.wijsAf() }.buttonStyle(Knop(stil: true))
    }
    private var gepauzeerd: some View { HStack(spacing: 12) { Button { rit.hervat() } label: { Label(tr("Hervatten"), systemImage: "play.fill") }.buttonStyle(Knop()); Button(tr("Stop")) { rit.stop() }.buttonStyle(Knop(stil: true)) } }
}
enum NaviScherm { static func duur(_ s: Int) -> String { ritDuur(s) } }

struct Schild: View {
    let weg: String
    var body: some View {
        let k = weg.uppercased()
        Text(weg).font(.subheadline.weight(.bold)).foregroundStyle(k.hasPrefix("N") ? .black : .white).padding(.horizontal, 7).padding(.vertical, 2)
            .background(k.hasPrefix("E") ? Color(vast: 0x1E7A46) : k.hasPrefix("N") ? Color(vast: 0xFFD43B) : Color(vast: 0xC8202B), in: RoundedRectangle(cornerRadius: 6, style: .continuous)).fixedSize()
    }
}
private extension View { func meet(_ f: @escaping (CGFloat) -> Void) -> some View { background(GeometryReader { g in Color.clear.onAppear { f(g.size.height) }.onChange(of: g.size.height) { _, h in f(h) } }) } }
