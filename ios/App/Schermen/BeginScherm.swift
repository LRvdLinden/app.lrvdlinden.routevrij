import MapKit
import SwiftUI

/// Het startscherm: de kaart om je heen, met zoeken, je eigen plekken en Meerijden.
struct BeginScherm: View {
    @Environment(Staat.self) private var staat
    @Environment(\.dynamicTypeSize) private var letters
    @Environment(\.horizontalSizeClass) private var breedte
    @State private var plaatsen = Plaatsen.shared
    @State private var kaart: MapCameraPosition = .userLocation(fallback: .region(.init(center: .init(latitude: 51.3, longitude: 6.2), span: .init(latitudeDelta: 5, longitudeDelta: 5))))
    @State private var instellen: Eigen?
    @State private var i = NaviInstellingen.shared
    @State private var schuin = false
    /// Waar de kaart nu staat, om hem op dezelfde plek te kantelen.
    @State private var zicht: MapCamera?
    @State private var paneelHoog: CGFloat = 0
    @Namespace private var kaartruimte
    private enum Eigen: Identifiable { case thuis, werk; var id: Self { self } }
    private var rit: Rit { .shared }

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $kaart, scope: kaartruimte) { UserAnnotation() }
                .mapStyle(i.beginKaart == .satelliet ? .hybrid(elevation: .realistic) : .standard(elevation: .realistic, pointsOfInterest: .excludingAll, showsTraffic: false))
                .mapControls {}
                .onMapCameraChange(frequency: .onEnd) { zicht = $0.camera; schuin = $0.camera.pitch > 20 }
                .safeAreaPadding(.bottom, paneelHoog).ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: 12) {
                knoppen.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).padding(.horizontal, 14).padding(.top, 6)
                VStack(spacing: 12) { if !rit.bezig, !Meerijden.shared.aan { BerichtBalk() }
                    paneel.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { paneelHoog = $0 } }.frame(maxWidth: 620)
            }
        }
        .mapScope(kaartruimte)
        // de eerste keer dat we weten waar je bent: naar je straat, zoals in Laadvrij
        .onChange(of: staat.locatie.plek == nil) { _, leeg in if !leeg, !rit.bezig { naarMij() } }
        #if DEBUG
        .task { guard let d = Demo.scherm, d.hasPrefix("begin") else { return }; i.beginKaart = d.contains("sat") ? .satelliet : .normaal; naarMij(); try? await Task.sleep(for: .seconds(3)); if d.contains("3d") { kiesKaart(.drieD) } }
        #endif
        .sheet(item: $instellen) { e in NavigationStack { AdresInvoer(werk: e == .werk).toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Sluit")) { instellen = nil } } } } }
    }
    /// Dezelfde ronde knoppen als op de kaart van Laadvrij. Vier onder elkaar; is daar geen plaats voor, dan naast elkaar.
    private var knoppen: some View {
        ViewThatFits(in: [.horizontal, .vertical]) {
            HStack(alignment: .top) { VStack(spacing: 8) { eigen; MapCompass(scope: kaartruimte) }; Spacer(); VStack(spacing: 8) { vanKaart } }
            HStack(spacing: 8) { eigen; Spacer(minLength: 8); vanKaart }
            VStack(alignment: .trailing, spacing: 8) { HStack(spacing: 8) { vanKaart }; HStack(spacing: 8) { eigen } }.frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
    @ViewBuilder private var eigen: some View {
        RondeKnop(icoon: "gearshape", uitleg: tr("Instellingen")) { staat.venster = .instellingen }
        RondeKnop(icoon: "exclamationmark.bubble", uitleg: tr("Melden")) { staat.venster = .melden }
    }
    @ViewBuilder private var vanKaart: some View {
        RondeKnop(icoon: "arrow.triangle.turn.up.right.diamond", uitleg: tr("Navigeren of meerijden")) { staat.venster = .bestemming }
        KaartKnop(keuze: Binding(get: { i.beginKaart }, set: kiesKaart))
        RondeKnop(icoon: "location", uitleg: tr("Naar mijn locatie")) { staat.locatie.vraag { naarMij() } }
    }
    private func kiesKaart(_ s: KaartSoort) {
        i.beginKaart = s; let plat = s != .drieD
        guard let z = zicht, schuin == plat else { return }
        schuin = !plat
        withAnimation(.easeInOut(duration: 0.8)) { kaart = .camera(MapCamera(centerCoordinate: z.centerCoordinate, distance: max(500, z.distance), heading: 0, pitch: schuin ? 60 : 0)) }
    }
    private func naarMij() {
        guard staat.locatie.mag else { return }
        withAnimation { kaart = .userLocation(fallback: kaart) }
        Task {   // op straatniveau, zodra de locatie er is
            for _ in 0..<20 {
                if let p = staat.locatie.plek { withAnimation { kaart = .camera(MapCamera(centerCoordinate: p.coordinate, distance: 1900, heading: 0, pitch: i.beginKaart == .drieD ? 60 : 0)) }; return }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
    private var paneel: some View {
        VStack(spacing: 12) {
            Button { staat.venster = .bestemming } label: {
                HStack(spacing: 12) { Image(systemName: "magnifyingglass").foregroundStyle(Theme.accent); Text(tr("Waar wil je heen?")); Spacer(minLength: 0) }.font(.title3.bold()).foregroundStyle(Theme.tekst).padding(.horizontal, 18).frame(minHeight: 60).background(Theme.vlak, in: RoundedRectangle(cornerRadius: 20, style: .continuous)).contentShape(Rectangle())
            }.buttonStyle(.plain)
            // grote letters: elk woord een eigen regel
            let rijen = letters.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            rijen {
                tegel(tr("Thuis"), "house.fill", vol: plaatsen.thuis != nil) { if let p = plaatsen.thuis { rit.begin(p) } else { instellen = .thuis } }
                tegel(tr("Werk"), "briefcase.fill", vol: plaatsen.werk != nil) { if let p = plaatsen.werk { rit.begin(p) } else { instellen = .werk } }
                tegel(tr("Meerijden"), "steeringwheel", vol: true) { Meerijden.shared.start() }
            }.fixedSize(horizontal: false, vertical: true)
            if plaatsen.parkeerplek != nil { regel(tr("Loop terug naar je auto"), "figure.walk") { rit.terugNaarAuto() }.vak(8) }
            let l = Array((plaatsen.favorieten + plaatsen.recent.filter { !plaatsen.isFavoriet($0) }).prefix(plaatsen.parkeerplek == nil ? 2 : 1))
            if !l.isEmpty { VStack(spacing: 2) { ForEach(l) { p in regel(p.naam, plaatsen.isFavoriet(p) ? "star.fill" : "clock") { rit.begin(p) } } }.vak(8) }
        }
        .padding(16)
        .background { UnevenRoundedRectangle(topLeadingRadius: 32, bottomLeadingRadius: breedte == .regular ? 32 : 0, bottomTrailingRadius: breedte == .regular ? 32 : 0, topTrailingRadius: 32, style: .continuous).fill(Theme.grond).ignoresSafeArea(edges: breedte == .regular ? [] : .bottom).shadow(color: .black.opacity(0.14), radius: 18, y: -4) }
    }
    private func tegel(_ t: String, _ icoon: String, vol: Bool, _ klik: @escaping () -> Void) -> some View {
        Button(action: klik) {
            VStack(alignment: .leading, spacing: 6) { Image(systemName: vol ? icoon : "plus").font(.system(size: 20, weight: .semibold)).foregroundStyle(vol ? Theme.opKnop : Theme.accent).frame(height: 24); Text(t).font(.headline).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(vol ? Theme.opKnop : Theme.tekst) }
                .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).background(vol ? Theme.knop : Theme.vlak, in: RoundedRectangle(cornerRadius: 20, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func regel(_ t: String, _ icoon: String, _ klik: @escaping () -> Void) -> some View {
        Button(action: klik) { HStack { PlekRegel(naam: t, icoon: icoon); Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Theme.grijs).accessibilityHidden(true) }.padding(.horizontal, 6) }.buttonStyle(.plain)
    }
}
