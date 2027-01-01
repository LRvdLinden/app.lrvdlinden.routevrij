import SwiftUI

/// De rit op de Watch: de afslag, daarna wat er nog rest met de knoppen, daarna alle komende afslagen.
struct RitWatch: View {
    let bericht: RitBericht
    @State private var blad = 0

    var body: some View {
        switch bericht.fase {
        case .pauze: Pauze(bericht: bericht)
        case .er, .uit: Aangekomen(bericht: bericht)
        case .rijden:
            TabView(selection: $blad) {
                Nu(bericht: bericht).tag(0)
                Rest(bericht: bericht).tag(1)
                if !bericht.hierna.isEmpty { Hierna(bericht: bericht).tag(2) }
                if let p = bericht.paal, p.count == 4 { Waar(paal: p, gemeente: bericht.gemeente ?? "").tag(3) }
            }
            .tabViewStyle(.verticalPage)
            #if DEBUG
            .onAppear { blad = ["ritrest": 1, "ritlijst": 2, "ritwaar": 3][UserDefaults.standard.string(forKey: "scherm") ?? ""] ?? 0 }
            #endif
        }
    }
}
private func klok(_ d: Date) -> String { d.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Taal.locale)) }
private let zacht = Color(vast: 0xC4BCD9)

/// Kijkt elke vijf seconden of het laatste bericht nog vers is. Een oude afslag is erger dan geen afslag.
private struct Vers<V: View>: View {
    @ViewBuilder let inhoud: () -> V
    @State private var rit = WatchRit.shared
    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { t in
            if rit.isOud(t.date) {
                VStack(spacing: 10) {
                    if rit.vraagt { ProgressView(); Text(tr("Even kijken bij je iPhone")).font(.headline) }
                    else {
                        Image(systemName: "iphone.slash").font(.system(size: 34, weight: .semibold)).foregroundStyle(Theme.oranje).accessibilityHidden(true)
                        Text(tr("Geen verbinding met je iPhone")).font(.headline)
                        Text(tr("Kijk op je iPhone voor de volgende afslag.")).font(.footnote).foregroundStyle(zacht)
                    }
                }
                .multilineTextAlignment(.center).padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else { inhoud() }
        }
    }
}

private struct Nu: View {
    let bericht: RitBericht
    @State private var rit = WatchRit.shared
    @Environment(\.isLuminanceReduced) private var gedimd

    var body: some View {
        Vers {
            if let w = rit.groot { Groot(letOp: w) }
            else if bericht.zoekt { VStack(spacing: 10) { ProgressView(); Text(tr("Nieuwe route zoeken")).font(.headline) }.frame(maxWidth: .infinity, maxHeight: .infinity) }
            else {
                // wat niet past, valt weg: eerst de opdracht (de pijl zegt hetzelfde), dan de tweede regel van de weg
                ViewThatFits(in: .vertical) { afslag(2, kop: true); afslag(1, kop: true); afslag(1, kop: false); afslag(1, kop: false, onder: false) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.horizontal, 4)
                    .accessibilityElement(children: .ignore).accessibilityLabel(voorlezen)
            }
        }
        .containerBackground(gedimd ? Color.black.gradient : (rit.groot == nil ? Theme.vrijVlak : Theme.bezetVlak).gradient, for: .tabView)
    }
    private func afslag(_ regels: Int, kop: Bool, onder: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                RitTeken(soort: bericht.soort, pijl: bericht.pijl, maat: 58, kleur: gedimd ? zacht : .white)
                Text(ritAfstand(Double(rit.meters))).font(.groot(38, .largeTitle)).foregroundStyle(gedimd ? zacht : Theme.limoen).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText())
            }
            if kop || bericht.weg.isEmpty { Text(bericht.kop).font(.headline).foregroundStyle(bericht.weg.isEmpty ? .white : zacht).lineLimit(bericht.weg.isEmpty ? 2 : 1).minimumScaleFactor(0.8) }
            if !bericht.weg.isEmpty { Text(bericht.weg).font(.title3.weight(.bold)).lineLimit(regels).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true) }
            if !bericht.stroken.isEmpty, !gedimd { Stroken(stroken: bericht.stroken) }
            Spacer(minLength: 0)
            if onder {
                if let w = bericht.letOp, !gedimd { regel(w) }
                Text(tr("Aankomst %1", klok(bericht.aankomst))).font(.footnote.weight(.semibold)).foregroundStyle(zacht)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func regel(_ w: RitBericht.LetOp) -> some View {
        Label { Text(w.meters.map { "\(ritAfstand(Double($0))): \(w.tekst)" } ?? w.tekst).lineLimit(1).minimumScaleFactor(0.7) } icon: { Image(systemName: w.icoon) }
            .font(.footnote.weight(.semibold)).foregroundStyle(Theme.oranje)
    }
    private var voorlezen: String {
        [tr("Over %1", ritAfstand(Double(rit.meters))), bericht.kop, bericht.weg, bericht.baan ?? "", bericht.letOp?.tekst ?? "", tr("Aankomst %1", klok(bericht.aankomst))].filter { !$0.isEmpty }.joined(separator: ". ")
    }
}

