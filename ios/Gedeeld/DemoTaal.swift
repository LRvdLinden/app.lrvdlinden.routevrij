#if DEBUG
import Foundation

/// Alleen voor schermafbeeldingen: teksten die in het echt van de server komen (landen.php) of die de gebruiker zelf typt, in de taal van de app.
enum DemoTaal {
    static let boek: [String: [String: String]] = [
        "Sla rechtsaf": ["de": "Bieg rechts ab", "fr": "Tournez à droite", "en": "Turn right"],
        "Sla linksaf": ["de": "Bieg links ab", "fr": "Tournez à gauche", "en": "Turn left"],
        "Sla flauw linksaf": ["de": "Bieg leicht links ab", "fr": "Tournez légèrement à gauche", "en": "Turn slightly left"],
        "Houd rechts aan": ["de": "Halte dich rechts", "fr": "Serrez à droite", "en": "Keep right"],
        "Houd links aan": ["de": "Halte dich links", "fr": "Serrez à gauche", "en": "Keep left"],
        "Neem afslag 19": ["de": "Nimm die Ausfahrt 19", "fr": "Prenez la sortie 19", "en": "Take exit 19"],
        "Neem afslag 8": ["de": "Nimm die Ausfahrt 8", "fr": "Prenez la sortie 8", "en": "Take exit 8"],
        "Neem afslag 13": ["de": "Nimm die Ausfahrt 13", "fr": "Prenez la sortie 13", "en": "Take exit 13"],
        "Neem de eerste afslag": ["de": "Nimm die erste Ausfahrt", "fr": "Prenez la première sortie", "en": "Take the first exit"],
        "Neem de tweede afslag": ["de": "Nimm die zweite Ausfahrt", "fr": "Prenez la deuxième sortie", "en": "Take the second exit"],
        "Neem de derde afslag": ["de": "Nimm die dritte Ausfahrt", "fr": "Prenez la troisième sortie", "en": "Take the third exit"],
        "Vertrek": ["de": "Losfahren", "fr": "Départ", "en": "Set off"],
        "Je bent er": ["de": "Du bist da", "fr": "Vous êtes arrivé", "en": "You have arrived"],
        "Pechgeval op de vluchtstrook": ["de": "Pannenfahrzeug auf dem Seitenstreifen", "fr": "Véhicule en panne sur la bande d'arrêt d'urgence", "en": "Broken-down vehicle on the hard shoulder"],
        "Rijstrook dicht": ["de": "Fahrstreifen gesperrt", "fr": "Voie fermée", "en": "Lane closed"],
        "Ongeval": ["de": "Unfall", "fr": "Accident", "en": "Accident"],
        "Wegwerkzaamheden": ["de": "Baustelle", "fr": "Travaux", "en": "Roadworks"],
        "Langzaam verkeer": ["de": "Zähfließender Verkehr", "fr": "Circulation ralentie", "en": "Slow traffic"],
        "Oma en opa": ["de": "Oma und Opa", "fr": "Papi et mamie", "en": "Gran and grandad"],
        "Naar het strand": ["de": "An den Strand", "fr": "À la plage", "en": "To the beach"],
    ]
    static func zin(_ nl: String) -> String { boek[nl]?[Taal.code] ?? nl }
    /// Vervangt de koppen en verkeersteksten in een voorbeeldantwoord van de server.
    static func antwoord(_ json: String) -> String {
        guard Taal.code != "nl" else { return json }
        return boek.keys.reduce(json) { j, k in ["kop", "tekst"].reduce(j) { $0.replacingOccurrences(of: "\"\($1)\":\"\(k)\"", with: "\"\($1)\":\"\(zin(k))\"") } }
    }
}
#endif
