import CoreLocation
import SwiftUI

/// Wat er open staat en waar je bent. De rit zelf staat in Rit, je plekken in Plaatsen.
@MainActor @Observable
final class Staat {
    static let shared = Staat()
    enum Venster: Identifiable { case bestemming, melden, instellingen; var id: Self { self } }
    /// Een scherm dat overal vandaan open kan.
    var venster: Venster?
    let locatie = Locatie()

    private init() {
        #if DEBUG
        if Demo.scherm != nil { return }
        #endif
        Horloge.shared.start()
    }
    func sluit() { venster = nil }
    func rijd(_ p: Plek) { sluit(); Rit.shared.begin(p) }

    /// Links uit meldingen, Siri, het Bedieningspaneel en andere apps.
    func open(url: URL) {
        if GeoLink.open(url) { return }
        guard url.scheme == "routevrij" else { return }
        switch url.host() {
        case "naar":
            let p = Plaatsen.shared, werk = url.lastPathComponent == "werk"
            sluit(); if let d = werk ? p.werk : p.thuis { Rit.shared.begin(d) } else { venster = .bestemming }
        case "meerijden": sluit(); Meerijden.shared.start()
        case "melden": sluit(); venster = .melden
        case "auto": sluit(); Rit.shared.terugNaarAuto()
        case "rit": if url.lastPathComponent == "gepland" { sluit(); Vertrek.begin() }
        default: break
        }
    }

    /// Alles weg: plekken, ritten, instellingen en het nummer voor meldingen.
    func wisAlles() {
        Rit.shared.stop(); Meerijden.shared.stop(); Vertrek.vergeet(); Plaatsen.shared.wisAlles(); NaviInstellingen.shared.standaard()
        Winkel.d.removePersistentDomain(forName: Routevrij.groep)
        if let b = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: b) }
        Horloge.shared.stuurAlles(); sluit()
    }
}

/// Locatie alleen tijdens gebruik; blijft op het toestel.
@MainActor @Observable
final class Locatie: NSObject, CLLocationManagerDelegate {
    var plek: CLLocation?
    var toestemming: CLAuthorizationStatus = .notDetermined
    @ObservationIgnored private let m = CLLocationManager()
    @ObservationIgnored var daarna: (() -> Void)?
    /// Met CarPlay aan blijft de locatie lopen als de iPhone op slot gaat.
    @ObservationIgnored var inAuto = false

    override init() { super.init(); m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyHundredMeters; m.distanceFilter = 40; toestemming = m.authorizationStatus }
    var mag: Bool { toestemming == .authorizedWhenInUse || toestemming == .authorizedAlways }
    func vraag(_ f: (() -> Void)? = nil) { daarna = f; if toestemming == .notDetermined { m.requestWhenInUseAuthorization() } else { start(); f?(); daarna = nil } }
    func start() { if mag { m.startUpdatingLocation() } }
    func stop() { if !inAuto { m.stopUpdatingLocation() } }
    func meters(_ lat: Double, _ lon: Double) -> Double? { plek.map { $0.distance(from: CLLocation(latitude: lat, longitude: lon)) } }

    nonisolated func locationManagerDidChangeAuthorization(_ x: CLLocationManager) {
        let s = x.authorizationStatus
        Task { @MainActor in toestemming = s; if s != .notDetermined { start(); daarna?(); daarna = nil } }
    }
    nonisolated func locationManager(_ x: CLLocationManager, didUpdateLocations l: [CLLocation]) { if let p = l.last { Task { @MainActor in plek = p } } }
    nonisolated func locationManager(_ x: CLLocationManager, didFailWithError e: Error) {}
}
