import SwiftUI
import WatchConnectivity

/// Instellingen > Navigatie. Ook te openen vanuit de routekeuze en het menu onderweg.
struct NaviInstellingenScherm: View {
    var sluitbaar = false
    @Environment(\.dismiss) private var dicht
    @State private var i = NaviInstellingen.shared
    @State private var plaatsen = Plaatsen.shared
    @State private var uitleg = false
    @AppStorage("navi.flitsGelezen") private var gelezen = false

    var body: some View {
        List {
            Section { IcoonKeuze(icoon: $i.icoon).listRowInsets(EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)) } header: { Text(tr("Jouw icoon")) }
            routes
            Section(tr("Kaart")) {
                Picker(tr("Boven in beeld"), selection: $i.noordBoven) { Text(tr("Rijrichting boven")).tag(false); Text(tr("Noorden boven")).tag(true) }
                Picker(tr("Kaart onderweg"), selection: $i.kaart) { ForEach(KaartSoort.allCases) { Text($0.naam).tag($0) } }
                Picker(tr("Kaart bij het openen"), selection: $i.beginKaart) { ForEach(KaartSoort.allCases) { Text($0.naam).tag($0) } }
            }
            stem
            InDeAuto()
            waarschuwingen
            borden
            Section {
                Toggle(tr("Flitspalen en trajectcontroles"), isOn: Binding(get: { i.flits }, set: { aan in if aan, !gelezen { uitleg = true } else { i.flits = aan } }))
            } footer: { Text(tr("Alleen in Nederland")) }
            Section {
                Toggle(tr("Meldingen van anderen tonen"), isOn: $i.anderen)
                Toggle(isOn: $i.bevestigen) { regel(tr("Vraag mij om te bevestigen"), tr("Kort de vraag of iets er nog is")) }.disabled(!i.anderen)
            } header: { Text(tr("Meldingen van anderen")) } footer: { Text(tr("Als je iets meldt, bewaren we soort, plek, richting en tijd met een code die niet naar jou te herleiden is. Binnen 24 uur wissen we dat. Meld je een vaste flitspaal, verkeerscamera of maximumsnelheid, dan houden we plek, richting en dag langer vast voor de kaart, zonder code.")) }
            if WCSession.isSupported() {
                Section {
                    Toggle(tr("Tikken op je Watch"), isOn: $i.horloge)
                } header: { Text("Apple Watch") } footer: { Text(tr("Je Watch trilt voor elke afslag, voor files en ander gevaar en als je er bent. Open Routevrij op je Watch als je vertrekt en sta daar je locatie toe. Dan werkt het ook met je pols omlaag.")) }
            }
            Section {
                eigen(tr("Thuis"), "house.fill", plaatsen.thuisAdres, .thuis, bekend: plaatsen.thuis != nil)
                eigen(tr("Werk"), "briefcase.fill", plaatsen.werkAdres, .werk, bekend: plaatsen.werk != nil)
                NavigationLink { RoutesBeheren() } label: { Label { HStack { Text(tr("Opgeslagen routes")); Spacer(); Text(plaatsen.routes.count, format: .number).foregroundStyle(.secondary) } } icon: { Image(systemName: "bookmark.fill") } }
            } header: { Text(tr("Jouw plekken")) } footer: { Text(tr("Je plekken, ritten en waar je auto staat blijven op dit toestel.")) }
        }
        .tint(Theme.accent).scrollContentBackground(.hidden).background(Theme.grond).navigationTitle(tr("Navigatie")).navigationBarTitleDisplayMode(.inline)
        .toolbar { if sluitbaar { ToolbarItem(placement: .confirmationAction) { Button(tr("Klaar")) { dicht() } } } }
        .alert(tr("Flitspalen en trajectcontroles"), isPresented: $uitleg) {
            Button(tr("Aanzetten")) { gelezen = true; i.flits = true }
            Button(tr("Laat uit"), role: .cancel) {}
        } message: { Text(tr("Werkt alleen in Nederland. In Duitsland, Frankrijk en Zwitserland zijn flitswaarschuwingen verboden. In Zwitserland mag een app die dit kan niet eens op je telefoon staan. Verwijder Routevrij voordat je Zwitserland in rijdt.")) }
    }
    private var routes: some View {
        Section {
            Toggle(tr("Snelwegen vermijden"), isOn: $i.geenSnelweg)
            Toggle(tr("Tol vermijden"), isOn: $i.geenTol)
            Toggle(tr("Veerponten vermijden"), isOn: $i.geenVeer)
            Toggle(isOn: $i.rustig) { regel(tr("Rustige route"), tr("Over wegen waar je hooguit 90 km/u rijdt")) }
            Toggle(isOn: $i.omrijden) { regel(tr("Zelf omrijden bij file"), tr("Als een andere route minstens 3 minuten scheelt")) }
        } header: { Text(tr("Routes")) } footer: { Text(tr("Vermijden lukt niet altijd. Zit er toch tol of een veerpont in de route, dan zie je dat voor je vertrekt.")) }
    }
    private var stem: some View {
        Section(tr("Stem")) {
            Toggle(tr("Gesproken aanwijzingen"), isOn: Binding(get: { !i.stil }, set: { i.stil = !$0 }))
            if !i.stil {
                VStack(alignment: .leading, spacing: 8) { Text(tr("Volume")); Picker(tr("Volume"), selection: $i.volume) { ForEach(StemVolume.allCases) { Text($0.naam).tag($0) } }.pickerStyle(.segmented).labelsHidden() }.padding(.vertical, 4)
                Toggle(isOn: $i.alleenWaarschuwen) { regel(tr("Alleen waarschuwingen"), tr("Geen afslagen, wel files en gevaar")) }
                Button(tr("Laat de stem horen")) { Stem.shared.zeg(tr("Over 300 meter, sla rechtsaf."), waarschuwing: true) }
            }
        }
    }
    private var waarschuwingen: some View {
        Section(tr("Waarschuwingen")) {
            Toggle(isOn: $i.files) { regel(tr("Files"), tr("En langzaam rijdend verkeer")) }
            Toggle(isOn: $i.ongevallen) { regel(tr("Ongevallen en pech"), tr("Ook slecht zicht, gladheid en iets op de weg")) }
            Toggle(tr("Wegwerk"), isOn: $i.wegwerk)
            Toggle(tr("Open bruggen"), isOn: $i.bruggen)
            Toggle(isOn: $i.lichten) { regel(tr("Verkeerslichten tonen"), tr("De eerstvolgende twee, alleen in Nederland")) }
            Toggle(isOn: $i.teHard) { regel(tr("Snelheid te hoog"), tr("Kleurt rood als je meer dan 5 km/u te hard rijdt")) }
        }
    }
    private var borden: some View {
        Section {
            Picker(tr("Tekstborden boven de weg"), selection: $i.borden) { ForEach(BordKeuze.allCases) { Text($0.naam).tag($0) } }.pickerStyle(.navigationLink)
            Toggle(isOn: $i.bordStem) { regel(tr("Borden voorlezen"), tr("Alleen waarschuwingen")) }.disabled(i.borden == .uit)
            Toggle(tr("Hectometerpaal tonen"), isOn: $i.palen)
        } header: { Text(tr("Borden en palen")) } footer: { Text(tr("Belangrijk is een afgesloten weg, een omleiding of werk. Reistijden zie je bij Alle borden. Werkt alleen in Nederland.")) }
    }
    private func regel(_ t: String, _ o: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t); Text(o).font(.subheadline).foregroundStyle(Theme.grijs) } }
    private func eigen(_ naam: String, _ icoon: String, _ adres: String, _ soort: Bestemming.Soort, bekend: Bool) -> some View {
        NavigationLink { AdresInvoer(werk: soort == .werk) } label: { Label { VStack(alignment: .leading, spacing: 2) { Text(naam); Text(bekend ? adres : tr("Vul je adres in")).font(.subheadline).foregroundStyle(Theme.grijs).lineLimit(1) } } icon: { Image(systemName: icoon) } }
            .swipeActions { if bekend { Button(tr("Wis"), role: .destructive) { plaatsen.wis(werk: soort == .werk) } } }
    }
}

