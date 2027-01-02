import SwiftUI

/// Kies wat je ziet: grote ronde knoppen, acht op een bladzijde, geen tekst invoeren.
struct MeldScherm: View {
    @Environment(\.dismiss) private var dicht
    @Environment(\.dynamicTypeSize) private var letters
    @State private var bezig: MeldSoort?
    @State private var limiet = false
    @State private var blad = 0
    private let keuzes = Melder.keuzes
    private var bladen: [[MeldSoort]] { stride(from: 0, to: keuzes.count, by: 8).map { Array(keuzes[$0..<min($0 + 8, keuzes.count)]) } }
    private var noot: String { keuzes.contains(.flitser) ? tr("Meld alleen als het veilig kan. Een flitser is een snelheidscontrole.") : tr("Meld alleen als het veilig kan.") }

    var body: some View {
        NavigationStack {
            GeometryReader { g in
                // bladeren alleen als acht knoppen passen; anders (liggend, iPad, grote letters) één lijst
                if limiet { snelheden }
                else if letters.isAccessibilitySize || g.size.height < 560 || g.size.width > 560 { lijst(g.size.width) }
                else {
                    VStack(spacing: 0) {
                        TabView(selection: $blad) {
                            ForEach(Array(bladen.enumerated()), id: \.offset) { i, l in
                                let rij = (g.size.height - 96) / 4
                                VStack(spacing: 0) {
                                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)], spacing: 0) { ForEach(l) { s in knop(s, min(104, rij - 44)).frame(height: rij) } }
                                    Spacer(minLength: 0)
                                }.tag(i)
                            }
                        }.tabViewStyle(.page(indexDisplayMode: .never))
                        HStack(spacing: 10) { ForEach(bladen.indices, id: \.self) { i in Circle().fill(i == blad ? Theme.tekst : Theme.grijs.opacity(0.4)).frame(width: 9, height: 9) } }.padding(.vertical, 8).accessibilityHidden(true)
                        Text(noot).font(.footnote).foregroundStyle(Theme.grijs).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).padding(.horizontal, 24).frame(height: 44)
                    }
                }
            }
            .background(Theme.grond.ignoresSafeArea()).navigationTitle(limiet ? tr("Welke snelheid geldt hier?") : tr("Melden")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if limiet { ToolbarItem(placement: .topBarLeading) { Button { limiet = false } label: { Image(systemName: "chevron.left") }.accessibilityLabel(tr("Terug")) } }
                ToolbarItem(placement: .topBarTrailing) { Button { dicht() } label: { Image(systemName: "xmark") }.accessibilityLabel(tr("Sluit")) }
            }
        }
        .sensoryFeedback(.impact, trigger: bezig)
    }
    private func lijst(_ breed: CGFloat) -> some View {
        ScrollView {
            LazyVGrid(columns: letters.isAccessibilitySize && breed < 560 ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 22) { ForEach(keuzes) { s in knop(s, 92) } }.padding(16)
            Text(noot).font(.footnote).foregroundStyle(Theme.grijs).padding(.horizontal, 20).padding(.bottom, 16)
        }
    }
    private func knop(_ s: MeldSoort, _ maat: CGFloat) -> some View {
        Button { if s == .limiet { limiet = true } else { stuur(s) } } label: {
            VStack(spacing: 7) {
                Image("verkeer_" + s.rawValue).resizable().frame(width: maat, height: maat).shadow(color: .black.opacity(0.14), radius: 5, y: 2).overlay { if bezig == s { ProgressView().controlSize(.large).tint(.white).frame(width: maat, height: maat).background(.black.opacity(0.4), in: Circle()) } }
                Text(s.naam).font(.headline).multilineTextAlignment(.center).lineLimit(letters.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7).foregroundStyle(Theme.tekst)
            }.padding(.horizontal, 6).frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(bezig != nil)
    }
    private var snelheden: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 14)], spacing: 18) {
                ForEach(MeldSoort.limieten, id: \.self) { n in
                    Button { stuur(.limiet, n) } label: {
                        Text(verbatim: "\(n)").font(.system(size: n > 99 ? 32 : 38, weight: .heavy)).foregroundStyle(Theme.inkt).frame(width: 90, height: 90).background(.white, in: Circle()).overlay { Circle().strokeBorder(Color(vast: 0xC3261C), lineWidth: 10) }
                    }.buttonStyle(.plain).disabled(bezig != nil).accessibilityLabel(Text(verbatim: "\(n) km/u"))
                }
            }.padding(20)
            Text(tr("Klopt de snelheid in de app niet? Kies wat er op het bord staat. We kijken het na en verbeteren de kaart.")).font(.footnote).foregroundStyle(Theme.grijs).padding(.horizontal, 20).padding(.bottom, 16)
        }
    }
    private func stuur(_ s: MeldSoort, _ n: Int? = nil) { bezig = s; Task { _ = await Rit.shared.meld(s, n); dicht() } }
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