/// Het hectometerpaaltje waar je bent, om door te geven bij pech of een ongeval.
private struct Waar: View {
    let paal: [String], gemeente: String
    var body: some View {
        Vers {
            VStack(spacing: 8) {
                HectoBord(weg: paal[0], zijde: paal[1], getal: paal[2], letter: paal[3], maat: 1.45)
                if !gemeente.isEmpty { Text(gemeente).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }
                Link(destination: URL(string: "tel:112")!) { Text(tr("Bel 112")).font(.headline).frame(maxWidth: .infinity, minHeight: 40).foregroundStyle(.white).background(Color(red: 0.76, green: 0.11, blue: 0.16), in: Capsule()) }.buttonStyle(.plain)
            }.padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Een nieuwe waarschuwing, vijf seconden groot in beeld.
private struct Groot: View {
    let letOp: RitBericht.LetOp
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: letOp.icoon).font(.system(size: 40, weight: .semibold)).foregroundStyle(Theme.oranje).frame(height: 48).accessibilityHidden(true)
            if let m = letOp.meters { Text(tr("Over %1", ritAfstand(Double(m)))).font(.groot(32, .largeTitle)).foregroundStyle(Theme.bezetTekst).lineLimit(1).minimumScaleFactor(0.5) }
            Text(letOp.tekst).font(.title3.weight(.bold)).lineLimit(3).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(.horizontal, 4).accessibilityElement(children: .combine)
    }
}

private struct Stroken: View {
    let stroken: [RitBericht.Strook]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(stroken.enumerated()), id: \.offset) { _, l in
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(l.g ? Theme.limoen : .white.opacity(0.14))
                    ForEach(l.p, id: \.self) { x in
                        let deze = l.g && (l.k ?? l.p.first) == x
                        RitBocht(soort: x).stroke(l.g ? Theme.inkt.opacity(deze || l.p.count == 1 ? 1 : 0.28) : .white.opacity(0.7), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)).frame(width: 20, height: 20)
                    }
                }.frame(maxWidth: 46).frame(height: 32)
            }
        }
    }
}

private struct Rest: View {
    let bericht: RitBericht
    @State private var rit = WatchRit.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ritDuur(bericht.seconden)).font(.groot(32, .largeTitle)).foregroundStyle(Theme.limoen).lineLimit(1).minimumScaleFactor(0.5)
                    Text(tr("%1, aankomst %2", ritAfstand(Double(bericht.rest)), klok(bericht.aankomst))).font(.footnote)
                    Text(bericht.doel).font(.footnote).foregroundStyle(zacht).lineLimit(1)
                }.accessibilityElement(children: .combine)
                if let w = bericht.letOp {
                    HStack(spacing: 8) {
                        Image(systemName: w.icoon).foregroundStyle(Theme.oranje).accessibilityHidden(true)
                        VStack(alignment: .leading) { Text(w.tekst).font(.footnote.weight(.semibold)); if let m = w.meters { Text(tr("Over %1", ritAfstand(Double(m)))).font(.footnote).foregroundStyle(Theme.bezetKlein) } }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(8).background(Theme.bezetVlak, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).accessibilityElement(children: .combine)
                }
                Knop(tekst: tr("Pauze"), icoon: "pause.fill", opdracht: .pauze)
                StopKnop()
            }
            .padding(.horizontal, 4)
        }
    }
}

