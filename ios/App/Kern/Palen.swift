import CoreLocation
import Foundation

/// Eén hectometerpaal: 'A2 Li 173,5'. Zonder zijde op wegen met één rijbaan; een letter hoort bij een op- of afrit.
struct HectoPaal: Hashable, Identifiable, Sendable {
    let weg: String, zijde: String, letter: String, gemeente: String, hm: Int, lat: Double, lon: Double
    /// Rijrichting bij deze paal, in graden. Zonder zijde de richting waarin de nummers oplopen.
    var koers: Double?
    var id: String { naam }
    var getal: String { "\(hm / 10),\(hm % 10)" }
    var naam: String { [weg, zijde, getal, letter].filter { !$0.isEmpty }.joined(separator: " ") }
    var punt: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    /// "A2, links, 173 komma 5": zo noem je hem aan de telefoon.
    var gesproken: String { [weg, zijde == "Re" ? tr("rechts") : zijde == "Li" ? tr("links") : "", getal, letter.isEmpty ? "" : tr("letter %1", letter.uppercased())].filter { !$0.isEmpty }.joined(separator: ", ") }
    /// "rijrichting noordwest"
    var richting: String? {
        guard !zijde.isEmpty, let koers else { return nil }
        return tr(["rijrichting noord", "rijrichting noordoost", "rijrichting oost", "rijrichting zuidoost", "rijrichting zuid", "rijrichting zuidwest", "rijrichting west", "rijrichting noordwest"][Int((koers / 45).rounded()) % 8])
    }
}

/// Alle 159.000 hectometerpalen van Nederland, uit het Nationaal Wegenbestand van Rijkswaterstaat. Ze zitten in de app (palen.bin, gemaakt door
/// tools/palen_nl.py), dus zoeken en "Waar ben ik" werken zonder internet en er gaat geen plek naar een server.
final class Palen: @unchecked Sendable {
    static let shared = Palen()
    private struct P { let la: Int32, lo: Int32, hm: Int32, weg: UInt16, gem: UInt16 }
    private struct Weg { let naam: String, zijde: String, letter: String, van: Int, tot: Int }
    private var l: [P] = [], wegen: [Weg] = [], gemeenten: [String] = [], vak: [Int32: [Int32]] = [:]
    private let slot = NSLock(); private var _klaar = false, begonnen = false
    var klaar: Bool { slot.withLock { _klaar } }

