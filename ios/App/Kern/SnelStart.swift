import MapKit
import SwiftUI

/// Knoppen buiten de app: Bedieningspaneel, actieknop en Live Activity.
@MainActor
enum SnelStart {
    static func start() {
        Bediening.rit = { await doe($0) }
        Bediening.open = { await open($0) }
        RitActiviteit.shared.start()
        RoutevrijShortcuts.updateAppShortcutParameters()
    }
    static func doe(_ a: RitActie) async {
        switch a { case .stop: Rit.shared.stop(); case .pauzeer: Rit.shared.pauzeer() }
        await RitActiviteit.shared.klaar()
    }
    static func open(_ s: Snel) async {
        let staat = Staat.shared, rit = Rit.shared
        switch s {
        case .huis: staat.open(url: URL(string: "routevrij://naar/huis")!)
        case .melden: staat.open(url: URL(string: "routevrij://melden")!)
        case .meerijden:
            if rit.fase == .rijden { return }      // je krijgt de waarschuwingen al
            if rit.bezig { rit.stop() }
            staat.open(url: URL(string: "routevrij://meerijden")!)
        case .hervat:
            // heeft iOS de app intussen gesloten, dan gaat de bewaarde rit verder
            if rit.gepauzeerd { rit.hervat() } else if !rit.bezig, let b = Rit.bewaard { rit.verder(b) }
        }
    }
}
