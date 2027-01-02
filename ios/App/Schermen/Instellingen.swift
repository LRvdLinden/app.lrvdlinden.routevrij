import SwiftUI

struct Instellingen: View {
    @Environment(\.dismiss) private var dicht
    @Environment(\.openURL) private var open
    @AppStorage("ui.weergave") private var weergave: AppearanceSetting = .system
    @AppStorage("onboarding.done") private var klaar = true
    @State private var nieuw = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { NaviInstellingenScherm() } label: { regel(tr("Navigatie"), tr("Jouw icoon, routes, stem en waarschuwingen"), "location.north.circle") }
                    NavigationLink { PrivacyScherm() } label: { regel(tr("Jouw privacy"), tr("Wat je telefoon verlaat, en wat niet"), "hand.raised") }
                }
                Section(tr("Weergave")) { Picker(tr("Weergave"), selection: $weergave) { ForEach(AppearanceSetting.allCases) { Text($0.label).tag($0) } }.pickerStyle(.segmented).labelsHidden() }
                Section { Button { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } label: { regel(tr("Taal"), "Nederlands, Deutsch, Français, English", "globe") } }
                Section {
                    Link(destination: Routevrij.pagina("privacy")) { Label(tr("Privacyverklaring"), systemImage: "lock.doc") }
                    Link(destination: Routevrij.pagina("support")) { Label(tr("Support"), systemImage: "questionmark.circle") }
                    Button { nieuw = true } label: { Label(tr("Wat is nieuw"), systemImage: "sparkles") }
                    Button { klaar = false; dicht() } label: { Label(tr("Toon het welkomstscherm"), systemImage: "hand.wave") }
                } header: { Text(tr("Over Routevrij")) } footer: { Text(tr("Kaart en zoeken: Apple Kaarten. Routes: © OpenStreetMap-bijdragers, via FOSSGIS. Verkeer: NDW, Autobahn GmbH en Vlaams Verkeerscentrum.")) }
                Section { MoreAppsCard().listRowInsets(EdgeInsets()).listRowBackground(Color.clear) } header: { Text(MoreAppsText.current.section) }
                Section { AppInfoFooter().listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
            }
            .scrollContentBackground(.hidden).background(Theme.grond).navigationTitle(tr("Instellingen")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Klaar")) { dicht() } } }
            .sensoryFeedback(.selection, trigger: weergave)
            .sheet(isPresented: $nieuw) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(tr("Wat is nieuw")).font(.groot(30, .largeTitle)); Text(verbatim: "1.0.0").font(.headline)
                    Text(tr("Dit is de eerste versie van Routevrij. Navigeren met stem, rijstroken en live verkeer, op een kaart in 3D of met satellietbeeld. Zonder account en zonder dat iemand je volgt.")); Spacer()
                    Button(tr("Sluiten")) { nieuw = false }.buttonStyle(Knop())
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading).presentationDetents([.medium]).background(Theme.grond.ignoresSafeArea())
            }
        }
    }
    private func regel(_ t: String, _ o: String, _ icoon: String) -> some View {
        Label { VStack(alignment: .leading, spacing: 2) { Text(t).foregroundStyle(Theme.tekst); Text(o).font(.subheadline).foregroundStyle(Theme.grijs) } } icon: { Image(systemName: icoon) }
    }
}

/// Precies wat er het toestel verlaat. Verandert er iets in Net, Rit, Meerijden, Melder, Zoeken of Spraak, pas dit dan ook aan.
struct PrivacyScherm: View {
    @State private var zeker = false
    @State private var gewist = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Niemand volgt je rit")).font(.groot(26, .title))
                    ForEach([tr("Geen account"), tr("Geen reclame"), tr("Geen statistieken over jou"), tr("Geen toestelcode bij je route")], id: \.self) { Label($0, systemImage: "checkmark").font(.headline) }
                }.foregroundStyle(Theme.vrijTekst).padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Theme.vrijVlak, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                kop(tr("Blijft op dit toestel"))
                Text(tr("Thuis en werk, favorieten, recente bestemmingen, opgeslagen routes, je ritten en waar je auto staat.")).vak()
                kop(tr("Verlaat je telefoon"))
                VStack(alignment: .leading, spacing: 14) {
                    punt(tr("Een route"), tr("Je beginpunt, stops en bestemming gaan naar onze server. Die vraagt de route op bij FOSSGIS in Duitsland, zonder te vertellen wie je bent. We bewaren niets."))
                    punt(tr("Verkeer onderweg"), tr("Elke paar minuten gaat het stuk route dat nog komt naar onze server. Bij Meerijden is dat je plek en rijrichting. We bewaren niets."))
                    punt(tr("De kaart en zoeken"), tr("Apple Kaarten levert de kaart en zoekt adressen en plekken. Apple ziet wat je zoekt en welk stuk kaart je bekijkt."))
                    punt(tr("Een melding"), tr("Alleen als je zelf iets meldt: soort, plek, richting en tijd, met een code die niet naar jou te herleiden is. Binnen 24 uur gewist. Meld je een vaste flitspaal, verkeerscamera of maximumsnelheid, dan houden we plek, richting en dag langer vast voor de kaart, zonder code."))
                    punt(tr("Inspreken in de auto"), tr("Je iPhone maakt er zelf tekst van als dat kan. Anders doet Apple dat. Wij krijgen geen geluid."))
                }.vak()
                Button { zeker = true } label: { Text(tr("Wis alles op dit toestel")) }.buttonStyle(Knop(stil: true)).sensoryFeedback(.success, trigger: gewist)
                if gewist { Label(tr("Alles is gewist"), systemImage: "checkmark.circle.fill").font(.headline) }
            }.padding(16).frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
        .foregroundStyle(Theme.tekst).background(Theme.grond.ignoresSafeArea()).navigationTitle(tr("Jouw privacy")).navigationBarTitleDisplayMode(.inline)
        .alert(tr("Alles wissen?"), isPresented: $zeker) {
            Button(tr("Wis alles"), role: .destructive) { gewist = true; Staat.shared.wisAlles() }
            Button(tr("Annuleren"), role: .cancel) {}
        } message: { Text(tr("Thuis, werk, favorieten, routes en instellingen verdwijnen. Dit kun je niet terugdraaien.")) }
    }
    private func kop(_ t: String) -> some View { Text(t).font(.groot(20, .title3)).accessibilityAddTraits(.isHeader) }
    private func punt(_ t: String, _ o: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline); Text(o).font(.subheadline).foregroundStyle(Theme.grijs) }.accessibilityElement(children: .combine) }
}

