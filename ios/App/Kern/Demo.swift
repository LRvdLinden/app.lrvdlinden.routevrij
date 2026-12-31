#if DEBUG
import Foundation

/// Voorbeeldschermen voor schermafbeeldingen: start de app met `-scherm begin|navi|navifile|…`. Zit niet in de App Store-versie.
enum Demo { static let scherm = UserDefaults.standard.string(forKey: "scherm") }
#endif
