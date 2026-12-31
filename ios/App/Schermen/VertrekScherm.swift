import SwiftUI

/// Nu, vertrek om of aankomst om, met een herinnering op tijd.
struct VertrekScherm: View {
    @Environment(\.dismiss) private var dicht
    @Binding var wanneer: Wanneer
    @Binding var tijd: Date
    /// Reistijd van de gekozen route in seconden.
    let duur: Int
    @State private var gezet = Vertrek.gepland
    @State private var geweigerd = false
    private let rit = Rit.shared
    var vertrek: Date { wanneer == .aankomst ? tijd.addingTimeInterval(-Double(duur)) : wanneer == .vertrek ? tijd : .now }
    private var kan: Bool { vertrek.timeIntervalSinceNow > Vertrek.vooraf }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker(tr("Wanneer"), selection: $wanneer) { ForEach(Wanneer.allCases) { Text($0.naam).tag($0) } }.pickerStyle(.segmented)
                    if wanneer != .nu { DatePicker(wanneer.naam, selection: $tijd, in: Date.now..., displayedComponents: [.date, .hourAndMinute]).environment(\.locale, Taal.locale).vak() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(samenvatting).font(.groot(24, .title2))
                        Text(vertrek < Date.now.addingTimeInterval(-60) ? tr("Dat red je niet meer. Kies een latere tijd.") : tr("Een schatting met het verkeer van nu, %1 onderweg.", ritDuur(duur))).font(.subheadline).foregroundStyle(vertrek < .now.addingTimeInterval(-60) ? Theme.bezetTekst : Theme.grijs)
                    }.vak()
                    if wanneer != .nu {
                        Button { zet() } label: { Label(tr("Herinner mij om %1", Vertrek.tijd(vertrek.addingTimeInterval(-Vertrek.vooraf))), systemImage: "bell.fill") }.buttonStyle(Knop()).disabled(!kan)
                        if !kan, vertrek > .now { Text(tr("Je vertrekt al binnen 10 minuten, een herinnering is niet meer nodig.")).font(.subheadline).foregroundStyle(Theme.grijs) }
                    }
                    if let g = gezet, g.vertrek > .now {
                        HStack { Label(tr("We herinneren je om %1", Vertrek.tijd(g.vertrek.addingTimeInterval(-Vertrek.vooraf))), systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.vrijTekst); Spacer(); Button(tr("Wis")) { Vertrek.vergeet(); withAnimation { gezet = nil } }.frame(minWidth: 44, minHeight: 44) }.vak()
                    }
                }.padding(16)
            }
            .foregroundStyle(Theme.tekst).background(Theme.grond.ignoresSafeArea()).navigationTitle(tr("Wanneer vertrek je?")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Klaar")) { dicht() } } }
            .onChange(of: wanneer) { oud, nieuw in if oud == .nu { tijd = Self.kwartier(nieuw == .aankomst ? Date.now.addingTimeInterval(Double(duur) + 1800) : Date.now.addingTimeInterval(1800)) } }
            .alert(tr("Meldingen staan uit"), isPresented: $geweigerd) {
                Button(tr("Open Instellingen")) { UIApplication.shared.open(URL(string: UIApplication.openNotificationSettingsURLString)!) }
                Button(tr("Niet nu"), role: .cancel) {}
            } message: { Text(tr("Zet meldingen voor Routevrij aan in Instellingen, dan kunnen we je herinneren.")) }
        }
    }
    private var samenvatting: String {
        let a = Vertrek.tijd(vertrek.addingTimeInterval(Double(duur)))
        return wanneer == .nu ? tr("Vertrek je nu, dan ben je er om %1", a) : tr("Vertrek om %1 om er om %2 te zijn", Vertrek.tijd(vertrek), a)
    }
    static func kwartier(_ d: Date) -> Date { Date(timeIntervalSinceReferenceDate: (d.timeIntervalSinceReferenceDate / 900).rounded(.up) * 900) }
    private func zet() {
        guard let d = rit.doel else { return }
        let g = GeplandeRit(doel: d, stops: rit.halten.map(\.plek), vervoer: rit.vervoer, vertrek: vertrek)
        Task { if await Vertrek.herinner(g, aankomst: g.vertrek.addingTimeInterval(Double(duur))) { withAnimation { gezet = g } } else { geweigerd = true } }
    }
}
