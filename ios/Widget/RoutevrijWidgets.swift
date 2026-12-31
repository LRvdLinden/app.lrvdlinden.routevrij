import SwiftUI
import WidgetKit

@main
struct RoutevrijWidgets: WidgetBundle {
    var body: some Widget {
        RitActiviteitWidget()
        if #available(iOS 18.0, *) {
            NaarHuisKnop()
            MeldKnop()
            MeerijdKnop()
        }
    }
}
