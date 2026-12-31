import SwiftUI
import UIKit

// Eigen tekeningen voor de kaart, van bovenaf en in de huisstijl: jouw icoon, de finishvlag, stops en verkeerslichten.

enum RitTekening {
    private static let inkt = UIColor(Theme.inkt), limoen = UIColor(Theme.limoen), paars = UIColor(Theme.paars), oranje = UIColor(Theme.oranje)

    static func beeld(_ maat: CGSize, _ teken: (CGRect) -> Void) -> UIImage { UIGraphicsImageRenderer(size: maat).image { _ in teken(CGRect(origin: .zero, size: maat)) } }

    /// Wijst altijd omhoog; de kaart draait hem naar je rijrichting.
    static func icoon(_ i: RitIcoon, _ r: CGRect) {
        let w = r.width, h = r.height
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
        func vlak(_ x: CGFloat, _ y: CGFloat, _ b: CGFloat, _ d: CGFloat, _ hoek: CGFloat) -> UIBezierPath { UIBezierPath(roundedRect: CGRect(origin: p(x, y), size: CGSize(width: b * w, height: d * h)), cornerRadius: hoek * w) }
        func vorm(_ l: [CGPoint]) -> UIBezierPath { let b = UIBezierPath(); b.move(to: l[0]); l.dropFirst().forEach { b.addLine(to: $0) }; b.close(); b.lineJoinStyle = .round; return b }
        switch i {
        case .pijl:
            func pijl(_ i: CGFloat) -> UIBezierPath { vorm([CGPoint(x: r.midX, y: r.minY + h * 0.06 + i), CGPoint(x: r.minX + w * 0.88 - i, y: r.minY + h * 0.86 - i * 0.6), CGPoint(x: r.midX, y: r.minY + h * 0.68 - i * 0.3), CGPoint(x: r.minX + w * 0.12 + i, y: r.minY + h * 0.86 - i * 0.6)]) }
            UIColor.white.setFill(); UIColor.white.setStroke(); let a = pijl(w / 16); a.lineWidth = w * 0.11; a.stroke(); a.fill()
            inkt.setFill(); pijl(w * 0.094).fill()
            limoen.setFill(); vorm([p(0.5, 0.33), p(0.62, 0.6), p(0.5, 0.545), p(0.38, 0.6)]).fill()
        case .auto:
            UIColor.white.setFill(); vlak(0.235, 0.03, 0.53, 0.94, 0.2).fill()
            inkt.setFill(); for (x, y) in [(0.245, 0.2), (0.695, 0.2), (0.245, 0.66), (0.695, 0.66)] as [(CGFloat, CGFloat)] { vlak(x, y, 0.06, 0.15, 0.02).fill() }     // wielen
            paars.setFill(); vlak(0.285, 0.08, 0.43, 0.84, 0.16).fill()
            limoen.setFill(); vlak(0.32, 0.105, 0.1, 0.05, 0.025).fill(); vlak(0.58, 0.105, 0.1, 0.05, 0.025).fill()
            inkt.setFill(); vorm([p(0.33, 0.3), p(0.67, 0.3), p(0.63, 0.42), p(0.37, 0.42)]).fill(); vorm([p(0.37, 0.7), p(0.63, 0.7), p(0.66, 0.79), p(0.34, 0.79)]).fill()
            UIColor.white.withAlphaComponent(0.22).setFill(); vlak(0.36, 0.44, 0.28, 0.24, 0.05).fill()
            oranje.setFill(); vlak(0.32, 0.865, 0.1, 0.035, 0.015).fill(); vlak(0.58, 0.865, 0.1, 0.035, 0.015).fill()
        case .stip:
            UIColor.white.setFill(); UIColor.white.setStroke()
            let punt = vorm([p(0.5, 0.05), p(0.66, 0.27), p(0.34, 0.27)]); punt.lineWidth = w * 0.06; punt.stroke(); punt.fill()
            UIBezierPath(ovalIn: CGRect(origin: p(0.17, 0.17), size: CGSize(width: 0.66 * w, height: 0.66 * h))).fill()
            paars.setFill(); vorm([p(0.5, 0.075), p(0.61, 0.235), p(0.39, 0.235)]).fill()
            UIBezierPath(ovalIn: CGRect(origin: p(0.24, 0.24), size: CGSize(width: 0.52 * w, height: 0.52 * h))).fill()
            limoen.setFill(); UIBezierPath(ovalIn: CGRect(origin: p(0.4, 0.4), size: CGSize(width: 0.2 * w, height: 0.2 * h))).fill()
        }
    }