/// Eén keer regelen op de iPhone, zodat het in de auto meteen werkt.
private struct InDeAuto: View {
    @State private var mag = Luisteraar.mag
    @State private var gevraagd = Luisteraar.gevraagd
    @Environment(\.openURL) private var open
    var body: some View {
        Section {
            if mag { Label(tr("Inspreken staat aan"), systemImage: "checkmark.circle.fill") }
            else if gevraagd { Button(tr("Zet de microfoon en spraak aan")) { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } }
            else { Button(tr("Inspreken toestaan")) { Task { _ = await Luisteraar.toestemming(); mag = Luisteraar.mag; gevraagd = Luisteraar.gevraagd } } }
            if #available(iOS 18.3, *) { Button(tr("Maak Routevrij je standaard navigatie-app")) { if let u = URL(string: UIApplication.openDefaultApplicationsSettingsURLString) { open(u) } } }
        } header: { Text(tr("In de auto")) } footer: { Text(tr("Met CarPlay zeg je waar je heen wilt. De microfoon staat alleen dan aan. Kies bij Standaardapps voor Navigatie, dan opent iOS routes in Routevrij.")) }
    }
}

/// Drie iconen met erboven hoe het er op de weg uitziet.
struct IcoonKeuze: View {
    @Binding var icoon: RitIcoon
    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                WegBeeld()
                IcoonBeeld(icoon: icoon, maat: 74).shadow(color: .black.opacity(0.3), radius: 5, y: 4).offset(y: 14).id(icoon).transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            .frame(height: 140).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)).animation(.spring(duration: 0.35), value: icoon)
            HStack(spacing: 8) { ForEach(RitIcoon.allCases) { keuze($0) } }
        }.sensoryFeedback(.selection, trigger: icoon)
    }
    private func keuze(_ x: RitIcoon) -> some View {
        let aan = x == icoon
        return Button { icoon = x } label: {
            VStack(spacing: 6) { IcoonBeeld(icoon: x, maat: 44).shadow(color: .black.opacity(0.2), radius: 2, y: 1); Text(x.naam).font(.subheadline.weight(aan ? .bold : .regular)).foregroundStyle(Theme.tekst).lineLimit(1).minimumScaleFactor(0.7) }
                .frame(maxWidth: .infinity).padding(.vertical, 10).background(aan ? Theme.vrijVlak : Theme.grond, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay { if aan { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.accent, lineWidth: 2.5) } }
        }.buttonStyle(.plain).accessibilityAddTraits(aan ? .isSelected : [])
    }
}
/// Een stukje kaart van bovenaf met jouw route erop.
private struct WegBeeld: View {
    var body: some View {
        Canvas { c, s in
            let m = s.width / 2, straat = Color(light: 0xFFFFFF, dark: 0x3A3355)
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(light: 0xE8EFE2, dark: 0x1B2A24)))
            func weg(_ p: Path, _ b: CGFloat, _ k: Color) { c.stroke(p, with: .color(k), style: StrokeStyle(lineWidth: b, lineCap: .round, lineJoin: .round)) }
            func lijn(_ a: CGPoint, _ b: CGPoint) -> Path { var p = Path(); p.move(to: a); p.addLine(to: b); return p }
            weg(lijn(CGPoint(x: -10, y: s.height * 0.3), CGPoint(x: s.width + 10, y: s.height * 0.16)), 16, straat)
            weg(lijn(CGPoint(x: s.width * 0.16, y: -10), CGPoint(x: s.width * 0.22, y: s.height + 10)), 12, straat)
            weg(lijn(CGPoint(x: s.width * 0.84, y: s.height + 10), CGPoint(x: s.width * 0.8, y: s.height * 0.2)), 12, straat)
            var route = Path(); route.move(to: CGPoint(x: m, y: s.height + 20)); route.addLine(to: CGPoint(x: m, y: s.height * 0.42))
            route.addQuadCurve(to: CGPoint(x: m + 26, y: s.height * 0.22), control: CGPoint(x: m, y: s.height * 0.23)); route.addLine(to: CGPoint(x: s.width + 10, y: s.height * 0.16))
            weg(route, 34, straat); weg(route, 15, Color(light: 0x5B2CC9, dark: 0xCDF24E))
        }.accessibilityHidden(true)
    }
}

