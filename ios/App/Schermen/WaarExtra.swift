import CoreLocation
import SwiftUI

/// De belofte van Routevrij, ook hier: dit scherm vraagt niets aan een server.
struct WaarExtra: View {
    let plek: CLLocationCoordinate2D
    var body: some View {
        Label(tr("Dit werkt zonder internet. Je plek blijft op je telefoon tot je hem zelf deelt."), systemImage: "lock.fill").font(.subheadline)
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Theme.vrijVlak, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
