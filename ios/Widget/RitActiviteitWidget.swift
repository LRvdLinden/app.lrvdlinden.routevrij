import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// De rit op het toegangsscherm, in StandBy, in de Dynamic Island, op de Apple Watch en (iOS 26) op het CarPlay-dashboard.
struct RitActiviteitWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RitAttributen.self) { c in
            Group {
                if #available(iOS 18.0, *) { PerFormaat(naam: c.attributes.naam, stand: c.state, oud: c.isStale) } else { Groot(naam: c.attributes.naam, stand: c.state, oud: c.isStale) }
            }
            .activityBackgroundTint(Theme.inkt)
            .activitySystemActionForegroundColor(Theme.limoen)
            .widgetURL(ritLink)
        } dynamicIsland: { c in
            let s = c.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 10) {
                        RitPijl(stand: s, maat: 40)
                        if s.fase == .rijden { Text(s.afstand).font(.groot(26, .title)).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()) }
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) { if s.fase != .er { Tijden(stand: s).padding(.trailing, 4) } }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(kop(s, c.attributes.naam, oud: c.isStale)).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                        Onder(naam: c.attributes.naam, stand: s, oud: c.isStale)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }
            } compactLeading: {
                RitPijl(stand: s, maat: 22).padding(.leading, 2)
            } compactTrailing: {
                Text(kort(s)).font(.subheadline.bold()).foregroundStyle(s.letOp?.fel == true ? Theme.oranje : Theme.limoen).lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText())
            } minimal: {
                RitPijl(stand: s, maat: 20).accessibilityHidden(false).accessibilityLabel(kop(s, c.attributes.naam, oud: c.isStale))
            }
            .widgetURL(ritLink)
            .keylineTint(s.letOp?.fel == true ? Theme.oranje : Theme.limoen)
        }
        .ookKlein()
    }
}

private let ritLink = URL(string: "routevrij://rit")
private let zacht = Color(vast: 0xC4BCD9)

private func kop(_ s: RitAttributen.ContentState, _ naam: String, oud: Bool) -> String {
    switch s.fase {
    case .er: tr("Je bent er")
    case .pauze: tr("Gepauzeerd")
    case _ where oud: tr("Tik om verder te gaan")
    case .zoekt: tr("Nieuwe route zoeken")
    case .rijden: s.kop
    }
}
private func kort(_ s: RitAttributen.ContentState) -> String {
    switch s.fase {
    case .er: tr("Er")
    case .pauze: tr("Pauze")
    case .zoekt: tr("Zoekt")
    case .rijden: s.afstand
    }
}

private extension WidgetConfiguration {
    /// Apple Watch en CarPlay tonen vanaf iOS 18 een eigen klein formaat.
    func ookKlein() -> some WidgetConfiguration {
        if #available(iOS 18.0, *) { return supplementalActivityFamilies([.small]) } else { return self }
    }
}
@available(iOS 18.0, *)
private struct PerFormaat: View {
    @Environment(\.activityFamily) private var formaat
    let naam: String, stand: RitAttributen.ContentState, oud: Bool
    var body: some View { if formaat == .small { Klein(naam: naam, stand: stand, oud: oud) } else { Groot(naam: naam, stand: stand, oud: oud) } }
}

