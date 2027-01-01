import MapKit
import SwiftUI

/// Kies waar je heen wilt: zoeken, thuis, werk, favorieten en eerdere bestemmingen. Ook voor een tussenstop en om Thuis en Werk in te stellen.
struct Bestemming: View {
    enum Soort { case rijden, stop, thuis, werk }
    var soort = Soort.rijden
    /// Eigen venster met een sluitknop, of een scherm binnen een ander venster.
    var los = true
    @Environment(\.dismiss) private var dicht
    @Environment(Staat.self) private var staat
    @State private var tekst = ""
    @State private var l: [MKMapItem]?
    @State private var bezig = false
    @State private var palen: [HectoPaal] = []
    @State private var vervoer = Vervoer.auto
    @State private var plaatsen = Plaatsen.shared
    @State private var instellen: Soort?
    @FocusState private var typt: Bool
    private var rit: Rit { Rit.shared }
    /// Onderweg laten we niemand typen.
    private var magTypen: Bool { rit.magTypen }

    var body: some View {
        if los { NavigationStack { inhoud.toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Sluit")) { dicht() } } } } } else { inhoud }
    }
    private var titel: String { switch soort { case .rijden: tr("Waar wil je heen?"); case .stop: tr("Stop toevoegen"); case .thuis: tr("Thuis"); case .werk: tr("Werk") } }

    private var inhoud: some View {
        List {
            zoekveld
            if !palen.isEmpty, magTypen { Section(tr("Hectometerpalen")) { ForEach(palen) { p in Button { kies(p.plek) } label: { HStack(spacing: 12) { HectoBord(p); VStack(alignment: .leading, spacing: 1) { Text([p.weg, p.richting].compactMap { $0 }.joined(separator: ", ")).font(.headline); if !p.gemeente.isEmpty { Text(tr("Gemeente %1", p.gemeente)).font(.subheadline).foregroundStyle(Theme.grijs) } }; Spacer(minLength: 0) }.foregroundStyle(Theme.tekst).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityElement(children: .combine) } } }
            else if let l, magTypen { uitkomst(l) } else {
                switch soort {
                case .rijden: Group { vervoerkeuze; snel; meerijden; waar; eigenPlekken; routes; recent }
                case .stop: Group { snel; eigenPlekken; recent }
                case .thuis, .werk: Group { hier; recent }
                }
            }
        }
        .scrollContentBackground(.hidden).background(Theme.grond).navigationTitle(titel).navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $instellen) { AdresInvoer(werk: $0 == .werk) }
        .onAppear { if soort == .thuis || soort == .werk { typt = true }; staat.locatie.vraag() }
        .task(id: tekst) { await zoek() }
        #if DEBUG
        .onAppear { if Demo.scherm == "navipaal" { tekst = "A2 173,5" } }
        #endif
    }
    private func zoek() async {
        if Palen.vraag(tekst) != nil { await Palen.shared.wacht() }
        palen = Palen.shared.zoek(tekst); if !palen.isEmpty { l = nil; bezig = false; return }
        guard tekst.count > 2 else { l = nil; bezig = false; return }
        bezig = true; try? await Task.sleep(for: .milliseconds(350)); guard !Task.isCancelled else { return }
        let q = MKLocalSearch.Request(); q.naturalLanguageQuery = tekst; q.resultTypes = [.address, .pointOfInterest]
        q.region = .init(center: staat.locatie.plek?.coordinate ?? .init(latitude: 52.2, longitude: 5.4), latitudinalMeters: 300_000, longitudinalMeters: 300_000)
        let r = try? await MKLocalSearch(request: q).start(); if !Task.isCancelled { l = r?.mapItems ?? []; bezig = false }
    }

    // MARK: Delen

    @ViewBuilder private var zoekveld: some View {
        if magTypen {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.accent)
                    TextField(tr("Adres, plaats of hectometerpaal"), text: $tekst).focused($typt).submitLabel(.search).autocorrectionDisabled().textContentType(.fullStreetAddress)
                    if bezig { ProgressView() } else if !tekst.isEmpty { Button { tekst = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.grijs).frame(width: 36, height: 36) }.buttonStyle(.plain).accessibilityLabel(tr("Wis de zoekopdracht")) }
                }.frame(minHeight: 36)
            }
        } else { Section { Label(tr("Zoeken kan als je stilstaat."), systemImage: "hand.raised.fill").font(.subheadline) } }
    }
    private func uitkomst(_ l: [MKMapItem]) -> some View {
        Section {
            if l.isEmpty { Text(tr("Niets gevonden. Probeer straat, plaats en land.")).foregroundStyle(Theme.grijs) }
            ForEach(Array(l.prefix(12).enumerated()), id: \.offset) { _, m in
                let p = Plek.adres(m.name ?? tr("Bestemming"), m.placemark.coordinate.latitude, m.placemark.coordinate.longitude)
                plekRij(p, "mappin", m.placemark.title ?? "", ster: soort == .rijden) { kies(p, m.placemark.title) }
            }
        }
    }
    private var vervoerkeuze: some View { Section { VervoerKeuze(keuze: $vervoer) }.listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
    private var snel: some View {
        Section {
            HStack(spacing: 10) {
                vast(tr("Thuis"), "house.fill", plaatsen.thuis, plaatsen.thuisAdres, .thuis)
                vast(tr("Werk"), "briefcase.fill", plaatsen.werk, plaatsen.werkAdres, .werk)
            }.fixedSize(horizontal: false, vertical: true).listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
            if soort == .rijden, plaatsen.parkeerplek != nil {
                rij(tr("Je auto"), "car.fill", geparkeerd) { dicht(); rit.terugNaarAuto() }
                    .swipeActions { Button(tr("Vergeet"), role: .destructive) { plaatsen.vergeetAuto() } }
            }
        }
    }
    private var geparkeerd: String {
        guard let t = plaatsen.parkeerTijd else { return tr("Loop terug naar je auto") }
        return tr("Geparkeerd om %1", Vertrek.tijd(t))
    }
    private func vast(_ naam: String, _ icoon: String, _ p: Plek?, _ adres: String, _ s: Soort) -> some View {
        Button { if let p { kies(p) } else if magTypen { instellen = s } } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icoon).font(.system(size: 20, weight: .semibold)).foregroundStyle(p == nil ? Theme.accent : Theme.opKnop)
                Text(naam).font(.title3.bold()).foregroundStyle(p == nil ? Theme.tekst : Theme.opKnop)
                Text(p != nil ? adres : magTypen ? tr("Vul je adres in") : tr("Zoeken kan als je stilstaat.")).font(.subheadline).foregroundStyle(p == nil ? Theme.grijs : Theme.opKnop).lineLimit(2).multilineTextAlignment(.leading)
            }.padding(16).frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .topLeading)
                .background(p == nil ? Theme.vlak : Theme.knop, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityHint(p == nil ? tr("Vul je adres in") : tr("Start de route"))
        .contextMenu { if p != nil, magTypen { Button(tr("Adres wijzigen"), systemImage: "pencil") { instellen = s } } }
    }
    private var meerijden: some View {
        Section { rij(tr("Meerijden"), "steeringwheel", tr("Zonder route, wel met waarschuwingen op je weg")) { dicht(); Meerijden.shared.start() } }
    }
    private var waar: some View {
        Section { NavigationLink { WaarBenIk(los: false) } label: { PlekRegel(naam: tr("Waar ben ik?"), icoon: "signpost.right.fill", onder: tr("Het hectometerpaaltje bij je, voor pech of nood")) } }
    }
    @ViewBuilder private var eigenPlekken: some View {
        if !plaatsen.favorieten.isEmpty { Section(tr("Favorieten")) { ForEach(plaatsen.favorieten) { p in plekRij(p, "star.fill", ver(p), ster: true) { kies(p) } }.onDelete { plaatsen.weg(favoriet: $0) } } }
    }
    @ViewBuilder private var routes: some View {
        if !plaatsen.routes.isEmpty { Section(tr("Opgeslagen routes")) { ForEach(plaatsen.routes) { r in rij(r.naam, "bookmark.fill", r.omschrijving) { dicht(); rit.begin(r.doel, vervoer: r.vervoer, via: r.stops) } }.onDelete { plaatsen.routes.remove(atOffsets: $0) } } }
    }
    @ViewBuilder private var recent: some View {
        if !plaatsen.recent.isEmpty {
            Section {
                ForEach(plaatsen.recent) { p in plekRij(p, "clock", ver(p), ster: soort == .rijden) { kies(p) } }.onDelete { plaatsen.weg(recent: $0) }
            } header: { HStack { Text(tr("Recent")); Spacer(); Button(tr("Wis alles")) { withAnimation { plaatsen.wisRecent() } }.font(.subheadline).textCase(nil) } }
        }
    }
    @ViewBuilder private var hier: some View {
        if let p = staat.locatie.plek { Section { rij(tr("Mijn plek nu"), "location.fill", "") { Task { await kiesHier(p) } } } }
    }
    private func kiesHier(_ p: CLLocation) async {
        let m = try? await CLGeocoder().reverseGeocodeLocation(p).first
        let adres = [m?.name, m?.locality].compactMap { $0 }.joined(separator: ", ")
        kies(Plek.adres(m?.name ?? tr("Mijn plek nu"), p.coordinate.latitude, p.coordinate.longitude), adres.isEmpty ? nil : adres)
    }
    private func ver(_ p: Plek) -> String { staat.locatie.meters(p.lat, p.lon).map { NaviTekst.afstand($0) } ?? "" }

    private func plekRij(_ p: Plek, _ icoon: String, _ onder: String, ster: Bool, _ klik: @escaping () -> Void) -> some View {
        let aan = plaatsen.isFavoriet(p)
        return HStack(spacing: 4) {
            rij(p.naam, icoon, onder, klik)
            if ster { Button { plaatsen.wissel(p) } label: { Image(systemName: aan ? "star.fill" : "star").foregroundStyle(aan ? Theme.accent : Theme.grijs).frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel(aan ? tr("Haal uit favorieten") : tr("Zet bij favorieten")) }
        }
    }
    private func rij(_ naam: String, _ icoon: String, _ onder: String, _ klik: @escaping () -> Void) -> some View {
        Button(action: klik) { PlekRegel(naam: naam, icoon: icoon, onder: onder) }.buttonStyle(.plain).accessibilityElement(children: .combine)
    }
    private func kies(_ p: Plek, _ adres: String? = nil) {
        switch soort {
        case .rijden: dicht(); rit.begin(p, vervoer: vervoer)
        case .stop: dicht(); rit.voegStopToe(p)
        case .thuis: plaatsen.thuis = Plek(id: Plek.thuisId, naam: tr("Thuis"), lat: p.lat, lon: p.lon); plaatsen.thuisAdres = adres ?? p.naam; plaatsen.thuisVelden = nil; dicht()
        case .werk: plaatsen.werk = Plek(id: Plek.werkId, naam: tr("Werk"), lat: p.lat, lon: p.lon); plaatsen.werkAdres = adres ?? p.naam; plaatsen.werkVelden = nil; dicht()
        }
    }
}

