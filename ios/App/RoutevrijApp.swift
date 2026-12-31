import SwiftUI

@main
struct RoutevrijApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @AppStorage("ui.weergave") private var weergave: AppearanceSetting = .system
    @State private var staat = Staat.shared
    init() { SnelStart.start() }
    var body: some Scene {
        WindowGroup { Hoofd().environment(staat).environment(\.locale, Taal.locale).tint(Theme.accent).preferredColorScheme(weergave.colorScheme) }
    }
}

enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String { switch self { case .system: tr("Automatisch"); case .light: tr("Licht"); case .dark: tr("Donker") } }
    var colorScheme: ColorScheme? { switch self { case .system: nil; case .light: .light; case .dark: .dark } }
}

struct Hoofd: View {
    @Environment(Staat.self) private var staat
    @Environment(\.scenePhase) private var fase
    @AppStorage("onboarding.done") private var klaar = false
    @State private var splash = true
    @State private var onderbroken: BewaardeRit?
    #if DEBUG
    private let demo = Demo.scherm != nil
    private let welkom = Demo.scherm == "welkom"
    #else
    private let demo = false
    private let welkom = false
    #endif
    private var rit: Rit { .shared }
    private var mee: Meerijden { .shared }

    var body: some View {
        @Bindable var staat = staat
        ZStack {
            BeginScherm()
            if welkom || (!klaar && !demo) { Welkom { withAnimation { klaar = true } }.transition(.opacity).zIndex(3) }
            if mee.aan { MeerijdenScherm().transition(.move(edge: .bottom).combined(with: .opacity)).zIndex(1) }
            if rit.bezig { RitScherm().transition(.move(edge: .bottom).combined(with: .opacity)).zIndex(1) }
            if splash { Splash().transition(.opacity).zIndex(4) }
        }
        .animation(.spring(duration: 0.45), value: rit.bezig).animation(.spring(duration: 0.45), value: mee.aan)
        .sheet(item: $staat.venster) { v in
            switch v {
            case .bestemming: Bestemming()
            case .melden: MeldScherm().presentationDetents([.large]).presentationCornerRadius(32)
            case .instellingen: Instellingen()
            }
        }
        .alert(tr("Verder met je rit naar %1?", onderbroken?.doel.naam ?? ""), isPresented: Binding(get: { onderbroken != nil }, set: { if !$0 { onderbroken = nil } }), presenting: onderbroken) { b in
            Button(tr("Verder")) { rit.verder(b) }
            Button(tr("Stop"), role: .cancel) { Rit.bewaard = nil }
        }
        #if DEBUG
        .task { DemoRit.start(Demo.scherm) }
        .sheet(isPresented: Binding(get: { !splash && ["naviinst", "naviinst2", "naviadres", "privacy"].contains(Demo.scherm ?? "") }, set: { _ in })) {
            NavigationStack {
                switch Demo.scherm {
                case "privacy": PrivacyScherm()
                case "naviadres": AdresInvoer(werk: false)
                case "naviinst2": NaviInstellingenScherm(sluitbaar: true).defaultScrollAnchor(.bottom)
                default: NaviInstellingenScherm(sluitbaar: true)
                }
            }
        }
        #endif
        .onChange(of: rit.bezig) { if rit.bezig { onderbroken = nil } }
        .onOpenURL { staat.open(url: $0) }
        .reviewPrompt(isCalm: klaar && !splash && !rit.bezig && !mee.aan && onderbroken == nil && staat.venster == nil)
        .task {
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(.easeOut(duration: 0.3)) { splash = false }
            #if DEBUG
            if Demo.scherm == "instellingen" { staat.venster = .instellingen }
            #endif
            if !demo, klaar, !rit.bezig, !mee.aan { onderbroken = Rit.bewaard }
        }
        .task(id: fase) { if fase == .active { if !demo { staat.locatie.start() } } else { staat.locatie.stop() } }
    }
}

/// De pijl uit het icoon, getekend op een raster van 512.
struct Merkpijl: View {
    var pijl = Color.white, stip = Theme.limoen, stippen = 3
    var body: some View {
        Canvas { c, m in
            let s = m.width / 512; func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var v = Path(); v.move(to: p(256, 78)); v.addLine(to: p(386, 316)); v.addQuadCurve(to: p(372, 330), control: p(394, 336)); v.addLine(to: p(256, 291)); v.addLine(to: p(140, 330)); v.addQuadCurve(to: p(126, 316), control: p(118, 336)); v.closeSubpath()
            c.fill(v, with: .color(pijl)); c.stroke(v, with: .color(pijl), style: StrokeStyle(lineWidth: 22 * s, lineJoin: .round))
            for (i, (y, r, o)) in [(356.0, 27.0, 1.0), (414, 19, 0.75), (458, 12, 0.5)].enumerated() where i < stippen { c.fill(Path(ellipseIn: CGRect(x: (256 - r) * s, y: (y - r) * s, width: 2 * r * s, height: 2 * r * s)), with: .color(stip.opacity(o))) }
        }.aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }
}
/// Sluit aan op het startscherm: de pijl komt omhoog en laat zijn spoor achter.
private struct Splash: View {
    @State private var n = 0
    @Environment(\.accessibilityReduceMotion) private var rustig
    var body: some View {
        ZStack { Theme.paars; Merkpijl(stippen: rustig ? 3 : n).frame(width: 260).offset(y: rustig || n > 0 ? 0 : 40) }.ignoresSafeArea().accessibilityHidden(true)
            .task { for i in 1...3 { withAnimation(.spring(duration: 0.3, bounce: 0.3)) { n = i }; try? await Task.sleep(for: .milliseconds(140)) } }
    }
}