struct RoutesBeheren: View {
    @State private var plaatsen = Plaatsen.shared
    @State private var hernoem: BewaardeRoute?
    @State private var naam = ""
    var body: some View {
        List {
            ForEach(plaatsen.routes) { r in
                Button { naam = r.naam; hernoem = r } label: { VStack(alignment: .leading, spacing: 2) { Text(r.naam).font(.headline).foregroundStyle(Theme.tekst); Text(r.omschrijving).font(.subheadline).foregroundStyle(Theme.grijs) } }.accessibilityHint(tr("Tik om de naam te wijzigen")).disabled(!Rit.shared.magTypen)
            }.onDelete { plaatsen.routes.remove(atOffsets: $0) }.onMove { plaatsen.routes.move(fromOffsets: $0, toOffset: $1) }
        }
        .overlay { if plaatsen.routes.isEmpty { ContentUnavailableView(tr("Opgeslagen routes"), systemImage: "bookmark", description: Text(tr("Kies een route en tik op Bewaar."))) } }
        .scrollContentBackground(.hidden).background(Theme.grond).navigationTitle(tr("Opgeslagen routes")).navigationBarTitleDisplayMode(.inline)
        .toolbar { if !plaatsen.routes.isEmpty { EditButton() } }
        .alert(tr("Route hernoemen"), isPresented: Binding(get: { hernoem != nil }, set: { if !$0 { hernoem = nil } }), presenting: hernoem) { r in
            TextField(tr("Naam"), text: $naam)
            Button(tr("Bewaar")) { let n = naam.trimmingCharacters(in: .whitespaces); if !n.isEmpty, let k = plaatsen.routes.firstIndex(where: { $0.id == r.id }) { plaatsen.routes[k].naam = n } }
            Button(tr("Annuleren"), role: .cancel) {}
        }
    }
}
extension BewaardeRoute {
    var omschrijving: String {
        let s = stops.isEmpty ? "" : stops.count == 1 ? tr("1 stop") : tr("%1 stops", stops.count)
        return [vervoer == .auto ? "" : vervoer.naam, tr("Naar %1", doel.naam), s].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// Ronde knop op de kaart: normaal, 3D of satelliet.
struct KaartKnop: View {
    @Binding var keuze: KaartSoort
    var body: some View {
        Menu {
            Picker(tr("Kaart"), selection: $keuze) { ForEach(KaartSoort.allCases) { Label($0.naam, systemImage: $0.symbool).tag($0) } }
        } label: {
            Image(systemName: "square.3.layers.3d").font(.system(size: 18, weight: .semibold)).frame(width: 48, height: 48).foregroundStyle(keuze == .normaal ? Theme.tekst : Theme.opKnop)
                .background { if keuze != .normaal { Circle().fill(Theme.knop) } }.contentShape(Circle())
        }
        .glas(Circle()).accessibilityLabel(tr("Kaart")).accessibilityValue(keuze.naam)
    }
}
