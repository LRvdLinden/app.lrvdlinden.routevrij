import Foundation

/// Hoe je rijdt; bepaalt de route, de stem en wat er op de kaart staat.
enum Vervoer: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto, fiets, lopen
    var id: String { rawValue }
    var naam: String { switch self { case .auto: tr("Auto"); case .fiets: tr("Fiets"); case .lopen: tr("Lopen") } }
    var symbool: String { switch self { case .auto: "car.fill"; case .fiets: "bicycle"; case .lopen: "figure.walk" } }
    /// Vanaf deze snelheid (m/s) vertrouwen we de rijrichting van de gps.
    var beweegt: Double { switch self { case .auto: 3; case .fiets: 1.6; case .lopen: 0.7 } }
}
enum StemVolume: String, CaseIterable, Identifiable {
    case zacht, normaal, hard
    var id: String { rawValue }
    var naam: String { switch self { case .zacht: tr("Zacht"); case .normaal: tr("Normaal"); case .hard: tr("Hard") } }
    var sterkte: Float { switch self { case .zacht: 0.35; case .normaal: 0.7; case .hard: 1 } }
}
/// Het icoon dat jou voorstelt op de kaart. Getekend in Schermen/RitIcoon.swift.
enum RitIcoon: String, CaseIterable, Identifiable {
    case pijl, auto, stip
    var id: String { rawValue }
    var naam: String { switch self { case .pijl: tr("Pijl"); case .auto: tr("Auto"); case .stip: tr("Stip") } }
}

/// Hoe de kaart eruitziet: plat, schuin of als foto van boven.
enum KaartSoort: String, CaseIterable, Identifiable, Sendable {
    case normaal, drieD, satelliet
    var id: String { rawValue }
    var naam: String { switch self { case .normaal: tr("Normaal"); case .drieD: tr("3D"); case .satelliet: tr("Satelliet") } }
    var symbool: String { switch self { case .normaal: "map"; case .drieD: "view.3d"; case .satelliet: "globe.europe.africa.fill" } }
}

/// Alles van Instellingen > Navigatie. Blijft op dit toestel.
@MainActor @Observable
final class NaviInstellingen {
    static let shared = NaviInstellingen()

