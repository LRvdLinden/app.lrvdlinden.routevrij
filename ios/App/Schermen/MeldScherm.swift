import SwiftUI

/// Eén tik en het is gemeld. Grote vlakken, geen tekst invoeren.
struct MeldScherm: View {
    @Environment(\.dismiss) private var dicht
    @Environment(\.dynamicTypeSize) private var letters
    @State private var bezig: MeldSoort?
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: letters.isAccessibilitySize ? 1 : 2), spacing: 12) {
                    ForEach(Melder.keuzes) { s in
                        Button { stuur(s) } label: {
                            HStack(spacing: 12) {
                                Image("verkeer_" + s.rawValue).resizable().frame(width: 50, height: 50)
                                Text(s.naam).font(.headline).multilineTextAlignment(.leading).minimumScaleFactor(0.8)
                                Spacer(minLength: 0); if bezig == s { ProgressView() }
                            }.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 86).foregroundStyle(Theme.tekst).background(Theme.vlak, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(bezig != nil)
                    }
                }.padding(16)
                Text(Melder.keuzes.contains(.flitser) ? tr("Meld alleen als het veilig kan. Een flitser is een snelheidscontrole.") : tr("Meld alleen als het veilig kan.")).font(.footnote).foregroundStyle(Theme.grijs).padding(.horizontal, 20).padding(.bottom, 16).frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.grond.ignoresSafeArea()).navigationTitle(tr("Wat zie je?")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Sluit")) { dicht() } } }
        }
        .sensoryFeedback(.impact, trigger: bezig)
    }
    private func stuur(_ s: MeldSoort) { bezig = s; Task { _ = await Rit.shared.meld(s); dicht() } }
}

/// "Is dit er nog?" met twee grote knoppen; verdwijnt vanzelf.
struct VraagKaart: View {
    let vraag: Melder.Vraag
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image("verkeer_" + vraag.soort).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 1) { Text(tr("Is dit er nog?")).font(.groot(24, .title2)); Text(vraag.tekst).font(.subheadline).foregroundStyle(Theme.grijs) }
            }.accessibilityElement(children: .combine)
            HStack(spacing: 12) { Button(tr("Ja")) { Melder.shared.antwoord(true) }.buttonStyle(Knop()); Button(tr("Nee")) { Melder.shared.antwoord(false) }.buttonStyle(Knop(stil: true)) }
            TimelineView(.animation(minimumInterval: 0.1)) { x in ProgressView(value: min(1, max(0, vraag.tot.timeIntervalSince(x.date) / 8))).tint(Theme.accent) }.accessibilityHidden(true)
        }
    }
}

/// Korte bevestiging, zoals "Dank je, gemeld".
struct BerichtBalk: View {
    var body: some View {
        Group {
            if let t = Melder.shared.bericht {
                Text(t).font(.headline).foregroundStyle(Theme.limoen).multilineTextAlignment(.center).padding(.horizontal, 20).padding(.vertical, 13).background(Theme.inkt, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.18))).shadow(color: .black.opacity(0.25), radius: 12, y: 5).padding(.horizontal, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity)).accessibilityHidden(true)
            }
        }.animation(.spring(duration: 0.35), value: Melder.shared.bericht).allowsHitTesting(false)
    }
}