private struct Hierna: View {
    let bericht: RitBericht
    @State private var rit = WatchRit.shared
    var body: some View {
        Vers {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Hierna")).font(.headline).foregroundStyle(Theme.limoen).accessibilityAddTraits(.isHeader)
                    ForEach(Array(bericht.hierna.enumerated()), id: \.offset) { _, s in
                        HStack(alignment: .top, spacing: 10) {
                            RitTeken(soort: s.soort, pijl: s.pijl, maat: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(ritAfstand(Double(rit.meters + s.verder))).font(.headline)
                                Text(s.weg.isEmpty ? s.kop : s.weg).font(.footnote).foregroundStyle(zacht).lineLimit(2)
                            }
                        }.accessibilityElement(children: .ignore).accessibilityLabel(tr("Over %1, %2 %3", ritAfstand(Double(rit.meters + s.verder)), s.kop, s.weg))
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
        }
    }
}

private struct Pauze: View {
    let bericht: RitBericht
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { Image(systemName: "pause.fill").foregroundStyle(Theme.limoen).accessibilityHidden(true); Text(tr("Gepauzeerd")).lineLimit(1).minimumScaleFactor(0.6) }.font(.groot(24, .title2))
                Text(tr("Je rit naar %1 blijft bewaard.", bericht.doel)).font(.footnote).foregroundStyle(zacht)
                Knop(tekst: tr("Hervat"), icoon: "play.fill", opdracht: .hervat, vol: true)
                StopKnop()
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
        }
    }
}
private struct Aangekomen: View {
    let bericht: RitBericht
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Finishvlagje().frame(width: 72, height: 72).accessibilityHidden(true)
                Text(tr("Je bent er")).font(.groot(28, .title)).foregroundStyle(Theme.limoen)
                Text(bericht.doel).font(.footnote).foregroundStyle(zacht).multilineTextAlignment(.center).lineLimit(2)
                Button(tr("Klaar")) { WatchRit.shared.sluit() }.buttonStyle(.borderedProminent).foregroundStyle(Theme.inkt).padding(.top, 4)
            }.frame(maxWidth: .infinity).padding(.horizontal, 4)
        }
    }
}

private struct Knop: View {
    let tekst: String, icoon: String, opdracht: RitBericht.Opdracht
    var vol = false
    @State private var rit = WatchRit.shared
    var body: some View {
        let knop = Button { Task { await rit.doe(opdracht) } } label: {
            HStack { if rit.bezig == opdracht.rawValue { ProgressView().frame(width: 20, height: 20) } else { Image(systemName: icoon) }; Text(tekst) }.frame(maxWidth: .infinity)
        }.disabled(rit.bezig != nil)
        if vol { knop.buttonStyle(.borderedProminent).foregroundStyle(Theme.inkt) } else { knop }
    }
}
private struct StopKnop: View {
    @State private var rit = WatchRit.shared
    @State private var zeker = false
    var body: some View {
        Button(role: .destructive) { zeker = true } label: { Label(tr("Stop"), systemImage: "xmark").frame(maxWidth: .infinity) }.disabled(rit.bezig != nil)
            .confirmationDialog(tr("Stop de rit?"), isPresented: $zeker, titleVisibility: .visible) {
                Button(tr("Stop de rit"), role: .destructive) { Task { await rit.doe(.stop) } }
                Button(tr("Rijd door"), role: .cancel) {}
            }
    }
}

// MARK: Starten vanaf de Watch

struct NaarScherm: View {
    @Environment(WatchStaat.self) private var staat
    @State private var rit = WatchRit.shared
    var body: some View {
        List {
            Section {
                if staat.plaatsen.contains("thuis") { rij(tr("Thuis"), "house.fill", "thuis") }
                if staat.plaatsen.contains("werk") { rij(tr("Werk"), "briefcase.fill", "werk") }
            } footer: {
                Text(staat.plaatsen.count == 2 ? tr("De rit start op je iPhone. Houd hem bij je.") : tr("Vul je adressen in op je iPhone, bij Instellingen, Navigatie."))
            }
        }
        .navigationTitle(tr("Navigeren"))
    }
    private func rij(_ naam: String, _ icoon: String, _ id: String) -> some View {
        Button { Task { await rit.doe(.start, naar: id) } } label: {
            HStack(spacing: 10) {
                if rit.bezig == id { ProgressView().frame(width: 32, height: 32) } else { Image(systemName: icoon).foregroundStyle(Theme.inkt).frame(width: 32, height: 32).background(Theme.limoen, in: Circle()).accessibilityHidden(true) }
                Text(rit.bezig == id ? tr("Route zoeken") : naam).font(.headline).lineLimit(2)
            }
        }.disabled(rit.bezig != nil)
    }
}
