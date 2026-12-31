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
    private enum Eigen: Identifiable { case thuis, werk; var id: Self { self } }
    private var rit: Rit { .shared }

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $kaart) { UserAnnotation() }.mapStyle(.standard(pointsOfInterest: .excludingAll)).mapControls { MapCompass() }.ignoresSafeArea().accessibilityHidden(true)
            VStack(spacing: 12) {
                RondeKnop(icoon: "gearshape.fill", uitleg: tr("Instellingen")) { staat.venster = .instellingen }
                RondeKnop(icoon: "location.fill", uitleg: tr("Naar mijn locatie")) { staat.locatie.vraag { withAnimation { kaart = .userLocation(fallback: .automatic) } } }
                RondeKnop(icoon: "exclamationmark.bubble.fill", uitleg: tr("Melden")) { staat.venster = .melden }
                Spacer()
            }.frame(maxWidth: .infinity, alignment: .trailing).padding(.horizontal, 16).padding(.top, 8)
            VStack(spacing: 12) { if !rit.bezig, !Meerijden.shared.aan { BerichtBalk() }; paneel }.frame(maxWidth: 620)
        }
        .sheet(item: $instellen) { e in NavigationStack { AdresInvoer(werk: e == .werk).toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Sluit")) { instellen = nil } } } } }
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