private struct Groot: View {
    let naam: String, stand: RitAttributen.ContentState, oud: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                RitPijl(stand: stand, maat: 52)
                VStack(alignment: .leading, spacing: 0) {
                    if stand.fase == .rijden, !oud { Text(stand.afstand).font(.groot(30, .largeTitle)).lineLimit(1).contentTransition(.numericText()) }
                    Text(kop(stand, naam, oud: oud)).font(stand.fase == .rijden && !oud ? .headline : .groot(26, .title)).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
                if stand.fase != .er, !oud { Tijden(stand: stand).layoutPriority(1) }
            }
            Onder(naam: naam, stand: stand, oud: oud)
        }
        .foregroundStyle(.white).padding(14)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)   // iOS kapt een activiteit af boven 160 punten
    }
}
private struct Klein: View {
    let naam: String, stand: RitAttributen.ContentState, oud: Bool
    var body: some View {
        HStack(spacing: 8) {
            RitPijl(stand: stand, maat: 34)
            VStack(alignment: .leading, spacing: 0) {
                if stand.fase == .rijden, !oud { Text(stand.afstand).font(.title3.bold()).lineLimit(1) }
                if let l = stand.letOp, stand.fase == .rijden, !oud { Text(l.tekst).font(.caption.weight(.semibold)).foregroundStyle(Theme.oranje).lineLimit(1).minimumScaleFactor(0.8) }
                else { Text(kop(stand, naam, oud: oud)).font(stand.fase == .rijden && !oud ? .caption : .headline).lineLimit(1).minimumScaleFactor(0.8) }
                if stand.fase == .rijden || stand.fase == .zoekt, !oud { Text(stand.aankomst, style: .time).font(.caption).foregroundStyle(zacht) }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white).padding(10).accessibilityElement(children: .combine)
    }
}

private struct Tijden: View {
    let stand: RitAttributen.ContentState
    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            // tijdens een pauze schuift de aankomst op, dus dan alleen wat er nog te rijden is
            if stand.fase == .pauze { Text(stand.duur).font(.groot(22, .title2)) } else { Text(stand.aankomst, style: .time).font(.groot(22, .title2)) }
            Text(stand.fase == .pauze ? stand.rest : "\(stand.duur), \(stand.rest)").font(.footnote.weight(.semibold)).foregroundStyle(zacht)
        }
        .lineLimit(1).minimumScaleFactor(0.7).multilineTextAlignment(.trailing)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(stand.fase == .pauze ? Text(tr("Nog %1, %2", stand.duur, stand.rest)) : Text(tr("Aankomst om %1, nog %2, %3", stand.aankomst.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Taal.locale)), stand.duur, stand.rest)))
    }
}

/// Links wat eraan komt of waar je heen gaat, rechts de knoppen.
private struct Onder: View {
    let naam: String, stand: RitAttributen.ContentState, oud: Bool
    @Environment(\.isLuminanceReduced) private var gedimd

    var body: some View {
        HStack(spacing: 8) {
            if stand.fase == .rijden, !oud, let l = stand.letOp {
                HStack(spacing: 6) {
                    Image(systemName: l.icoon)
                    Text(l.afstand.map { tr("%1, over %2", l.tekst, $0) } ?? l.tekst).lineLimit(1).minimumScaleFactor(0.75)
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(l.fel && !gedimd ? Theme.inkt : Color(vast: 0xFFB27A)).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                .background(l.fel && !gedimd ? Theme.oranje : Color(vast: 0x4A2A12), in: Capsule()).accessibilityElement(children: .combine)
            } else {
                Text(stand.fase == .er ? naam : stand.fase == .rijden && !oud && !stand.straat.isEmpty ? stand.straat : tr("Naar %1", naam)).font(.subheadline.weight(.semibold)).foregroundStyle(zacht).lineLimit(1).frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            }
            if stand.fase != .er {
                if stand.fase == .pauze { knop(OpenSnel(.hervat), "play.fill", tr("Hervat de rit"), Theme.limoen, Theme.inkt) } else if !oud { knop(PauzeRitKnop(), "pause.fill", tr("Pauzeer de rit"), .white.opacity(0.18), .white) }
                knop(StopRitKnop(), "xmark", tr("Stop de rit"), Color(vast: 0x4A2A12), Color(vast: 0xFFB27A))
            }
        }
    }
    private func knop(_ i: some AppIntent, _ icoon: String, _ uitleg: LocalizedStringKey, _ vlak: Color, _ voor: Color) -> some View {
        Button(intent: i) { Image(systemName: icoon).font(.subheadline.bold()).foregroundStyle(voor).frame(width: 48, height: 36).background(vlak, in: Capsule()) }
            .buttonStyle(.plain).accessibilityLabel(uitleg)
    }
}
