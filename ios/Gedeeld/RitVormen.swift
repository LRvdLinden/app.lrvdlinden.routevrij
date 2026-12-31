import SwiftUI

/// Afslagpijl voor de widget en de Watch. Zelfde vormen als `Pijl` en `RotondePijl` in App/Schermen/RitKaart.swift; houd ze gelijk.
struct RitTeken: View {
    let soort: String, pijl: String
    var maat: CGFloat = 52
    var kleur = Color.white

    var body: some View {
        let lijn = StrokeStyle(lineWidth: maat * 0.13, lineCap: .round, lineJoin: .round)
        ZStack {
            switch soort {
            case "rotonde":
                Circle().stroke(kleur.opacity(0.35), lineWidth: maat * 0.12).frame(width: maat * 0.42, height: maat * 0.42).offset(y: -maat * 0.04)
                RitRondje(pijl: pijl).stroke(Theme.limoen, style: lijn)
            case "aankomst": Finishvlagje().padding(maat * 0.04)
            case "stop": Image(systemName: "mappin").font(.system(size: maat * 0.62)).foregroundStyle(Theme.limoen)
            default: RitBocht(soort: pijl).stroke(soort == "afrit" ? Theme.limoen : kleur, style: lijn)
            }
        }
        .frame(width: maat, height: maat).accessibilityHidden(true)
    }
}

struct RitBocht: Shape {
    let soort: String
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height), spiegel = soort.contains("links")
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + ((spiegel ? 1 - x : x) - 0.5) * s, y: r.midY + (y - 0.5) * s) }
        return Path { w in
            switch soort {
            case "licht_rechts", "licht_links":
                w.move(to: p(0.34, 0.9)); w.addLine(to: p(0.34, 0.58)); w.addLine(to: p(0.72, 0.2)); w.move(to: p(0.4, 0.17)); w.addLine(to: p(0.75, 0.17)); w.addLine(to: p(0.75, 0.52))
            case "rechts", "links":
                w.move(to: p(0.24, 0.9)); w.addLine(to: p(0.24, 0.52)); w.addQuadCurve(to: p(0.38, 0.38), control: p(0.24, 0.38)); w.addLine(to: p(0.82, 0.38)); w.move(to: p(0.6, 0.14)); w.addLine(to: p(0.84, 0.38)); w.addLine(to: p(0.6, 0.62))
            case "scherp_rechts", "scherp_links":
                w.move(to: p(0.28, 0.9)); w.addLine(to: p(0.28, 0.22)); w.addLine(to: p(0.72, 0.72)); w.move(to: p(0.74, 0.4)); w.addLine(to: p(0.74, 0.75)); w.addLine(to: p(0.39, 0.75))
            case "keer":
                w.move(to: p(0.74, 0.9)); w.addLine(to: p(0.74, 0.38)); w.addArc(center: p(0.52, 0.38), radius: 0.22 * s, startAngle: .zero, endAngle: .degrees(180), clockwise: true); w.addLine(to: p(0.3, 0.68)); w.move(to: p(0.12, 0.5)); w.addLine(to: p(0.3, 0.7)); w.addLine(to: p(0.48, 0.5))
            default:
                w.move(to: p(0.5, 0.9)); w.addLine(to: p(0.5, 0.14)); w.move(to: p(0.22, 0.42)); w.addLine(to: p(0.5, 0.13)); w.addLine(to: p(0.78, 0.42))
            }
        }
    }
}
struct RitRondje: Shape {
    let pijl: String
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height), m = CGPoint(x: r.midX, y: r.midY - 0.04 * s), q = 0.21 * s
        let hoek: Double = ["rechts": 0, "licht_rechts": -45, "scherp_rechts": 40, "recht": -90, "licht_links": -135, "links": -180, "scherp_links": -220, "keer": -255][pijl] ?? -90
        let e = hoek * .pi / 180
        func op(_ f: CGFloat, _ h: Double) -> CGPoint { CGPoint(x: m.x + f * CGFloat(cos(h)), y: m.y + f * CGFloat(sin(h))) }
        return Path { w in
            w.move(to: CGPoint(x: m.x, y: r.midY + 0.46 * s)); w.addLine(to: CGPoint(x: m.x, y: m.y + q))
            w.addArc(center: m, radius: q, startAngle: .degrees(90), endAngle: .degrees(hoek), clockwise: true)
            let t = op(0.46 * s, e); w.addLine(to: t)
            w.move(to: CGPoint(x: t.x + 0.17 * s * CGFloat(cos(e + 2.4)), y: t.y + 0.17 * s * CGFloat(sin(e + 2.4)))); w.addLine(to: t); w.addLine(to: CGPoint(x: t.x + 0.17 * s * CGFloat(cos(e - 2.4)), y: t.y + 0.17 * s * CGFloat(sin(e - 2.4))))
        }
    }
}

/// Geblokte finishvlag met limoen stok.
struct Finishvlagje: View {
    var body: some View {
        Canvas { c, g in
            let s = min(g.width, g.height), x = (g.width - s) / 2, y = (g.height - s) / 2, vak = s * 0.19
            let doek = CGRect(x: x + s * 0.18, y: y + s * 0.04, width: vak * 4, height: vak * 3)
            c.fill(Path(doek), with: .color(.white))
            for r in 0..<3 { for k in 0..<4 where (r + k) % 2 == 0 { c.fill(Path(CGRect(x: doek.minX + CGFloat(k) * vak, y: doek.minY + CGFloat(r) * vak, width: vak, height: vak)), with: .color(Theme.inkt)) } }
            c.stroke(Path(doek), with: .color(.white), lineWidth: s * 0.03)
            c.fill(Path(roundedRect: CGRect(x: x + s * 0.08, y: y, width: s * 0.1, height: s), cornerRadius: s * 0.05), with: .color(Theme.limoen))
        }
    }
}