    /// Geblokte finishvlag, inkt en wit, aan een limoen stok. De onderkant van de stok staat op de plek zelf.
    static func vlag(_ r: CGRect, golf: Double = 0) {
        let w = r.width, h = r.height, x0 = r.minX + w * 0.16, breed = w * 0.76, y0 = r.minY + h * 0.09, hoog = h * 0.46, kol = 6, rij = 4, fijn = 6
        func y(_ t: CGFloat, _ d: CGFloat) -> CGFloat { y0 + d * hoog + CGFloat(sin(Double(t) * 5.2 - golf)) * h * 0.045 * (0.25 + t) }
        func doek(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> UIBezierPath {
            let u = UIBezierPath()
            for s in 0...fijn { let t = a + (b - a) * CGFloat(s) / CGFloat(fijn), q = CGPoint(x: x0 + t * breed, y: y(t, c)); if s == 0 { u.move(to: q) } else { u.addLine(to: q) } }
            for s in (0...fijn).reversed() { let t = a + (b - a) * CGFloat(s) / CGFloat(fijn); u.addLine(to: CGPoint(x: x0 + t * breed, y: y(t, d))) }
            u.close(); u.lineJoinStyle = .round; return u
        }
        let stok = UIBezierPath(); stok.move(to: CGPoint(x: x0, y: r.minY + h * 0.07)); stok.addLine(to: CGPoint(x: x0, y: r.minY + h * 0.95)); stok.lineCapStyle = .round
        inkt.setStroke(); stok.lineWidth = w * 0.13; stok.stroke()
        let heel = doek(0, 1, 0, 1); heel.lineWidth = w * 0.075; heel.stroke(); UIColor.white.setFill(); heel.fill(); inkt.setFill()
        for k in 0..<kol { for q in 0..<rij where (k + q) % 2 == 0 { doek(CGFloat(k) / CGFloat(kol), CGFloat(k + 1) / CGFloat(kol), CGFloat(q) / CGFloat(rij), CGFloat(q + 1) / CGFloat(rij)).fill() } }
        limoen.setStroke(); stok.lineWidth = w * 0.07; stok.stroke()
    }

    static func stop(_ nummer: Int) -> UIImage {
        beeld(CGSize(width: 38, height: 38)) { r in
            UIColor.white.setFill(); UIBezierPath(ovalIn: r).fill(); paars.setFill(); UIBezierPath(ovalIn: r.insetBy(dx: 3.5, dy: 3.5)).fill()
            let t = NSAttributedString(string: "\(nummer)", attributes: [.font: UIFont.systemFont(ofSize: 18, weight: .bold), .foregroundColor: UIColor.white]), m = t.size(); t.draw(at: CGPoint(x: r.midX - m.width / 2, y: r.midY - m.height / 2))
        }
    }
    static let licht: UIImage = beeld(CGSize(width: 17, height: 36)) { r in
        UIColor.white.setFill(); UIBezierPath(roundedRect: r, cornerRadius: 8).fill(); inkt.setFill(); UIBezierPath(roundedRect: r.insetBy(dx: 2, dy: 2), cornerRadius: 6.5).fill()
        for (n, k) in [UIColor(red: 0.95, green: 0.3, blue: 0.24, alpha: 1), oranje, limoen].enumerated() { k.setFill(); UIBezierPath(ovalIn: CGRect(x: r.midX - 3.6, y: 5 + CGFloat(n) * 9.4, width: 7.2, height: 7.2)).fill() }
    }
}

/// Jouw icoon als plaatje in de instellingen.
struct IcoonBeeld: View {
    let icoon: RitIcoon; var maat: CGFloat = 56
    var body: some View { Image(uiImage: RitTekening.beeld(CGSize(width: maat, height: maat)) { RitTekening.icoon(icoon, $0) }).accessibilityHidden(true) }
}

/// De finishvlag, zacht wapperend. Staat stil als je minder beweging wilt.
struct FinishVlag: View {
    var maat: CGFloat = 96
    @Environment(\.accessibilityReduceMotion) private var rustig
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: rustig)) { x in
            Canvas { c, s in
                c.withCGContext { g in UIGraphicsPushContext(g); RitTekening.vlag(CGRect(origin: .zero, size: s), golf: rustig ? 0 : x.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) * 2.6); UIGraphicsPopContext() }
            }
        }
        .frame(width: maat, height: maat * 1.05).accessibilityHidden(true)
    }
}
