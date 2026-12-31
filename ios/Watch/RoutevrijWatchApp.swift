import SwiftUI

@main
struct RoutevrijWatchApp: App {
    @State private var staat = WatchStaat.shared
    var body: some Scene { WindowGroup { Begin().environment(staat).environment(\.locale, Taal.locale).tint(Theme.limoen) } }
}

struct Begin: View {
    @Environment(\.scenePhase) private var fase
    @State private var rit = WatchRit.shared
    var body: some View {
        Group { if let b = rit.bericht { RitWatch(bericht: b) } else { NavigationStack { NaarScherm() } } }
            .alert(rit.fout ?? "", isPresented: Binding(get: { rit.fout != nil }, set: { if !$0 { rit.fout = nil } })) { Button(tr("Oké")) {} }
            .task(id: fase) {
                guard fase == .active else { return }
                #if DEBUG
                if UserDefaults.standard.string(forKey: "scherm") != nil { return }
                #endif
                rit.volg(); await rit.vraagStand()
            }
    }
}