    var icoon = RitIcoon(rawValue: UserDefaults.standard.string(forKey: "navi.icoon") ?? "") ?? .pijl { didSet { zet(icoon.rawValue, "icoon") } }
    // Routes
    var geenSnelweg = NaviInstellingen.lees("geenSnelweg", false) { didSet { zet(geenSnelweg, "geenSnelweg") } }
    var geenTol = NaviInstellingen.lees("geenTol", false) { didSet { zet(geenTol, "geenTol") } }
    var geenVeer = NaviInstellingen.lees("geenVeer", false) { didSet { zet(geenVeer, "geenVeer") } }
    var rustig = NaviInstellingen.lees("rustig", false) { didSet { zet(rustig, "rustig") } }
    var omrijden = NaviInstellingen.lees("omrijden", true) { didSet { zet(omrijden, "omrijden") } }
    // Kaart
    var noordBoven = NaviInstellingen.lees("noordBoven", false) { didSet { zet(noordBoven, "noordBoven") } }
    /// De kaart onderweg, ook in CarPlay. Vroeger was dit een schakelaar voor 3D.
    var kaart = KaartSoort(rawValue: UserDefaults.standard.string(forKey: "navi.kaart") ?? "") ?? (NaviInstellingen.lees("schuin", true) ? .drieD : .normaal) { didSet { zet(kaart.rawValue, "kaart") } }
    /// De kaart waar de app mee opent.
    var beginKaart = KaartSoort(rawValue: UserDefaults.standard.string(forKey: "navi.beginKaart") ?? "") ?? .normaal { didSet { zet(beginKaart.rawValue, "beginKaart") } }
    var schuin: Bool { kaart != .normaal }
    // Stem
    var stil = NaviInstellingen.lees("stil", false) { didSet { zet(stil, "stil"); if stil { Stem.shared.stop() } } }
    var volume = StemVolume(rawValue: UserDefaults.standard.string(forKey: "navi.volume") ?? "") ?? .normaal { didSet { zet(volume.rawValue, "volume") } }
    var alleenWaarschuwen = NaviInstellingen.lees("alleenWaarschuwen", false) { didSet { zet(alleenWaarschuwen, "alleenWaarschuwen") } }
    // Waarschuwingen
    var files = NaviInstellingen.lees("files", true) { didSet { zet(files, "files") } }
    var ongevallen = NaviInstellingen.lees("ongevallen", true) { didSet { zet(ongevallen, "ongevallen") } }
    var wegwerk = NaviInstellingen.lees("wegwerk", true) { didSet { zet(wegwerk, "wegwerk") } }
    var bruggen = NaviInstellingen.lees("bruggen", true) { didSet { zet(bruggen, "bruggen") } }
    var lichten = NaviInstellingen.lees("lichten", true) { didSet { zet(lichten, "lichten") } }
    var teHard = NaviInstellingen.lees("teHard", false) { didSet { zet(teHard, "teHard") } }
    /// Flitspalen en trajectcontroles staan uit tot je de uitleg hebt gelezen en ze zelf aanzet.
    var flits = NaviInstellingen.lees("flits", false) { didSet { zet(flits, "flits") } }
    /// Trillen op de Apple Watch, voor afslagen, waarschuwingen en aankomst.
    var horloge = NaviInstellingen.lees("horloge", true) { didSet { zet(horloge, "horloge") } }
    // Tekstborden en hectometerpalen, alleen in Nederland
    var borden = BordKeuze(rawValue: UserDefaults.standard.string(forKey: "navi.borden") ?? "") ?? .belangrijk { didSet { zet(borden.rawValue, "borden") } }
    var bordStem = NaviInstellingen.lees("bordStem", true) { didSet { zet(bordStem, "bordStem") } }
    var palen = NaviInstellingen.lees("palen", true) { didSet { zet(palen, "palen") } }
    // Meldingen van anderen
    var anderen = NaviInstellingen.lees("anderen", true) { didSet { zet(anderen, "anderen") } }
    var bevestigen = NaviInstellingen.lees("bevestigen", true) { didSet { zet(bevestigen, "bevestigen") } }

    /// Zoals bij de eerste start.
    func standaard() {
        icoon = .pijl; geenSnelweg = false; geenTol = false; geenVeer = false; rustig = false; omrijden = true; noordBoven = false; kaart = .drieD; beginKaart = .normaal; stil = false; volume = .normaal; alleenWaarschuwen = false
        files = true; ongevallen = true; wegwerk = true; bruggen = true; lichten = true; teHard = false; flits = false; horloge = true; anderen = true; bevestigen = true
    }
    private static func lees(_ k: String, _ anders: Bool) -> Bool { UserDefaults.standard.object(forKey: "navi." + k) as? Bool ?? anders }
    private func zet(_ v: Any, _ k: String) { UserDefaults.standard.set(v, forKey: "navi." + k) }

    /// Wat de route moet mijden, in de woorden van de server.
    var vermijd: [String] { (geenSnelweg ? ["snelweg"] : []) + (geenTol ? ["tol"] : []) + (geenVeer ? ["veer"] : []) }
    /// Verandert er iets aan de routes, dan vragen we nieuwe.
    var routeSleutel: String { vermijd.joined() + (rustig ? "rustig" : "") }
    /// Wil de gebruiker dit soort melding zien en horen?
    func toont(_ m: NaviMelding) -> Bool {
        if m.gebruiker == true, !anderen { return false }
        switch m.soort {
        case "file": return files
        case "ongeval", "pech", "obstakel", "zicht", "glad", "dier", "persoon", "wegdek": return ongevallen
        case "werk": return wegwerk
        case "brug": return bruggen
        case "flitspaal", "roodlicht", "traject", "flitser": return flits      // bij Meerijden staan ze tussen het verkeer
        default: return true        // kruis, dicht en hulpdienst altijd
        }
    }
}
