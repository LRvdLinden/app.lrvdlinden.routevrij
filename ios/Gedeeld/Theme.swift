import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension Color {
    init(light: UInt32, dark: UInt32) {
        func rgb(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
        }
        let (lr, lg, lb) = rgb(light), (dr, dg, db) = rgb(dark)
        #if os(watchOS)
        _ = (lr, lg, lb)   // watchOS is altijd donker
        self.init(red: dr, green: dg, blue: db)
        #else
        self.init(UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: dr, green: dg, blue: db, alpha: 1)
            : UIColor(red: lr, green: lg, blue: lb, alpha: 1) })
        #endif
    }
    init(vast hex: UInt32) { self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) }
}

/// Huisstijl van Routevrij: paars met limoen, bezet is warm oranje.
enum Theme {
    static let paars = Color(vast: 0x5B2CC9), limoen = Color(vast: 0xCDF24E), inkt = Color(vast: 0x1C1533)
    static let oranje = Color(vast: 0xFF9A4D), bruin = Color(vast: 0x9A3F00)
    static let accent = Color(light: 0x5B2CC9, dark: 0xB79CF7)
    static let knop = Color(light: 0x5B2CC9, dark: 0xCDF24E), opKnop = Color(light: 0xFFFFFF, dark: 0x1C1533)
    static let grond = Color(light: 0xF6F4FB, dark: 0x120C24), vlak = Color(light: 0xFFFFFF, dark: 0x201838)
    static let tekst = Color(light: 0x1C1533, dark: 0xF3F0FB), grijs = Color(light: 0x5C5670, dark: 0xB4ACC9), lijn = Color(light: 0xE3DEEF, dark: 0x352B52)
    static let vrijVlak = Color(light: 0xE2D8FB, dark: 0x3A2280), vrijGrond = Color(light: 0xC9BAF3, dark: 0x2A1863), vrijTekst = Color(light: 0x5B2CC9, dark: 0xCDF24E), vrijKlein = Color(light: 0x3B2A6B, dark: 0xE2D8FB)
    static let bezetVlak = Color(light: 0xFFE6D1, dark: 0x4A2A12), bezetGrond = Color(light: 0xF7CDAA, dark: 0x351C0A), bezetTekst = Color(light: 0x9A3F00, dark: 0xFFB27A), bezetKlein = Color(light: 0x5C3413, dark: 0xE9C6A9)
    static let kast = Color(light: 0x1C1533, dark: 0x0D0819), kabel = Color(light: 0x9A3F00, dark: 0xD9732B)
}

extension Font {
    static func groot(_ maat: CGFloat, _ stijl: Font.TextStyle = .title) -> Font { .custom("BricolageRoutevrij-Bold", size: maat, relativeTo: stijl) }
}
