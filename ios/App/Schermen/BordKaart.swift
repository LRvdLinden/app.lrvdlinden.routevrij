import CoreLocation
import SwiftUI

/// Het tekstbord dat eraan komt: het echte beeld van nu, met ernaast wat het voor jou betekent.
struct BordKaart: View {
    let bord: NaviBord, over: Double
    /// De regel met jouw route.
    var mijn: Int?
    var body: some View {
        let b = bord.plaatje, breed = b.map { $0.size.width > $0.size.height * 2.6 } ?? false
        VStack(alignment: .leading, spacing: 10) {
            if breed { scherm(b); uitleg }
            else { HStack(alignment: .top, spacing: 12) { scherm(b); uitleg } }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(bord.letOp ? Theme.bezetKlein : Theme.tekst)
        .background(bord.letOp ? Theme.bezetVlak : Theme.vlak, in: RoundedRectangle(cornerRadius: 24, style: .continuous)).shadow(color: .black.opacity(0.14), radius: 10, y: 4)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(kop). \(bord.zin ?? bord.regels.joined(separator: ", "))")
    }
    private var kop: String { over > 30 ? tr("Bord over %1", NaviTekst.afstand(over)) : tr("Bord") }
    @ViewBuilder private func scherm(_ b: UIImage?) -> some View {
        Group {
            if let b { Image(uiImage: b).resizable().interpolation(.none).aspectRatio(contentMode: .fit).frame(maxWidth: b.size.width > b.size.height * 2.6 ? .infinity : 142, maxHeight: 96) }
            else { VStack(alignment: .leading, spacing: 1) { ForEach(bord.regels, id: \.self) { Text($0).font(.system(size: 14, weight: .semibold, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.5) } }.foregroundStyle(Color(red: 1, green: 0.86, blue: 0.55)).frame(maxWidth: 150, alignment: .leading) }
        }.padding(6).background(.black, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
    private var uitleg: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(kop).font(.subheadline.weight(.semibold)).foregroundStyle(bord.letOp ? Theme.bezetTekst : Theme.grijs)
            if bord.letOp, let z = bord.zin { Text(z).font(.headline).fixedSize(horizontal: false, vertical: true).lineLimit(4).minimumScaleFactor(0.8) }
            else if !bord.tijden.isEmpty {
                ForEach(Array(bord.tijden.prefix(3).enumerated()), id: \.offset) { i, t in
                    HStack(spacing: 6) { Text(t.weg.isEmpty ? t.naar : t.weg).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 4); Text(t.min.map { "\($0) min" } ?? "-").monospacedDigit() }
                        .font(.subheadline.weight(.bold)).foregroundStyle(i == mijn ? Theme.inkt : Theme.tekst).padding(.horizontal, 9).padding(.vertical, 5).background(i == mijn ? Theme.limoen : Theme.grond, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension HectoBord { init(_ p: HectoPaal, maat: CGFloat = 1) { self.init(weg: p.weg, zijde: p.zijde, getal: p.getal, letter: p.letter, maat: maat) } }

/// Het paaltje tijdens het rijden. Tikken opent "Waar ben ik?".
struct PaalKnop: View {
    let paal: HectoPaal; let klik: () -> Void
    var body: some View { Button(action: klik) { HectoBord(paal).shadow(color: .black.opacity(0.18), radius: 6, y: 3).frame(minHeight: 44) }.buttonStyle(.plain).accessibilityHint(tr("Waar ben ik?")) }
}

/// Waar sta ik precies? Voor pech of een noodgeval. Werkt zonder internet; je plek gaat nergens heen tot je hem zelf deelt.
struct WaarBenIk: View {
    /// Eigen venster met een sluitknop, of een scherm binnen een ander venster.
    var los = true
    @Environment(\.dismiss) private var dicht
    @State private var paal: HectoPaal?
    @State private var plek: CLLocationCoordinate2D?
    @State private var ver = 0.0
    @State private var fout = 0.0
    /// De laatste rijrichting: die zegt ook na het stoppen nog aan welke kant je staat.
    @State private var koers: Double? = Rit.shared.fase == .rijden ? Rit.shared.koers : Meerijden.shared.aan ? Meerijden.shared.koers : nil
    private var telefoon: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    var body: some View {
        if los { NavigationStack { inhoud.toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Sluit")) { dicht() } } } } } else { inhoud }
    }
    private var inhoud: some View {
        Group {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 12) {
                        if let p = paal {
                            Button { Stem.shared.zeg(voorlezen(p), waarschuwing: true) } label: { HectoBord(p, maat: 2.3) }.buttonStyle(.plain).accessibilityHint(tr("Lees voor"))
                            VStack(spacing: 3) {
                                Text([p.weg, p.richting].compactMap { $0 }.joined(separator: ", ")).font(.headline)
                                if !p.gemeente.isEmpty { Text(tr("Gemeente %1", p.gemeente)).foregroundStyle(Theme.grijs) }
                                if ver > 90 { Text(tr("Deze paal staat %1 bij je vandaan", NaviTekst.afstand(ver))).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.bezetTekst) }
                            }.multilineTextAlignment(.center)
                        } else if plek != nil { Image(systemName: "location.fill").font(.system(size: 34, weight: .semibold)).foregroundStyle(Theme.accent); Text(tr("Er is geen hectometerpaal bij je in de buurt.")).font(.headline).multilineTextAlignment(.center) }
                        else { ProgressView(); Text(tr("Je locatie zoeken")).font(.headline) }
                        if let c = plek { Text(verbatim: coordinaten(c)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.grijs).textSelection(.enabled); if fout > 40 { Text(tr("Je locatie klopt nu op ongeveer %1", NaviTekst.afstand(fout))).font(.subheadline).foregroundStyle(Theme.bezetTekst) } }
                    }.padding(18).frame(maxWidth: .infinity).background(Theme.vlak, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    HStack(spacing: 10) {
                        if telefoon { Link(destination: URL(string: "tel:112")!) { Text(tr("Bel 112")).font(.headline).frame(maxWidth: .infinity, minHeight: 54).foregroundStyle(.white).background(Color(red: 0.76, green: 0.11, blue: 0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous)) } }
                        if let c = plek { ShareLink(item: delen(c)) { Text(tr("Deel mijn plek")).font(.headline).lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity, minHeight: 54).foregroundStyle(Theme.opKnop).background(Theme.knop, in: RoundedRectangle(cornerRadius: 18, style: .continuous)) } }
                    }.buttonStyle(.plain)
                    if let c = plek { WaarExtra(plek: c) }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(tr("Pech op de snelweg?")).font(.headline)
                        Text(tr("Zet je alarmlichten aan, stap rechts uit en wacht achter de vangrail. Noem aan de telefoon de weg, het nummer en links of rechts."))
                        Text(tr("Bel 112 bij acuut gevaar of als je op een open spitsstrook staat."))
                        // het nummer van Rijkswaterstaat helpt alleen in Nederland
                        if paal != nil { Text(tr("Is het op een andere manier onveilig, bel dan Rijkswaterstaat.")) }
                        if telefoon, paal != nil { Link(destination: URL(string: "tel:08008002")!) { Label { Text(verbatim: "0800-8002") } icon: { Image(systemName: "phone.fill") }.font(.headline).frame(minHeight: 44) } }
                    }.font(.subheadline).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Theme.vlak, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }.foregroundStyle(Theme.tekst).padding(16)
            }
            .tint(Theme.accent).background(Theme.grond.ignoresSafeArea()).navigationTitle(tr("Waar ben ik?")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Sluit")) { dicht() } } }
        }
        .task {
            Staat.shared.locatie.vraag(); await Palen.shared.wacht()
            #if DEBUG
            if Demo.scherm == "naviwaar" { zet(CLLocation(latitude: 51.37414, longitude: 5.52009), 329); return }
            #endif
            // op een paar meter nauwkeurig: anders staat de paal aan de verkeerde kant van de weg
            do { for try await u in CLLocationUpdate.liveUpdates(.automotiveNavigation) { if let l = u.location { zet(l, l.speed > 2 && l.course >= 0 ? l.course : nil) } } } catch {}
        }
    }
    private func zet(_ l: CLLocation, _ k: Double?) {
        if let k { koers = k }; let c = l.coordinate
        fout = l.horizontalAccuracy; plek = c; paal = Palen.shared.bij(c, koers: koers) ?? Palen.shared.bij(c, koers: koers, straal: 1000); ver = paal.map { Spoor.meters(c, $0.punt) } ?? 0
    }
    private func coordinaten(_ c: CLLocationCoordinate2D) -> String { String(format: "%.5f, %.5f", c.latitude, c.longitude) }
    private func voorlezen(_ p: HectoPaal) -> String { tr("Je bent bij hectometerpaal %1. Gemeente %2.", p.gesproken, p.gemeente) }
    private func delen(_ c: CLLocationCoordinate2D) -> String {
        let kaart = String(format: "https://maps.apple.com/?ll=%.5f,%.5f&q=%.5f,%.5f", c.latitude, c.longitude, c.latitude, c.longitude)
        guard let p = paal, ver <= 90 else { return tr("Ik ben hier:") + " " + kaart }
        return tr("Ik ben bij hectometerpaal %1 (gemeente %2).", p.naam, p.gemeente) + " " + kaart
    }
}
