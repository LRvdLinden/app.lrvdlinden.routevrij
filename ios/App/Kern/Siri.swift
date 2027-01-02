import AppIntents
import CoreLocation
import MapKit
import UIKit

// MARK: Navigeren

/// Fouten in gewone taal; Siri leest ze voor.
enum SiriFout: Error, CustomLocalizedStringResourceConvertible {
    case geenThuis, geenWerk, geenRit, geenAuto, geenLocatie, nietGevonden(String), nietGemeld, tekst(String)
    var tekst: String {
        switch self {
        case .geenThuis: tr("Je hebt nog geen thuisadres. Stel het in bij Instellingen, Navigatie.")
        case .geenWerk: tr("Je hebt nog geen werkadres. Stel het in bij Instellingen, Navigatie.")
        case .geenRit: tr("Er loopt nu geen navigatie.")
        case .geenAuto: tr("Je hebt nog geen parkeerplek bewaard")
        case .geenLocatie: tr("We weten niet waar je bent. Zet je locatie aan.")
        case .nietGevonden(let a): tr("Ik kan %1 niet vinden.", a)
        case .nietGemeld: tr("Melden lukt nu niet. Probeer het zo nog eens.")
        case .tekst(let t): t
        }
    }
    var localizedStringResource: LocalizedStringResource { "\(tekst)" }
}
/// Een al vertaalde zin voor Siri.
private func zegt(_ t: String) -> IntentDialog { "\(t)" }

enum VastePlaats: String, AppEnum {
    case huis, werk
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Plaats"
    static let caseDisplayRepresentations: [VastePlaats: DisplayRepresentation] = [.huis: DisplayRepresentation(title: "huis", synonyms: ["thuis"]), .werk: DisplayRepresentation(title: "werk", synonyms: ["mijn werk"])]
}
enum RitOpdracht: String, AppEnum {
    case stop, pauzeer, hervat
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Opdracht"
    static let caseDisplayRepresentations: [RitOpdracht: DisplayRepresentation] = [.stop: "Stop", .pauzeer: "Pauzeer", .hervat: "Hervat"]
}
extension MeldSoort: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Soort melding"
    static let caseDisplayRepresentations: [MeldSoort: DisplayRepresentation] = [
        .flitser: "flitser", .file: "file", .ongeval: DisplayRepresentation(title: "ongeval", synonyms: ["ongeluk"]), .pech: DisplayRepresentation(title: "stilstaande auto", synonyms: ["auto met pech"]),
        .obstakel: DisplayRepresentation(title: "voorwerp op de weg", synonyms: ["obstakel"]), .zicht: DisplayRepresentation(title: "slecht zicht", synonyms: ["mist"]), .glad: DisplayRepresentation(title: "gladde weg", synonyms: ["gladheid"]),
        .flitspaal: "flitspaal", .werk: DisplayRepresentation(title: "werkzaamheden", synonyms: ["wegwerkzaamheden"]), .wegdek: DisplayRepresentation(title: "slecht wegdek", synonyms: ["gat in de weg"]),
        .dier: DisplayRepresentation(title: "dier op de weg", synonyms: ["dier"]), .persoon: DisplayRepresentation(title: "persoon op de weg", synonyms: ["iemand op de weg"]), .spookrijder: "spookrijder",
        .limiet: "maximumsnelheid", .verkeerscamera: "verkeerscamera"]
}

@MainActor enum SiriRit {
    static func klok(_ d: Date) -> String { d.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Taal.locale)) }

    /// Zoekt de route en vertrekt meteen: wie het aan Siri vraagt, kan meestal niet tikken.
    static func rijd(_ p: Plek) async throws -> Date {
        Staat.shared.rijd(p)
        try await vertrek()
        return Rit.shared.aankomst
    }
    static func vertrek() async throws {
        let r = Rit.shared, tot = Date.now + 22       // Siri geeft een opdracht ongeveer een halve minuut
        while Date.now < tot {
            switch r.fase {
            case .fout(let t): throw SiriFout.tekst(t)
            case .kiezen: r.start()
            case .rijden: return
            case .uit, .er: throw SiriFout.geenRit
            case .zoeken: break
            }
            if r.fase == .rijden { return }
            try await Task.sleep(for: .milliseconds(300))
        }
        throw SiriFout.tekst(tr("De route laat op zich wachten. Kijk in Routevrij of hij er al is."))
    }
    static func plek() async -> CLLocation? {
        let l = Staat.shared.locatie; l.stop(); l.start()      // opnieuw aanzetten geeft meteen een verse plek
        for _ in 0..<20 where (l.plek?.timestamp.timeIntervalSinceNow ?? -.infinity) < -60 { try? await Task.sleep(for: .milliseconds(300)) }
        return l.plek
    }
    static func zoek(_ t: String) async -> [Plek] {
        let q = MKLocalSearch.Request(); q.naturalLanguageQuery = t; q.resultTypes = [.address, .pointOfInterest]
        if let p = Staat.shared.locatie.plek { q.region = .init(center: p.coordinate, latitudinalMeters: 300_000, longitudinalMeters: 300_000) }
        guard let r = try? await MKLocalSearch(request: q).start() else { return [] }
        var gezien: Set<String> = []
        return r.mapItems.compactMap { m in
            let c = m.placemark.coordinate, n = m.name ?? t, w = m.placemark.locality ?? ""
            let naam = w.isEmpty || n.localizedCaseInsensitiveContains(w) ? n : "\(n), \(w)"
            return gezien.insert(naam).inserted ? Plek.adres(naam, c.latitude, c.longitude) : nil
        }
    }
}

