import AppIntents
import SwiftUI
import WidgetKit

// Knoppen voor het Bedieningspaneel (iOS 18). Ze openen de app meteen op de goede plek.

@available(iOS 18.0, *)
struct NaarHuisKnop: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.lrvdlinden.routevrij.huis") { ControlWidgetButton(action: OpenSnel(.huis)) { Label(tr("Naar huis"), systemImage: "house.fill") } }
            .displayName("Naar huis").description("Zoekt de route naar huis.")
    }
}
@available(iOS 18.0, *)
struct MeldKnop: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.lrvdlinden.routevrij.melden") { ControlWidgetButton(action: OpenSnel(.melden)) { Label(tr("Meld verkeer"), systemImage: "exclamationmark.bubble.fill") } }
            .displayName("Meld verkeer").description("Meld een file, ongeval of iets anders op de weg.")
    }
}
@available(iOS 18.0, *)
struct MeerijdKnop: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.lrvdlinden.routevrij.meerijden") { ControlWidgetButton(action: OpenSnel(.meerijden)) { Label(tr("Meerijden"), systemImage: "car.fill") } }
            .displayName("Meerijden").description("Waarschuwt je voor verkeer, ook zonder route.")
    }
}
