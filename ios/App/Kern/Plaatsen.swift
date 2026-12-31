import CoreLocation

/// Een route die je met een naam bewaart.
struct BewaardeRoute: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var naam: String
    let doel: Plek
    var stops: [Plek] = []
    var vervoer: Vervoer = .auto
}

/// Je eigen plekken voor navigatie. Ze staan alleen op dit toestel.
@MainActor @Observable
final class Plaatsen {
    static let shared = Plaatsen()

    var thuis: Plek? = Winkel.lees("navi.thuis") { didSet { Winkel.zet("navi.thuis", thuis) } }
    var werk: Plek? = Winkel.lees("navi.werk") { didSet { Winkel.zet("navi.werk", werk) } }
    /// Straat en plaats bij Thuis en Werk, want de plek zelf heet "Thuis" of "Werk".
    var thuisAdres: String = Winkel.lees("navi.thuisAdres") ?? "" { didSet { Winkel.zet("navi.thuisAdres", thuisAdres) } }
    var werkAdres: String = Winkel.lees("navi.werkAdres") ?? "" { didSet { Winkel.zet("navi.werkAdres", werkAdres) } }
    /// De losse velden, zodat je het adres later kunt wijzigen.
    var thuisVelden: AdresVelden? = Winkel.lees("navi.thuisVelden") { didSet { Winkel.zet("navi.thuisVelden", thuisVelden) } }
    var werkVelden: AdresVelden? = Winkel.lees("navi.werkVelden") { didSet { Winkel.zet("navi.werkVelden", werkVelden) } }
    func wis(werk w: Bool) { if w { werk = nil; werkAdres = ""; werkVelden = nil } else { thuis = nil; thuisAdres = ""; thuisVelden = nil } }
    private(set) var recent: [Plek] = Winkel.lees("navi.recent") ?? [] { didSet { Winkel.zet("navi.recent", recent) } }
    private(set) var favorieten: [Plek] = Winkel.lees("navi.favorieten") ?? [] { didSet { Winkel.zet("navi.favorieten", favorieten) } }
    var routes: [BewaardeRoute] = Winkel.lees("navi.routes") ?? [] { didSet { Winkel.zet("navi.routes", routes) } }
    /// Waar je auto staat.
    var parkeerplek: Plek? = Winkel.lees("navi.parkeerplek") { didSet { Winkel.zet("navi.parkeerplek", parkeerplek) } }
    var parkeerTijd: Date? = Winkel.lees("navi.parkeerTijd") { didSet { Winkel.zet("navi.parkeerTijd", parkeerTijd) } }

    func isFavoriet(_ p: Plek) -> Bool { favorieten.contains { $0.id == p.id } }
    func wissel(_ p: Plek) { if isFavoriet(p) { favorieten.removeAll { $0.id == p.id } } else { favorieten = Array(([p] + favorieten).prefix(30)) } }
    func weg(favoriet i: IndexSet) { favorieten.remove(atOffsets: i) }
    func weg(recent i: IndexSet) { recent.remove(atOffsets: i) }
    func wisRecent() { recent = [] }
    /// Thuis, werk en de auto hebben een eigen plek in de lijst en komen niet nog eens bij Recent.
    func onthoud(_ p: Plek) {
        guard ![Plek.thuisId, Plek.werkId, Plek.autoId].contains(p.id) else { return }
        recent = Array(([p] + recent.filter { $0.id != p.id }).prefix(12))
    }
    func parkeer(lat: Double, lon: Double) { parkeerplek = Plek(id: Plek.autoId, naam: tr("Je auto"), lat: lat, lon: lon); parkeerTijd = .now }
    func wisAlles() { wis(werk: true); wis(werk: false); recent = []; favorieten = []; routes = []; vergeetAuto() }
    func vergeetAuto() { parkeerplek = nil; parkeerTijd = nil }
}

extension Plek {
    var punt: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    static let thuisId = "thuis", werkId = "werk", autoId = "auto"
    /// Een adres of bedrijf. Het nummer volgt uit de plek, zodat dezelfde plek maar één keer in een lijst staat.
    static func adres(_ naam: String, _ lat: Double, _ lon: Double) -> Plek { Plek(id: String(format: "adres:%.5f,%.5f", lat, lon), naam: naam, lat: lat, lon: lon) }
}
