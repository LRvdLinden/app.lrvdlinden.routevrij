import SwiftUI

/// Rijden zonder route: kaart, snelheid en wat er op je weg ligt.
struct MeerijdenScherm: View {
    @Environment(\.horizontalSizeClass) private var breedte
    @State private var los = false
    @State private var terug = 0
    @State private var blad: Blad?
    private enum Blad: Identifiable { case melden, bestemming, instellingen, waar; var id: Self { self } }
    private let m = Meerijden.shared
    private var breed: Bool { breedte == .regular }

    var body: some View {
        ZStack {
            RitKaart(rand: EdgeInsets(top: 150, leading: breed ? 460 : 44, bottom: 200, trailing: 44), los: $los, terug: terug).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Group { if let t = m.traject { TrajectBalk(t: t, snelheid: m.snelheid) } else { kop } }.padding(.horizontal, breed ? 0 : 12)
                if let b = m.tekstbord { BordKaart(bord: b, over: Double(b.op)).padding(.horizontal, breed ? 0 : 12) }
                Spacer(minLength: 0)
                BerichtBalk().frame(maxWidth: .infinity)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        if NaviInstellingen.shared.palen, let p = m.hecto { PaalKnop(paal: p) { blad = .waar } }
                        Snelheid(kmu: m.snelheid, limiet: nil)
                    }
                    Spacer()
                    VStack(spacing: 12) {
                        KaartKnop(keuze: Binding(get: { NaviInstellingen.shared.kaart }, set: { NaviInstellingen.shared.kaart = $0 }))
                        RondeKnop(icoon: NaviInstellingen.shared.stil ? "speaker.slash.fill" : "speaker.wave.2.fill", uitleg: NaviInstellingen.shared.stil ? tr("Stem aan") : tr("Stem uit")) { NaviInstellingen.shared.stil.toggle() }
                        RondeKnop(icoon: "gearshape.fill", uitleg: tr("Instellingen voor navigatie")) { blad = .instellingen }
                        if los { RondeKnop(icoon: "location.north.fill", uitleg: tr("Terug naar waar je bent"), actief: true) { terug += 1 } }
                        MeldKnop { blad = .melden }
                    }
                }.padding(.horizontal, breed ? 0 : 16)
                onder
            }.frame(maxWidth: breed ? 420 : .infinity).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, breed ? 20 : 0).padding(.bottom, breed ? 12 : 0)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(.spring(duration: 0.4), value: m.straks?.id).animation(.spring(duration: 0.4), value: Melder.shared.vraag)
        .persistentSystemOverlays(.hidden).sensoryFeedback(.warning, trigger: m.straks?.id)
        .sheet(item: $blad) { b in
            switch b {
            case .melden: MeldScherm().presentationDetents([.large]).presentationCornerRadius(32)
            case .bestemming: Bestemming()
            case .waar: WaarBenIk().presentationDetents([.large]).presentationCornerRadius(32)
            case .instellingen: NavigationStack { NaviInstellingenScherm(sluitbaar: true) }
            }
        }
    }
    @ViewBuilder private var kop: some View {
        HStack(spacing: 16) {
            if let x = m.straks {
                Image("verkeer_" + x.soort).resizable().frame(width: 60, height: 60)
                VStack(alignment: .leading, spacing: 2) { Text(NaviTekst.afstand(Double(x.op))).font(.groot(34, .largeTitle)).contentTransition(.numericText()); Text(NaviTekst.melding(x)).font(.title3.weight(.semibold)).lineLimit(2) }
                Spacer(minLength: 0); if let l = x.limiet { SnelheidBord(limiet: l) }
            } else {
                Image(systemName: m.fout == nil ? "steeringwheel" : "location.slash.fill").font(.system(size: 30, weight: .semibold)).foregroundStyle(Theme.limoen).frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) { Text(m.fout == nil ? tr("Meerijden") : tr("Geen locatie")).font(.groot(26, .title)); Text(m.fout ?? (m.plek == nil ? tr("Even zoeken") : !m.bekend && !m.inNl ? tr("Hier hebben we geen live verkeer") : !m.bekend ? tr("Verkeer ophalen") : tr("Niets bijzonders op je weg"))).font(.headline).foregroundStyle(.white.opacity(0.85)) }
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Color(vast: 0x44209A), in: RoundedRectangle(cornerRadius: 30, style: .continuous)).shadow(color: .black.opacity(0.22), radius: 16, y: 8).accessibilityElement(children: .combine)
    }
    private var onder: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let v = Melder.shared.vraag { VraagKaart(vraag: v) }
            else {
                HStack(spacing: 12) { Button { blad = .bestemming } label: { Label(tr("Bestemming"), systemImage: "location.north.fill") }.buttonStyle(Knop()); Button(tr("Stop")) { m.stop() }.buttonStyle(Knop(stil: true)) }
            }
        }
        .foregroundStyle(Theme.tekst).padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { UnevenRoundedRectangle(topLeadingRadius: 32, bottomLeadingRadius: breed ? 32 : 0, bottomTrailingRadius: breed ? 32 : 0, topTrailingRadius: 32, style: .continuous).fill(Theme.vlak).ignoresSafeArea(edges: breed ? [] : .bottom).shadow(color: .black.opacity(0.14), radius: 18, y: -4) }
    }
}