/// Je gemiddelde over de hele trajectcontrole naast de limiet. Kleurt als je te hard gaat.
struct TrajectBalk: View {
    let t: TrajectMeter; let snelheid: Double
    var body: some View {
        let hard = t.teHard, kleur = hard ? Theme.bezetTekst : Theme.vrijTekst
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) { Text(tr("Trajectcontrole")).font(.headline); Text(tr("Nog %1", NaviTekst.afstand(t.rest))).font(.subheadline).foregroundStyle(Theme.grijs) }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: -2) { Text("\(t.gemiddeld ?? Int(snelheid.rounded()))").font(.groot(30, .title)).foregroundStyle(kleur).contentTransition(.numericText()); Text("gemiddeld").font(.caption.weight(.semibold)).foregroundStyle(Theme.grijs) }
                if let l = t.limiet { SnelheidBord(limiet: l, maat: 48) }
            }
            GeometryReader { g in
                ZStack(alignment: .leading) { Capsule().fill(Theme.lijn); Capsule().fill(hard ? Theme.oranje : Theme.accent).frame(width: max(10, g.size.width * t.deel)) }
            }.frame(height: 8)
        }
        .foregroundStyle(Theme.tekst).padding(14).background(hard ? Theme.bezetVlak : Theme.vlak, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.14), radius: 10, y: 4)
        .animation(.easeInOut, value: hard).accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Trajectcontrole, nog %1. Gemiddeld %2%3%4", NaviTekst.afstand(t.rest), t.gemiddeld ?? Int(snelheid), t.limiet.map { tr(", maximaal %1", $0) } ?? "", hard ? tr(", te hard") : ""))
    }
}
struct FlitsKaart: View {
    let soort: String; let limiet: Int?; let over: Double
    var body: some View {
        HStack(spacing: 12) {
            Image("verkeer_" + soort).resizable().frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 0) { Text(NaviTekst.standaard(soort)).font(.headline).lineLimit(1).minimumScaleFactor(0.8); Text(tr("Over %1", NaviTekst.afstand(over))).font(.subheadline).foregroundStyle(Theme.grijs).contentTransition(.numericText()) }
            Spacer(minLength: 0); if let limiet { SnelheidBord(limiet: limiet, maat: 46) }
        }.foregroundStyle(Theme.tekst).padding(12).background(Theme.vlak, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(color: .black.opacity(0.14), radius: 10, y: 4).accessibilityElement(children: .combine)
    }
}
struct SnelheidBord: View {
    let limiet: Int; var maat: CGFloat = 54
    var body: some View { Text(limiet, format: .number).font(.system(size: maat * 0.37, weight: .bold)).foregroundStyle(.black).frame(width: maat, height: maat).background(.white, in: Circle()).overlay(Circle().strokeBorder(Color(vast: 0xD3242C), lineWidth: maat * 0.11)).accessibilityLabel(tr("Maximumsnelheid %1", limiet)) }
}
/// Je snelheid met het bord ernaast. Kleurt alleen als je die waarschuwing aanzet.
struct Snelheid: View {
    let kmu: Double; let limiet: Int?
    var body: some View {
        let l = limiet.flatMap { $0 < 999 ? $0 : nil }, hard = NaviInstellingen.shared.teHard && (l.map { kmu > Double($0) + 5 } ?? false)
        HStack(spacing: 10) {
            if let l { SnelheidBord(limiet: l) }
            VStack(alignment: .leading, spacing: -2) { Text(Int(kmu.rounded()), format: .number).font(.groot(25, .title2)); Text(tr("km/u")).font(.caption.weight(.semibold)).foregroundStyle(hard ? .white : Theme.grijs) }.foregroundStyle(hard ? .white : Theme.tekst).padding(.trailing, 14).padding(.leading, l == nil ? 14 : 0)
        }
        .padding(5).frame(minHeight: 64).background(hard ? Color(vast: 0xC3261C) : Theme.vlak, in: Capsule()).shadow(color: .black.opacity(0.14), radius: 10, y: 4).animation(.easeInOut, value: hard).accessibilityElement(children: .combine)
    }
}
struct MeldKnop: View {
    let klik: () -> Void
    var body: some View {
        Button(action: klik) { VStack(spacing: 2) { Image(systemName: "exclamationmark.bubble.fill").font(.system(size: 24, weight: .semibold)); Text(tr("Melden")).font(.system(size: 13, weight: .bold)) }.foregroundStyle(Theme.inkt).frame(width: 76, height: 76).background(Theme.limoen, in: Circle()).overlay(Circle().strokeBorder(.white, lineWidth: 3)).shadow(color: .black.opacity(0.22), radius: 10, y: 4) }
            .buttonStyle(.plain).accessibilityLabel(tr("Melden"))
    }
}
