import CarPlay

/// Wat de auto zelf over de route te weten krijgt: soort afslag, kruispunt, rijstroken, wegnaam en hoe dichtbij het is.
/// Apple stelt dit verplicht voor navigatie-apps; de auto tekent er zijn eigen pijl mee achter het stuur. iOS 17.4 en nieuwer.
/// `linkedLaneGuidance` houdt het object zelf niet vast. Wie dat niet elders bewaart, laat CarPlay crashen: daarom staan de banen hier.
@MainActor
final class CarPlayAfslag {
    let alle: [CPManeuver]
    private let route: NaviRoute, banen: [Int: NSObject]

    init(_ r: NaviRoute) {
        var b: [Int: NSObject] = [:]
        route = r
        alle = r.stappen.enumerated().map { i, s in
            let m = CPManeuver(); m.instructionVariants = s.sub.isEmpty ? [s.kop] : ["\(s.kop), \(s.sub)", s.kop]
            if i > 0 { let v = r.stappen[i - 1]; m.initialTravelEstimates = CPTravelEstimates(distanceRemaining: .init(value: Double(v.m), unit: .meters), timeRemaining: Double(v.s)) }
            if #available(iOS 17.4, *) {
                m.maneuverType = Self.soort(s); m.trafficSide = .right; m.junctionType = s.soort == "rotonde" ? .roundabout : .intersection
                if !["vertrek", "aankomst", "stop"].contains(s.soort) { m.junctionExitAngle = Self.hoek(s.pijl) }
                if let w = Self.weg(s) { m.roadFollowingManeuverVariants = [w] }
                if let a = s.afrit, !a.isEmpty { m.highwayExitLabel = a }
                if #available(iOS 18, *), let l = s.stroken { let g = Self.banen(l); b[i] = g; m.linkedLaneGuidance = g }
            }
            return m
        }
        banen = b
    }
    @available(iOS 17.4, *)
    private func baan(_ i: Int) -> CPLaneGuidance? { banen[i] as? CPLaneGuidance }
    @available(iOS 17.4, *)
    func geef(aan sessie: CPNavigationSession) {
        let b = banen.keys.sorted().compactMap { baan($0) }
        if !b.isEmpty { sessie.add(b) }
        if !alle.isEmpty { sessie.add(alle) }
    }
    @available(iOS 17.4, *)
    func stand(_ sessie: CPNavigationSession, stap: Int, meters: Double, kmu: Double) {
        guard route.stappen.indices.contains(stap) else { return }
        let ms = kmu / 3.6, nu: CPManeuverState = meters < max(40, ms * 5) ? .execute : meters < max(250, ms * 25) ? .prepare : meters < max(800, ms * 70) ? .initial : .continue
        if sessie.maneuverState != nu { sessie.maneuverState = nu }
        let hier = stap > 0 ? Self.weg(route.stappen[stap - 1]).map { [$0] } ?? [] : []
        if sessie.currentRoadNameVariants != hier { sessie.currentRoadNameVariants = hier }
        let b = meters < 2500 ? baan(stap) : nil
        if sessie.currentLaneGuidance !== b { sessie.currentLaneGuidance = b }
    }

    /// De weg waar je na deze stap op rijdt; een richting (plaatsnaam) is geen wegnaam.
    private static func weg(_ s: NaviStap) -> String? {
        if !s.weg.isEmpty { return s.weg }
        return ["vertrek", "afslaan", "rotonde"].contains(s.soort) && s.bord == nil && !s.sub.isEmpty ? s.sub : nil
    }
    @available(iOS 18, *)
    private static func banen(_ l: [NaviStrook]) -> CPLaneGuidance {
        let g = CPLaneGuidance(); g.instructionVariants = [NaviTekst.stroken(l) ?? tr("Alle rijstroken goed")]
        g.lanes = l.map { x in
            let p = x.p.map(hoek), kies = x.k ?? x.p.first
            guard x.g, let kies else { return CPLane(angles: p) }
            return CPLane(angles: zip(x.p, p).filter { $0.0 != kies }.map(\.1), highlightedAngle: hoek(kies), isPreferred: true)
        }
        return g
    }
    /// 0 is rechtdoor, naar rechts is plus.
    private static func hoek(_ pijl: String) -> Measurement<UnitAngle> {
        let g: Double = ["licht_rechts": 45, "rechts": 90, "scherp_rechts": 135, "licht_links": -45, "links": -90, "scherp_links": -135, "keer": -180][pijl] ?? 0
        return .init(value: g, unit: .degrees)
    }
    @available(iOS 17.4, *)
    private static func soort(_ s: NaviStap) -> CPManeuverType {
        let rechts = s.pijl.contains("rechts"), links = s.pijl.contains("links")
        switch s.soort {
        case "vertrek": return .startRoute
        case "aankomst", "stop": return .arriveAtDestination
        case "rotonde":
            let n: [CPManeuverType] = [.roundaboutExit1, .roundaboutExit2, .roundaboutExit3, .roundaboutExit4, .roundaboutExit5, .roundaboutExit6, .roundaboutExit7, .roundaboutExit8]
            return s.rotonde.flatMap { n.indices.contains($0 - 1) ? n[$0 - 1] : nil } ?? .enterRoundabout
        case "afrit": return rechts ? .highwayOffRampRight : links ? .highwayOffRampLeft : .offRamp
        case "oprit": return .onRamp
        case "invoegen", "aanhouden": return rechts ? .keepRight : links ? .keepLeft : .straightAhead
        case "keren": return .uTurn
        default:
            return ["licht_rechts": .slightRightTurn, "rechts": .rightTurn, "scherp_rechts": .sharpRightTurn, "licht_links": .slightLeftTurn, "links": .leftTurn, "scherp_links": .sharpLeftTurn, "keer": .uTurn][s.pijl] ?? .straightAhead
        }
    }
}
