import SwiftUI

/// Tussenstops: slepen, verwijderen en toevoegen. Werkt bij het kiezen van de route en onderweg.
struct Stops: View {
    var los = true
    @Environment(\.dismiss) private var dicht
    @State private var voegToe = false
    private let rit = Rit.shared
    var body: some View {
        if los { NavigationStack { lijst.toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Klaar")) { dicht() } } } } } else { lijst }
    }
    private var lijst: some View {
        List {
            Section {
                rij(tr("Mijn plek nu")) { Image(systemName: "location.fill").foregroundStyle(Theme.accent) }.deleteDisabled(true).moveDisabled(true)
                ForEach(rit.halten) { h in
                    rij(h.plek.naam) { teken(h) }
                }
                .onMove { var l = rit.halten; l.move(fromOffsets: $0, toOffset: $1); rit.zet(halten: l) }
                .onDelete { var l = rit.halten; l.remove(atOffsets: $0); rit.zet(halten: l) }
                rij(rit.doel?.naam ?? "") { Image(uiImage: RitTekening.beeld(CGSize(width: 32, height: 34)) { RitTekening.vlag($0) }) }.deleteDisabled(true).moveDisabled(true)
            } footer: { Text(tr("Sleep de stops in de volgorde die je wilt.")) }
            if rit.halten.count < Rit.maxStops {
                // een NavigationLink reageert niet zolang de lijst te slepen is, een knop wel
                Section { Button { voegToe = true } label: { Label(tr("Stop toevoegen"), systemImage: "plus.circle.fill").font(.headline).foregroundStyle(Theme.accent).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.borderless) }
            } else { Text(tr("Meer dan %1 stops past niet in één rit.", Rit.maxStops)).foregroundStyle(Theme.grijs) }
            if rit.fase == .rijden, !rit.halten.isEmpty {
                Section { Button { rit.slaStopOver() } label: { Label(tr("Sla volgende stop over"), systemImage: "forward.end.fill").foregroundStyle(Theme.accent).frame(minHeight: 40) }.buttonStyle(.borderless) }
            }
        }
        .environment(\.editMode, .constant(.active))
        .navigationDestination(isPresented: $voegToe) { Bestemming(soort: .stop, los: false) }
        .overlay(alignment: .bottom) { if rit.zoekt { HStack(spacing: 10) { ProgressView(); Text(tr("Nieuwe route zoeken")).font(.subheadline.weight(.semibold)) }.padding(.horizontal, 18).padding(.vertical, 12).background(Theme.vlak, in: Capsule()).shadow(color: .black.opacity(0.15), radius: 10, y: 4).padding(.bottom, 12) } }
        .scrollContentBackground(.hidden).background(Theme.grond).navigationTitle(tr("Stops")).navigationBarTitleDisplayMode(.inline)
    }
    private func teken(_ h: Halte) -> some View {
        let n = (rit.halten.firstIndex { $0.id == h.id } ?? 0) + 1
        return Image(uiImage: RitTekening.stop(n)).resizable().frame(width: 32, height: 32)
    }
    private func rij(_ naam: String, onder: String = "", @ViewBuilder _ t: () -> some View) -> some View {
        HStack(spacing: 14) { t().frame(width: 34, height: 34); VStack(alignment: .leading, spacing: 1) { Text(naam).font(.headline).lineLimit(2); if !onder.isEmpty { Text(onder).font(.subheadline).foregroundStyle(Theme.grijs) } } }.frame(minHeight: 44).accessibilityElement(children: .combine)
    }
}
