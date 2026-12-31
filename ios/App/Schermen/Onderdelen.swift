import SwiftUI

struct Knop: ButtonStyle {
    var stil = false
    @Environment(\.isEnabled) private var aan
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.headline).lineLimit(1).minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: 54).padding(.horizontal, 10)
            .foregroundStyle(!aan ? Theme.grijs : stil ? Theme.vrijKlein : Theme.opKnop)
            .background(!aan ? Theme.lijn : stil ? Theme.vrijVlak : Theme.knop, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(c.isPressed ? 0.97 : 1).animation(.spring(duration: 0.25), value: c.isPressed)
    }
}

extension View {
    /// Echt glas op iOS 26, anders doorschijnend materiaal.
    @ViewBuilder func glas<S: Shape>(_ vorm: S) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) { glassEffect(.regular.interactive(), in: vorm) }
        else { background(.regularMaterial, in: vorm).shadow(color: .black.opacity(0.14), radius: 12, y: 4) }
        #else
        background(.regularMaterial, in: vorm).shadow(color: .black.opacity(0.14), radius: 12, y: 4)
        #endif
    }
    func vak(_ ruimte: CGFloat = 16) -> some View { padding(ruimte).frame(maxWidth: .infinity, alignment: .leading).background(Theme.vlak, in: RoundedRectangle(cornerRadius: 22, style: .continuous)) }
}

struct RondeKnop: View {
    let icoon: String; let uitleg: String; var actief = false; let klik: () -> Void
    var body: some View {
        Button(action: klik) {
            Image(systemName: icoon).font(.system(size: 18, weight: .semibold)).frame(width: 48, height: 48)
                .foregroundStyle(actief ? Theme.opKnop : Theme.tekst)
                .background { if actief { Circle().fill(Theme.knop) } }
        }
        .buttonStyle(.plain).glas(Circle()).accessibilityLabel(uitleg).accessibilityAddTraits(actief ? .isSelected : [])
    }
}

struct AppInfoFooter: View {
    @ScaledMetric(relativeTo: .body) private var maat: CGFloat = 64
    private let info = Bundle.main.infoDictionary ?? [:]
    var body: some View {
        VStack(spacing: 6) {
            Image("AppIconDisplay").resizable().scaledToFit().frame(width: maat, height: maat)
                .clipShape(RoundedRectangle(cornerRadius: maat * 0.2237, style: .continuous)).padding(.bottom, 8).accessibilityHidden(true)
            Text(verbatim: tr("Versie: %1 (%2)", info["CFBundleShortVersionString"] as? String ?? "–", info["CFBundleVersion"] as? String ?? "–"))
            Text(verbatim: "© \(String(Calendar.current.component(.year, from: .now))) \(info["CFBundleDisplayName"] as? String ?? "Routevrij")")
        }
        .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 24).accessibilityElement(children: .combine)
    }
}
