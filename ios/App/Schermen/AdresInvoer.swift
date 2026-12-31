import Contacts
import MapKit
import SwiftUI

/// Het adres van Thuis of Werk, in losse velden. Staat alleen op dit toestel.
struct AdresVelden: Codable, Hashable, Sendable {
    var straat = "", nummer = "", plaats = "", land = Taal.land
    static let landen = ["NL", "BE", "DE", "LU", "FR", "AT", "CH", "DK", "IT", "ES", "PL", "CZ", "SE", "NO", "GB"]
    static func naam(_ land: String) -> String { Taal.locale.localizedString(forRegionCode: land) ?? land }

    private static func schoon(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
    var netjes: AdresVelden { AdresVelden(straat: Self.schoon(straat), nummer: Self.schoon(nummer), plaats: Self.schoon(plaats), land: land) }
    var compleet: Bool { let n = netjes; return !n.straat.isEmpty && !n.nummer.isEmpty && !n.plaats.isEmpty }
    /// Zoals we het tonen: "Lindelaan 12, Apeldoorn", met het land erbij buiten Nederland.
    var regel: String { let n = netjes; return "\(n.straat) \(n.nummer), \(n.plaats)" + (land == "NL" ? "" : ", \(Self.naam(land))") }
    var post: CNPostalAddress {
        let n = netjes, a = CNMutablePostalAddress()
        a.street = "\(n.straat) \(n.nummer)"; a.city = n.plaats; a.country = Self.naam(land); a.isoCountryCode = land
        return a
    }
    /// Klopt het gevonden huisnummer? "12a", "12 A" en "12-A" zijn hetzelfde. Kent Apple de toevoeging niet, dan telt het nummer zelf.
    static func zelfdeNummer(_ gevraagd: String, _ gevonden: String?) -> Bool {
        guard let gevonden else { return false }
        let cijfers: (String) -> String = { String($0.drop { !$0.isNumber }.prefix { $0.isNumber }) }
        let a = cijfers(gevraagd)
        return !a.isEmpty && a == cijfers(gevonden)
    }
}

/// Vul Thuis of Werk in met straat, huisnummer en plaats, en controleer de plek op de kaart.
struct AdresInvoer: View {
    let werk: Bool
    @Environment(\.dismiss) private var dicht
    @State private var plaatsen = Plaatsen.shared
    @State private var velden = AdresVelden()
    @State private var gevonden: Vondst?
    @State private var fout: String?
    @State private var bezig = false
    @State private var bewaard = 0
    @FocusState private var veld: Veld?
    private enum Veld { case straat, nummer, plaats }
    private struct Vondst: Equatable { let lat: Double; let lon: Double; let regel: String; let zeker: Bool }
    private var magTypen: Bool { Rit.shared.magTypen }
    private var naam: String { werk ? tr("Werk") : tr("Thuis") }
    private var nu: Plek? { werk ? plaatsen.werk : plaatsen.thuis }
    private var nuAdres: String { werk ? plaatsen.werkAdres : plaatsen.thuisAdres }

    var body: some View {
        Form {
            Section {
                TextField(tr("Straat"), text: $velden.straat).focused($veld, equals: .straat).textContentType(.streetAddressLine1).submitLabel(.next).onSubmit { veld = .nummer }
                TextField(tr("Huisnummer"), text: $velden.nummer).focused($veld, equals: .nummer).keyboardType(.numbersAndPunctuation).autocorrectionDisabled().submitLabel(.next).onSubmit { veld = .plaats }
                TextField(tr("Plaats"), text: $velden.plaats).focused($veld, equals: .plaats).textContentType(.addressCity).submitLabel(.search).onSubmit { zoek() }
                Picker(tr("Land"), selection: $velden.land) { ForEach(AdresVelden.landen, id: \.self) { Text(AdresVelden.naam($0)).tag($0) } }
            } footer: { Text(magTypen ? tr("Dit adres blijft op dit toestel. Apple zoekt de plek erbij.") : tr("Een adres invullen kan als je stilstaat.")) }.disabled(!magTypen)
            if let g = gevonden { controle(g) } else {
                Section {
                    Button(action: zoek) { HStack { Text(tr("Adres zoeken")).font(.headline); if bezig { Spacer(); ProgressView() } }.frame(maxWidth: .infinity, minHeight: 34, alignment: .leading) }.disabled(!velden.compleet || bezig)
                } footer: { if let fout { Text(fout).foregroundStyle(Theme.tekst) } }
            }
            Section {
                NavigationLink { Bestemming(soort: werk ? .werk : .thuis, los: false) } label: { Label(tr("Zoek in één keer"), systemImage: "magnifyingglass") }
                if nu != nil { Button(tr("Verwijderen"), role: .destructive) { wis() } }
            } header: { if nu != nil, !nuAdres.isEmpty { Text(nuAdres).textCase(nil) } }
        }
        .scrollContentBackground(.hidden).background(Theme.grond).navigationTitle(naam).navigationBarTitleDisplayMode(.inline)
        .onAppear { velden = (werk ? plaatsen.werkVelden : plaatsen.thuisVelden) ?? velden }
        .onChange(of: velden) { gevonden = nil; fout = nil }
        .sensoryFeedback(.success, trigger: bewaard)
    }