    /// Leest het bestand één keer, op de achtergrond.
    func laad() {
        guard slot.withLock({ let b = begonnen; begonnen = true; return !b }) else { return }
        Task.detached(priority: .utility) { self.lees() }
    }
    func wacht() async { laad(); while !klaar { try? await Task.sleep(for: .milliseconds(60)) } }
    func lees() {
        guard let u = Bundle.main.url(forResource: "palen", withExtension: "bin"), let d = try? Data(contentsOf: u), let t = try? (d as NSData).decompressed(using: .zlib) as Data else { return }
        var l: [P] = [], wegen: [Weg] = [], gem: [String] = [], vak: [Int32: [Int32]] = [:]; l.reserveCapacity(162_000)
        t.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            var i = 0; let n = b.count
            while i < n {
                var j = i; while j < n, b[j] != 32 { j += 1 }                          // de sleutel tot de eerste spatie
                let k = String(decoding: b[i..<j], as: UTF8.self); i = j + 1
                if k == "#" { var e = i; while e < n, b[e] != 10 { e += 1 }; gem = String(decoding: b[i..<e], as: UTF8.self).components(separatedBy: "|"); i = e + 1; continue }
                let van = l.count; var hm = 0, la = 0, lo = 0, g = 0
                while i < n, b[i - 1] != 10 {
                    var v = [0, 0, 0, -1], a = 0
                    while i < n {
                        var x = 0, min = false; if b[i] == 45 { min = true; i += 1 }
                        while i < n, b[i] >= 48, b[i] <= 57 { x = x * 10 + Int(b[i]) - 48; i += 1 }
                        if a < 4 { v[a] = min ? -x : x }; a += 1
                        let s = i < n ? b[i] : 10; i += 1; if s != 44 { break }
                    }
                    hm += v[0]; la += v[1]; lo += v[2]; if v[3] >= 0 { g = v[3] }
                    vak[Self.cel(la, lo), default: []].append(Int32(l.count)); l.append(P(la: Int32(la), lo: Int32(lo), hm: Int32(hm), weg: UInt16(wegen.count), gem: UInt16(g)))
                    if i > n { break }
                }
                let d = k.components(separatedBy: "|"); wegen.append(Weg(naam: d[0], zijde: d.count > 1 ? d[1] : "", letter: d.count > 2 ? d[2] : "", van: van, tot: l.count))
            }
        }
        slot.withLock { self.l = l; self.wegen = wegen; gemeenten = gem; self.vak = vak; _klaar = true }
    }
    /// Vakjes van ruwweg 550 bij 700 meter.
    private static func cel(_ la: Int, _ lo: Int) -> Int32 { Int32(la / 500) * 4096 + Int32(lo / 1000) }

    private func paal(_ i: Int) -> HectoPaal {
        let p = l[i], w = wegen[Int(p.weg)]
        return HectoPaal(weg: w.naam, zijde: w.zijde, letter: w.letter, gemeente: gemeenten.indices.contains(Int(p.gem)) ? gemeenten[Int(p.gem)] : "", hm: Int(p.hm), lat: Double(p.la) / 1e5, lon: Double(p.lo) / 1e5, koers: koers(i))
    }
    private func koers(_ i: Int) -> Double? {
        let w = wegen[Int(l[i].weg)], a = l[max(w.van, i - 1)], b = l[min(w.tot - 1, i + 1)]; guard b.hm > a.hm, b.hm - a.hm < 8 else { return nil }
        let k = Spoor.koers(.init(latitude: Double(a.la) / 1e5, longitude: Double(a.lo) / 1e5), .init(latitude: Double(b.la) / 1e5, longitude: Double(b.lo) / 1e5))
        return w.zijde == "Li" ? (k + 180).truncatingRemainder(dividingBy: 360) : k          // links rijd je tegen de nummers in
    }

    /// De paal waar je bij staat of langs rijdt. Met je rijrichting kiezen we de goede kant van de vangrail. `weg`: liefst op deze weg.
    func bij(_ c: CLLocationCoordinate2D, koers k: Double?, straal: Double = 90, weg: String? = nil) -> HectoPaal? {
        guard klaar, c.latitude > 50.6, c.latitude < 53.7, c.longitude > 3.2, c.longitude < 7.4 else { return nil }
        let la = Int(c.latitude * 1e5), lo = Int(c.longitude * 1e5), n = Int(straal / 500) + 1
        var beste: Int?, score = Double.infinity
        for y in -n...n { for x in -n...n { for j in vak[Self.cel(la + y * 500, lo + x * 1000)] ?? [] {
            let i = Int(j), p = l[i], d = Spoor.meters(c, .init(latitude: Double(p.la) / 1e5, longitude: Double(p.lo) / 1e5)); guard d <= straal, d < score else { continue }
            let w = wegen[Int(p.weg)]; var s = d + (w.letter.isEmpty ? 0 : 8) + (weg != nil && w.naam != weg ? 40 : 0)
            if let k, let r = koers(i) { let h = Spoor.hoek(k, r); if (w.zijde.isEmpty ? min(h, 180 - h) : h) > 50 { s += 120 } }
            if s < score { score = s; beste = i }
        } } }
        return beste.map(paal)
    }

    /// "A2 173,5", "a2 li 173.5", "hectometerpaal A 2 173 komma 5" of "N344 12,3 b". Geeft elke rijbaan waar die paal staat.
    func zoek(_ t: String) -> [HectoPaal] {
        guard klaar, let v = Self.vraag(t) else { return [] }
        for afwijking in [0, 1, 2] {
            for h in v.hm {
                let goed = wegen.filter { w in w.naam == v.weg && (v.zijde == nil || w.zijde == v.zijde) && w.letter == (v.letter ?? "") }
                let u: [HectoPaal] = goed.compactMap { w -> Int? in
                    (w.van..<w.tot).filter { i in abs(Int(l[i].hm) - h) <= afwijking }.min { a, b in abs(Int(l[a].hm) - h) < abs(Int(l[b].hm) - h) }
                }.map { i in paal(i) }
                if !u.isEmpty { return u.sorted { $0.zijde < $1.zijde } }
            }
        }
        return []
    }
    static func vraag(_ t: String) -> (weg: String, zijde: String?, letter: String?, hm: [Int])? {
        var s = t.lowercased().replacingOccurrences(of: " komma ", with: ","); for w in ["hectometerpaaltje", "hectometerpaal", "hectometer", "kilometer", "paal", "hmp", "km"] { s = s.replacingOccurrences(of: w, with: " ") }
        let r = /^\s*([an])\s*-?(\d{1,3})\s*[,:]?\s+(?:(re|li|rechts|links)\s+)?(\d{1,4})(?:\s*[.,]\s*(\d))?\s*(re|li|rechts|links)?\s*([a-z])?\s*$/
        guard let m = s.wholeMatch(of: r), let n = Int(m.4) else { return nil }
        let z = (m.3 ?? m.6).map { $0.hasPrefix("r") ? "Re" : "Li" }
        return (m.1.uppercased() + (Int(m.2).map(String.init) ?? ""), z, m.7.map(String.init), m.5.flatMap { Int($0) }.map { [n * 10 + $0] } ?? [n * 10, n])
    }
}
