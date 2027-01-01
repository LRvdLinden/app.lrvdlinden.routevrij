import CoreLocation
import MapKit

struct Vondst: Identifiable, Sendable { let plek: Plek; let adres: String; var id: String { plek.id } }

/// Zoeken op adres, plaats of bedrijf, voor CarPlay en voor andere apps die Routevrij om een route vragen.
extension HectoPaal {
    var plek: Plek { .adres(naam, lat, lon) }
    var onderschrift: String { [richting, gemeente.isEmpty ? nil : tr("gemeente %1", gemeente)].compactMap { $0 }.joined(separator: ", ") }
    var vondst: Vondst { Vondst(plek: plek, adres: onderschrift) }
}

@MainActor enum Zoeken {
    static func zoek(_ t: String) async -> [Vondst] {
        if Palen.vraag(t) != nil { await Palen.shared.wacht(); let p = Palen.shared.zoek(t); if !p.isEmpty { return p.map(\.vondst) } }
        let q = MKLocalSearch.Request(); q.naturalLanguageQuery = t; q.resultTypes = [.address, .pointOfInterest]
        q.region = .init(center: Staat.shared.locatie.plek?.coordinate ?? .init(latitude: 52.2, longitude: 5.4), latitudinalMeters: 300_000, longitudinalMeters: 300_000)
        guard let r = try? await MKLocalSearch(request: q).start() else { return [] }
        return uit(r.mapItems)
    }
    /// Bedrijven en voorzieningen om je heen, dichtbij eerst.
    static func rond(_ s: [MKPointOfInterestCategory]) async -> [Vondst] {
        guard let p = Staat.shared.locatie.plek else { return [] }
        for straal in [4000.0, 15_000] {
            let q = MKLocalPointsOfInterestRequest(center: p.coordinate, radius: straal); q.pointOfInterestFilter = MKPointOfInterestFilter(including: s)
            if let r = try? await MKLocalSearch(request: q).start(), !r.mapItems.isEmpty {
                return uit(r.mapItems).sorted { meters(p.coordinate.latitude, p.coordinate.longitude, $0.plek.lat, $0.plek.lon) < meters(p.coordinate.latitude, p.coordinate.longitude, $1.plek.lat, $1.plek.lon) }
            }
        }
        return []
    }
    private static func uit(_ l: [MKMapItem]) -> [Vondst] {
        var gezien: Set<String> = []
        return l.compactMap { m in
            let c = m.placemark.coordinate, plaats = m.placemark.locality ?? "", kort = m.name ?? m.placemark.title ?? tr("Bestemming")
            // bij een adres hoort de plaats: er zijn veel Kerkstraten
            let naam = m.pointOfInterestCategory == nil && !plaats.isEmpty && !kort.localizedCaseInsensitiveContains(plaats) ? "\(kort), \(plaats)" : kort
            let straat = [m.placemark.thoroughfare, m.placemark.subThoroughfare].compactMap { $0 }.joined(separator: " ")
            let adres = naam != kort || (straat.isEmpty && kort == plaats) ? "" : [straat, plaats].filter { !$0.isEmpty && $0 != kort }.joined(separator: ", ")
            return gezien.insert(naam + adres).inserted ? Vondst(plek: .adres(naam, c.latitude, c.longitude), adres: adres) : nil
        }
    }
    /// "Navigeer naar Kerkstraat 5 in Apeldoorn" wordt "Kerkstraat 5 in Apeldoorn".
    nonisolated static func schoon(_ t: String) -> String {
        var s = t.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
        for v in ["ik wil graag naar ", "ik wil naar ", "ik moet naar ", "navigeer mij naar ", "navigeer me naar ", "navigeer naar ", "breng mij naar ", "breng me naar ", "rijd naar ", "rij naar ", "ga naar ", "zoek naar ", "zoek ", "naar ",
                  "ich möchte nach ", "ich will nach ", "navigiere nach ", "navigiere zu ", "navigiere zur ", "navigiere zum ", "fahr nach ", "fahr zu ", "bring mich nach ", "bring mich zu ", "suche ", "nach ", "zur ", "zum ",
                  "je veux aller à ", "je vais à ", "navigue vers ", "va à ", "emmène-moi à ", "cherche ", "vers ",
                  "i want to go to ", "navigate to ", "take me to ", "drive to ", "go to ", "search for ", "find "] where s.lowercased().hasPrefix(v) { s = String(s.dropFirst(v.count)); break }
        return s
    }
}

/// Is Routevrij de standaard navigatie-app, dan sturen iOS en andere apps een route als geo-navigation-adres (Apple, iOS 18.4 in de EU).
@MainActor enum GeoLink {
    static func open(_ url: URL) -> Bool {
        guard url.scheme == "geo-navigation" else { return false }
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func alle(_ n: String) -> [String] { q.filter { $0.name == n }.compactMap { $0.value?.replacingOccurrences(of: "+", with: " ") }.filter { !$0.isEmpty } }
        guard let naar = (alle("destination") + alle("coordinate") + alle("address")).first else { Staat.shared.venster = .bestemming; return true }
        let langs = alle("waypoint"); Staat.shared.sluit()
        Task {
            guard let doel = await plek(naar) else { Melder.shared.toon(tr("We kunnen %1 niet vinden.", naar)); return }
            var stops: [Plek] = []; for s in langs { if let p = await plek(s) { stops.append(p) } }
            Rit.shared.begin(doel, via: stops)
        }
        return true
    }
    private static func plek(_ t: String) async -> Plek? {
        let d = t.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
        if d.count == 2, let la = d[0], let lo = d[1], abs(la) <= 90, abs(lo) <= 180 {
            let m = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: la, longitude: lo)).first
            return .adres([m?.name, m?.locality].compactMap { $0 }.joined(separator: ", ").isEmpty ? tr("Gekozen plek") : [m?.name, m?.locality].compactMap { $0 }.joined(separator: ", "), la, lo)
        }
        return await Zoeken.zoek(t).first?.plek
    }
}
