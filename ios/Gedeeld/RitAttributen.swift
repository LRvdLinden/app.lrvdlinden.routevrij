#if os(iOS)
import ActivityKit
import AppIntents

/// Live Activity tijdens een rit. Alle teksten zijn al afgerond zoals ze in beeld staan: is er niets veranderd, dan hoeft er ook geen update.
struct RitAttributen: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        enum Fase: String, Codable { case rijden, zoekt, pauze, er }
        struct LetOp: Codable, Hashable { var icoon, tekst: String; var afstand: String?; var fel = false }   // fel: nu op letten, zoals een te hoog gemiddelde
        var fase: Fase
        /// Volgende handeling: soort en pijl zoals de server ze stuurt.
        var soort = "", pijl = "recht", kop = "", straat = ""
        var afstand = ""                        // tot de handeling
        var aankomst: Date
        var duur = "", rest = ""                // nog te gaan
        var letOp: LetOp?
    }
    let naam: String
}

/// Wat een knop buiten de app kan doen. De app vult dit bij het starten in; in de widget blijft het leeg.
enum Bediening {
    @MainActor static var rit: ((RitActie) async -> Void)?
    @MainActor static var open: ((Snel) async -> Void)?
}
enum RitActie: Sendable { case stop, pauzeer }

// LiveActivityIntent draait altijd in de app zelf, ook als die op de achtergrond staat.
struct StopRitKnop: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop de rit"
    static let isDiscoverable = false
    @MainActor func perform() async throws -> some IntentResult { await Bediening.rit?(.stop); return .result() }
}
struct PauzeRitKnop: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pauzeer de rit"
    static let isDiscoverable = false
    @MainActor func perform() async throws -> some IntentResult { await Bediening.rit?(.pauzeer); return .result() }
}
/// De knoppen in het Bedieningspaneel, op het toegangsscherm en onder de actieknop, en Hervat in de Live Activity: een LiveActivityIntent
/// mag de app niet openen, en zonder geopende app geeft iOS geen locatie meer zodra die heeft stilgelegen.
enum Snel: String, AppEnum {
    case huis, melden, meerijden, hervat
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Onderdeel van Routevrij"
    static let caseDisplayRepresentations: [Snel: DisplayRepresentation] = [.huis: "Naar huis", .melden: "Meld verkeer", .meerijden: "Meerijden", .hervat: "Rit hervatten"]
}
struct OpenSnel: OpenIntent {
    static let title: LocalizedStringResource = "Open in Routevrij"
    static let isDiscoverable = false
    @Parameter(title: "Onderdeel") var target: Snel
    init() {}
    init(_ s: Snel) { target = s }
    @MainActor func perform() async throws -> some IntentResult { await Bediening.open?(target); return .result() }
}
#endif
