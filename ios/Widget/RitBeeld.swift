import SwiftUI

/// Afslagpijl of stand van de rit in de Live Activity. De pijl zelf staat in Gedeeld/RitVormen.swift.
struct RitPijl: View {
    let stand: RitAttributen.ContentState
    var maat: CGFloat = 52
    var kleur = Color.white

    var body: some View {
        ZStack {
            switch stand.fase {
            case .er: Finishvlagje().padding(maat * 0.04)
            case .pauze: Image(systemName: "pause.fill").font(.system(size: maat * 0.6)).foregroundStyle(Theme.limoen)
            case .zoekt: Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: maat * 0.55, weight: .bold)).foregroundStyle(kleur)
            case .rijden: RitTeken(soort: stand.soort, pijl: stand.pijl, maat: maat, kleur: kleur)
            }
        }
        .frame(width: maat, height: maat).accessibilityHidden(true)
    }
}