    private func controle(_ g: Vondst) -> some View {
        let punt = CLLocationCoordinate2D(latitude: g.lat, longitude: g.lon)
        return Section {
            Map(initialPosition: .region(.init(center: punt, latitudinalMeters: 350, longitudinalMeters: 350)), interactionModes: [.zoom, .pan]) {
                Marker(naam, systemImage: werk ? "briefcase.fill" : "house.fill", coordinate: punt).tint(Theme.accent)
            }.frame(height: 190).listRowInsets(EdgeInsets()).id("\(g.lat),\(g.lon)")
            if !g.zeker { Label(tr("We vinden de straat wel, maar dit huisnummer niet.") + " " + tr("Klopt dit? Controleer de plek op de kaart."), systemImage: "exclamationmark.circle").font(.subheadline) }
            Button { bewaar(g) } label: { Text(g.zeker ? tr("Opslaan") : tr("Toch gebruiken")).font(.headline).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading) }
        } header: { Text(g.regel).textCase(nil) }
    }

    private func zoek() {
        guard velden.compleet, !bezig else { return }
        let v = velden.netjes; veld = nil; bezig = true; fout = nil
        Task {
            defer { bezig = false }
            do {
                let l = try await CLGeocoder().geocodePostalAddress(v.post, preferredLocale: Taal.locale)
                guard velden.netjes == v else { return }
                // Alleen een plaats is te grof om naartoe te rijden: er moet minstens een straat gevonden zijn.
                let straten = l.filter { $0.thoroughfare != nil && $0.location != nil }
                let raak = straten.first { AdresVelden.zelfdeNummer(v.nummer, $0.subThoroughfare) }
                guard let m = raak ?? straten.first, let p = m.location?.coordinate else { fout = Self.nietGevonden; return }
                let straat = [m.thoroughfare, raak == nil ? nil : m.subThoroughfare].compactMap { $0 }.joined(separator: " ")
                gevonden = Vondst(lat: p.latitude, lon: p.longitude, regel: [straat, m.locality].compactMap { $0 }.joined(separator: ", "), zeker: raak != nil)
            } catch let e as CLError where e.code == .network { fout = tr("Zoeken lukt nu niet. Controleer je internet.")
            } catch { fout = Self.nietGevonden }
        }
    }
    private static let nietGevonden = tr("We kunnen dit adres niet vinden. Controleer straat, huisnummer en plaats.")

    private func bewaar(_ g: Vondst) {
        let v = velden.netjes
        if werk { plaatsen.werk = Plek(id: Plek.werkId, naam: tr("Werk"), lat: g.lat, lon: g.lon); plaatsen.werkAdres = v.regel; plaatsen.werkVelden = v }
        else { plaatsen.thuis = Plek(id: Plek.thuisId, naam: tr("Thuis"), lat: g.lat, lon: g.lon); plaatsen.thuisAdres = v.regel; plaatsen.thuisVelden = v }
        bewaard += 1; dicht()
    }
    private func wis() { plaatsen.wis(werk: werk); velden = AdresVelden(); dicht() }
}