struct NaarPlaatsIntent: AppIntent {
    static let title: LocalizedStringResource = "Navigeer naar huis of werk"
    static let description = IntentDescription("Start de navigatie naar je thuis- of werkadres.")
    static let openAppWhenRun = true
    @Parameter(title: "Plaats", requestValueDialog: "Naar huis of naar werk?") var plaats: VastePlaats
    static var parameterSummary: some ParameterSummary { Summary("Navigeer naar \(\.$plaats)") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let p = plaats == .huis ? Plaatsen.shared.thuis : Plaatsen.shared.werk else { throw plaats == .huis ? SiriFout.geenThuis : SiriFout.geenWerk }
        let er = SiriRit.klok(try await SiriRit.rijd(p))
        return .result(dialog: zegt(plaats == .huis ? tr("Op weg naar huis. Je bent er om %1.", er) : tr("Op weg naar je werk. Je bent er om %1.", er)))
    }
}

struct NaarAdresIntent: AppIntent {
    static let title: LocalizedStringResource = "Navigeer naar een adres"
    static let description = IntentDescription("Zoekt een adres of plaats en start de navigatie.")
    static let openAppWhenRun = true
    @Parameter(title: "Adres", requestValueDialog: "Waar wil je heen?") var adres: String
    static var parameterSummary: some ParameterSummary { Summary("Navigeer naar \(\.$adres)") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let l = Array(await SiriRit.zoek(adres).prefix(4))
        guard var p = l.first else { throw SiriFout.nietGevonden(adres) }
        if l.count > 1 {
            let k = try await $adres.requestDisambiguation(among: l.map(\.naam), dialog: "Welke bedoel je?")
            p = l.first { $0.naam == k } ?? p
        }
        let er = SiriRit.klok(try await SiriRit.rijd(p))
        return .result(dialog: zegt(tr("Op weg naar %1. Je bent er om %2.", p.naam, er)))
    }
}

struct RitOpdrachtIntent: AppIntent, ForegroundContinuableIntent {
    static let title: LocalizedStringResource = "Stop, pauzeer of hervat de navigatie"
    static let description = IntentDescription("Bedient de rit die nu loopt.")
    @Parameter(title: "Opdracht", requestValueDialog: "Stoppen, pauzeren of hervatten?") var opdracht: RitOpdracht
    static var parameterSummary: some ParameterSummary { Summary("\(\.$opdracht) de navigatie") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let r = Rit.shared
        // heeft iOS de app tijdens de pauze gesloten, dan gaat de bewaarde rit verder
        if opdracht == .hervat, !r.bezig, let b = Rit.bewaard {
            if UIApplication.shared.applicationState != .active { try await requestToContinueInForeground(zegt(tr("Ik open Routevrij, dan gaan we verder."))) }
            r.verder(b); return .result(dialog: zegt(tr("We gaan verder.")))
        }
        guard r.bezig else { throw SiriFout.geenRit }
        switch opdracht {
        case .stop: await SnelStart.doe(.stop); return .result(dialog: zegt(tr("De navigatie is gestopt.")))
        case .pauzeer: guard r.fase == .rijden else { throw SiriFout.geenRit }; await SnelStart.doe(.pauzeer); return .result(dialog: zegt(tr("De navigatie staat op pauze.")))
        case .hervat:
            guard r.fase == .rijden else { throw SiriFout.geenRit }
            // op de achtergrond geeft iOS geen locatie meer na een pauze
            if UIApplication.shared.applicationState != .active { try await requestToContinueInForeground(zegt(tr("Ik open Routevrij, dan gaan we verder."))) }
            r.hervat(); return .result(dialog: zegt(tr("We gaan verder.")))
        }
    }
}

