import SwiftUI

/// Een hectometerbordje zoals langs de weg: de weg in een rood of geel schildje, Re of Li rechtsboven, het getal eronder. Ook op de Watch.
struct HectoBord: View {
    let weg: String, zijde: String, getal: String
    var letter = ""
    var maat: CGFloat = 1
    var body: some View {
        let n = weg.hasPrefix("N")
        VStack(alignment: .leading, spacing: 1 * maat) {
            HStack(alignment: .center, spacing: 8 * maat) {
                Text(weg).font(.system(size: 14 * maat, weight: .heavy)).foregroundStyle(n ? .black : .white).padding(.horizontal, 5 * maat).padding(.vertical, 1 * maat)
                    .background(n ? Color(red: 1, green: 0.69, blue: 0.18) : Color(red: 0.66, green: 0, blue: 0), in: RoundedRectangle(cornerRadius: 3 * maat)).overlay(RoundedRectangle(cornerRadius: 3 * maat).strokeBorder(n ? .black : .white, lineWidth: 1 * maat))
                Spacer(minLength: 0)
                if !zijde.isEmpty { Text(zijde).font(.system(size: 14 * maat, weight: .heavy)) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4 * maat) { Text(getal).font(.system(size: 24 * maat, weight: .heavy)).monospacedDigit(); if !letter.isEmpty { Text(letter).font(.system(size: 17 * maat, weight: .heavy)) } }
        }
        .lineLimit(1).fixedSize(horizontal: true, vertical: true).foregroundStyle(.white).padding(.horizontal, 8 * maat).padding(.vertical, 4 * maat).frame(minWidth: 84 * maat, alignment: .leading)
        .background(Color(red: 0.055, green: 0.38, blue: 0.345), in: RoundedRectangle(cornerRadius: 5 * maat))
        .overlay(RoundedRectangle(cornerRadius: 5 * maat).strokeBorder(.white, lineWidth: 2 * maat)).padding(2 * maat).background(Color(red: 0.055, green: 0.38, blue: 0.345), in: RoundedRectangle(cornerRadius: 7 * maat))
        .dynamicTypeSize(.large).accessibilityElement(children: .ignore).accessibilityLabel(voorlezen)
    }
    private var voorlezen: String { [weg, zijde == "Re" ? tr("rechts") : zijde == "Li" ? tr("links") : "", getal, letter].filter { !$0.isEmpty }.joined(separator: " ") }
}