struct Welkom: View {
    @Environment(Staat.self) private var staat
    let klaar: () -> Void
    @State private var i = 0
    private let kop = [tr("Navigeren zonder volger"), tr("Zie wat eraan komt"), tr("Jouw ritten blijven van jou")]
    private let tekst = [tr("Geen account, geen reclame en niemand die meekijkt waar je heen gaat."),
                         tr("Afslagen met stem en rijstroken, live files in Nederland, Duitsland en Vlaanderen, ook in de auto op het scherm."),
                         tr("Thuis, werk en je ritten staan alleen op deze telefoon. Je locatie is nodig om je de weg te wijzen.")]
    var body: some View {
        VStack(spacing: 18) {
            TabView(selection: $i) {
                ForEach(0..<3, id: \.self) { n in
                    ViewThatFits(in: .vertical) { blad(n, beeld: true); blad(n, beeld: false); ScrollView { blad(n, beeld: false) } }.tag(n)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 8) { ForEach(0..<3, id: \.self) { n in Capsule().fill(n == i ? Theme.accent : Theme.lijn).frame(width: n == i ? 22 : 8, height: 8) } }.accessibilityHidden(true)
            VStack(spacing: 4) {
                Button(i < 2 ? tr("Verder") : tr("Gebruik mijn locatie")) { if i < 2 { withAnimation { i += 1 } } else { staat.locatie.vraag { klaar() } } }.buttonStyle(Knop())
                Button(i < 2 ? tr("Overslaan") : tr("Nu niet"), action: klaar).foregroundStyle(Theme.grijs).frame(minHeight: 48)
            }.padding(.horizontal, 24).frame(maxWidth: 560)
        }
        .foregroundStyle(Theme.tekst).frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.grond.ignoresSafeArea()).sensoryFeedback(.selection, trigger: i)
    }
    private func blad(_ n: Int, beeld: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if beeld { tekening(n).frame(maxWidth: .infinity).frame(height: 300).background(Theme.vrijVlak, in: RoundedRectangle(cornerRadius: 34, style: .continuous)) }
            Text(kop[n]).font(.groot(35, .largeTitle)).fixedSize(horizontal: false, vertical: true); Text(tekst[n]).font(.title3).foregroundStyle(Theme.grijs).fixedSize(horizontal: false, vertical: true)
        }.padding(24).frame(maxWidth: 560)
    }
    @ViewBuilder private func tekening(_ n: Int) -> some View {
        switch n {
        case 0: Merkpijl(pijl: Theme.accent, stip: Theme.accent).padding(10)
        case 1:
            VStack(spacing: 12) {
                HStack(spacing: 10) { ForEach(["arrow.up", "arrow.up", "arrow.turn.up.right"], id: \.self) { x in Image(systemName: x).font(.system(size: 28, weight: .bold)).foregroundStyle(x == "arrow.up" ? .white.opacity(0.7) : Theme.inkt).frame(width: 66, height: 62).background(x == "arrow.up" ? Color.white.opacity(0.16) : Theme.limoen, in: RoundedRectangle(cornerRadius: 16, style: .continuous)) } }
                    .padding(16).background(Color(vast: 0x44209A), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                HStack(spacing: 12) { ForEach(["file", "ongeval", "brug", "werk"], id: \.self) { Image("verkeer_" + $0).resizable().frame(width: 48, height: 48) } }
            }.accessibilityHidden(true)
        default: Image(systemName: "lock.iphone").font(.system(size: 130, weight: .medium)).foregroundStyle(Theme.accent).accessibilityHidden(true)
        }
    }
}
