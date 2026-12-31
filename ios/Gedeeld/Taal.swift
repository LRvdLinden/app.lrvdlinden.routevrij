import Foundation

/// Teksten in vier talen. De sleutel is de Nederlandse zin, met %1, %2 voor wat ingevuld wordt; de vertalingen staan in talen.json.
/// iPhone, Watch en Android gebruiken hetzelfde bestand (talen/talen.txt in de repo, verspreid door talen/verdeel.py).
enum Taal {
    static let code: String = { let c = String((Bundle.main.preferredLocalizations.first ?? "en").prefix(2)); return ["nl", "de", "fr", "en"].contains(c) ? c : "en" }()
    /// Voor tijden, getallen en namen van landen.
    static let locale: Locale = Locale.current.language.languageCode?.identifier == code ? .current : Locale(identifier: code)
    /// Voor de stem en het inspreken: een taal met land.
    static let stem: String = ["nl": "nl-NL", "de": "de-DE", "fr": "fr-FR"][code] ?? "en-GB"
    /// Waar adressen standaard gezocht worden.
    static let land: String = { let l = Locale.current.region?.identifier ?? ""; return ["NL", "BE", "DE", "LU", "FR", "AT", "CH"].contains(l) ? l : ["de": "DE", "fr": "BE"][code] ?? "NL" }()
    static let boek: [String: [String: String]] = Bundle.main.url(forResource: "talen", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([String: [String: String]].self, from: $0) } ?? [:]
}
func tr(_ nl: String, _ x: Any...) -> String {
    let t = Taal.code == "nl" ? nl : Taal.boek[nl]?[Taal.code] ?? nl
    guard !x.isEmpty else { return t }
    // in één keer, zodat een procentteken in een ingevulde naam niet nog eens wordt ingevuld
    var u = "", i = t.startIndex
    while i < t.endIndex {
        let v = t.index(after: i)
        if t[i] == "%", v < t.endIndex, let n = t[v].wholeNumberValue, n > 0, n <= x.count { u += "\(x[n - 1])"; i = t.index(after: v) } else { u.append(t[i]); i = v }
    }
    return u
}