struct HoeLaatIntent: AppIntent {
    static let title: LocalizedStringResource = "Hoe laat ben ik er?"
    static let description = IntentDescription("Vertelt hoe laat je aankomt en hoe ver je nog moet.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Date> {
        let r = Rit.shared
        guard r.fase == .rijden else { throw SiriFout.geenRit }
        let duur = SiriTekst.duur(r.restSeconden), ver = NaviTekst.gesproken(r.restMeters)
        return .result(value: r.aankomst, dialog: zegt(r.gepauzeerd ? tr("De navigatie staat op pauze. Je moet nog %1 rijden, %2.", duur, ver) : tr("Je bent er om %1. Dat is nog %2, %3.", SiriRit.klok(r.aankomst), duur, ver)))
    }
}
enum SiriTekst {
    static func duur(_ s: Int) -> String {
        let m = max(1, Int((Double(s) / 60).rounded())), u = m / 60, r = m % 60, min = r == 1 ? tr("1 minuut") : tr("%1 minuten", r)
        return u == 0 ? min : r == 0 ? tr("%1 uur", u) : tr("%1 uur en %2", u, min)
    }
}

struct MeldIntent: AppIntent {
    static let title: LocalizedStringResource = "Meld iets op de weg"
    static let description = IntentDescription("Meldt een file, ongeval, stilstaande auto of iets anders op de plek waar je nu rijdt.")
    @Parameter(title: "Soort", requestValueDialog: "Wat wil je melden?") var soort: MeldSoort
    static var parameterSummary: some ParameterSummary { Summary("Meld \(\.$soort)") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard await Rit.shared.meld(soort) else { throw Melder.shared.bericht.map { SiriFout.tekst($0) } ?? SiriFout.nietGemeld }
        return .result(dialog: zegt(tr("Dank je, gemeld.")))
    }
}

struct NaarAutoIntent: AppIntent {
    static let title: LocalizedStringResource = "Loop terug naar mijn auto"
    static let description = IntentDescription("Wijst je lopend de weg naar je parkeerplek.")
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard Plaatsen.shared.parkeerplek != nil else { throw SiriFout.geenAuto }
        Rit.shared.terugNaarAuto(); try await SiriRit.vertrek()
        return .result(dialog: zegt(tr("Je auto is %1 lopen.", SiriTekst.duur(Rit.shared.restSeconden))))
    }
}

struct MeerijdenIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Meerijden"
    static let description = IntentDescription("Rijdt mee zonder route en waarschuwt je voor verkeer.")
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        if Rit.shared.fase == .rijden { return .result(dialog: zegt(tr("Je rit loopt al. Daarin waarschuw ik je ook."))) }
        if Rit.shared.bezig { Rit.shared.stop() }
        Meerijden.shared.start()
        return .result(dialog: zegt(tr("Ik rijd met je mee.")))
    }
}

/// De vertalingen van de zinnen staan in AppShortcuts.xcstrings.
struct RoutevrijShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NaarPlaatsIntent(), phrases: ["Navigeer naar \(\.$plaats) met \(.applicationName)", "Breng me naar \(\.$plaats) met \(.applicationName)", "Rijd naar \(\.$plaats) met \(.applicationName)"], shortTitle: "Naar huis of werk", systemImageName: "house")
        AppShortcut(intent: NaarAdresIntent(), phrases: ["Navigeer met \(.applicationName)", "Navigeer naar een adres met \(.applicationName)", "Start navigatie met \(.applicationName)"], shortTitle: "Navigeer naar een adres", systemImageName: "location.north.fill")
        AppShortcut(intent: RitOpdrachtIntent(), phrases: ["\(\.$opdracht) navigatie met \(.applicationName)", "\(\.$opdracht) de navigatie van \(.applicationName)", "\(\.$opdracht) de rit met \(.applicationName)"], shortTitle: "Rit bedienen", systemImageName: "pause.circle")
        AppShortcut(intent: HoeLaatIntent(), phrases: ["Hoe laat ben ik er met \(.applicationName)", "Vraag \(.applicationName) hoe laat ik er ben", "Hoe ver is het nog met \(.applicationName)"], shortTitle: "Hoe laat ben ik er?", systemImageName: "clock")
        AppShortcut(intent: MeldIntent(), phrases: ["Meld een \(\.$soort) met \(.applicationName)", "Meld \(\.$soort) met \(.applicationName)", "Meld iets op de weg met \(.applicationName)"], shortTitle: "Meld iets op de weg", systemImageName: "exclamationmark.bubble")
        AppShortcut(intent: NaarAutoIntent(), phrases: ["Loop terug naar mijn auto met \(.applicationName)", "Waar staat mijn auto met \(.applicationName)"], shortTitle: "Terug naar mijn auto", systemImageName: "figure.walk")
        AppShortcut(intent: MeerijdenIntent(), phrases: ["Rijd mee met \(.applicationName)", "Start meerijden met \(.applicationName)"], shortTitle: "Meerijden", systemImageName: "car")
    }
    static let shortcutTileColor: ShortcutTileColor = .purple
}
