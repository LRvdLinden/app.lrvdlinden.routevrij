import Foundation
import Observation
import WatchConnectivity

@MainActor @Observable
final class WatchStaat {
    static let shared = WatchStaat()
    /// Welke eigen plekken op de iPhone zijn ingevuld: thuis, werk. Waar ze zijn weet alleen de iPhone.
    private(set) var plaatsen: [String] = Winkel.lees("watch.plaatsen") ?? []

    private init() {
        #if DEBUG
        if let d = UserDefaults.standard.string(forKey: "scherm") { plaatsen = ["thuis", "werk"]; if d.hasPrefix("rit") { WatchRit.shared.demo(d) }; return }      // alleen voor schermafbeeldingen
        #endif
        Telefoon.shared.start()
    }

    func neem(plaatsen p: [String]) { if p != plaatsen { plaatsen = p; Winkel.zet("watch.plaatsen", p) } }

}

/// De lijn met de iPhone: ontvangt de rit en stuurt knoppen terug.
final class Telefoon: NSObject, WCSessionDelegate {
    static let shared = Telefoon()
    func start() { if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() } }

    /// Geeft een tekst terug als het niet lukt.
    @MainActor func stuur(_ o: RitBericht.Opdracht, naar: String = "") async -> String? {
        let s = WCSession.default, weg = tr("Geen verbinding met je iPhone. Houd hem in de buurt en probeer het opnieuw.")
        guard s.activationState == .activated, s.isReachable else { return weg }
        return await withCheckedContinuation { c in
            s.sendMessage(["opdracht": o.rawValue, "naar": naar]) { a in
                self.lees(a, live: true)
                let t = a["tekst"] as? String ?? ""
                c.resume(returning: a["ok"] as? Bool == true || t.isEmpty ? nil : t)
            } errorHandler: { _ in c.resume(returning: weg) }
        }
    }
    private func lees(_ c: [String: Any], live: Bool) {
        let p = c["plaatsen"] as? [String], r = c["rit"] as? Data
        Task { @MainActor in
            if let p { WatchStaat.shared.neem(plaatsen: p) }
            WatchRit.shared.neem(r, live: live)
        }
    }
    func session(_ s: WCSession, activationDidCompleteWith a: WCSessionActivationState, error: Error?) { lees(s.receivedApplicationContext, live: false); Task { await WatchRit.shared.vraagStand() } }
    func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { lees(c, live: false) }
    func session(_ s: WCSession, didReceiveMessage m: [String: Any]) { lees(m, live: true) }
    func sessionReachabilityDidChange(_ s: WCSession) { if s.isReachable { Task { await WatchRit.shared.vraagStand() } } }
}