/// Rij met een rond icoon, naam en een regel uitleg.
struct PlekRegel: View {
    let naam: String; let icoon: String; var onder = ""; var rechts = ""
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icoon).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.vrijTekst).frame(width: 40, height: 40).background(Theme.vrijVlak, in: Circle())
            VStack(alignment: .leading, spacing: 1) { Text(naam).font(.headline).foregroundStyle(Theme.tekst).lineLimit(2); if !onder.isEmpty { Text(onder).font(.subheadline).foregroundStyle(Theme.grijs).lineLimit(2) } }
            Spacer(minLength: 0)
            if !rechts.isEmpty { Text(rechts).font(.headline).foregroundStyle(Theme.tekst) }
        }.frame(minHeight: 48).contentShape(Rectangle())
    }
}

/// Auto, fiets of lopen.
struct VervoerKeuze: View {
    @Binding var keuze: Vervoer
    var vlak = Theme.vlak
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Vervoer.allCases) { v in
                let aan = v == keuze
                Button { keuze = v } label: { Label(v.naam, systemImage: v.symbool).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(aan ? Theme.opKnop : Theme.tekst).background(aan ? Theme.knop : vlak, in: RoundedRectangle(cornerRadius: 15, style: .continuous)).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityAddTraits(aan ? .isSelected : [])
            }
        }.sensoryFeedback(.selection, trigger: keuze)
    }
}
