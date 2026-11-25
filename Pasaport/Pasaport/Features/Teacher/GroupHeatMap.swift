import SwiftUI

/// Students × skill areas as a ruled ledger: one line per student (seal and name), one column per area
/// (its pictogram as the heading), and in each cell the student's recent accuracy on an ink wash
/// coloured by their level in that area.
struct GroupHeatMap: View {
    @Environment(AppState.self) private var state
    var reports: [StudentReport]

    private let rowHeight: CGFloat = 48
    private let headHeight: CGFloat = 40
    private let cellWidth: CGFloat = 48

    var body: some View {
        let stats: [String: [SkillArea: StudentReport.AreaSummary]] = Dictionary(
            reports.map { r in
                (r.studentId, Dictionary(r.areaStats(content: state.content).map { ($0.area, $0.stat) }, uniquingKeysWith: { a, _ in a }))
            },
            uniquingKeysWith: { a, _ in a })
        let areas = SkillArea.allCases.filter { a in stats.values.contains { $0[a] != nil } }

        VStack(spacing: 12) {
            SectionTitle(text: state.t("מפת חום: מי חזק במה", "Heat map: who is strong where"))
            VStack(alignment: .leading, spacing: 14) {
                Text(state.t("דיוק בתשובות האחרונות לכל תלמיד/ה בכל תחום", "Recent accuracy for each student in each area"))
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                if areas.isEmpty {
                    Text(state.t("עוד אין מספיק תשובות כדי לצייר את המפה.", "Not enough answers yet to draw the map."))
                        .font(.fun(15, .medium))
                        .foregroundStyle(Theme.textSoft)
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        // Names stay put while the area columns scroll.
                        VStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: headHeight)
                            Hairline(color: Theme.lineStrong)
                            ForEach(reports) { r in
                                HStack(spacing: 8) {
                                    SealAvatar(name: r.name, key: r.avatar, size: 28)
                                    Text(r.name)
                                        .font(.fun(15, .semibold))
                                        .foregroundStyle(Theme.text)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                }
                                .frame(height: rowHeight)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Hairline()
                            }
                        }
                        .frame(width: 100)

                        Hairline(vertical: true, color: Theme.lineStrong)

                        ScrollView(.horizontal, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(spacing: 0) {
                                    ForEach(areas) { a in
                                        IconGlyph(a.icon, size: 16, weight: .semibold)
                                            .foregroundStyle(Theme.textSoft)
                                            .frame(width: cellWidth, height: headHeight)
                                            .accessibilityElement()
                                            .accessibilityLabel(state.t(a.title))
                                    }
                                }
                                Hairline(color: Theme.lineStrong)
                                ForEach(reports) { r in
                                    HStack(spacing: 0) {
                                        ForEach(areas) { a in
                                            HeatCell(summary: stats[r.studentId]?[a])
                                                .frame(width: cellWidth, height: rowHeight)
                                                .accessibilityLabel("\(r.name), \(state.t(a.title))")
                                        }
                                    }
                                    Hairline()
                                }
                            }
                            .padding(.horizontal, 4)
                        }
                    }

                    // Key: which pictogram is which area, and what the washes mean.
                    VStack(alignment: .leading, spacing: 10) {
                        FlowLayout(spacing: 12, lineSpacing: 6, alignment: .leading) {
                            ForEach(areas) { a in
                                HStack(spacing: 5) {
                                    IconGlyph(a.icon, size: 11, weight: .semibold)
                                    Text(state.t(a.title))
                                        .font(.fun(12, .medium))
                                }
                                .foregroundStyle(Theme.textSoft)
                            }
                        }
                        Hairline()
                        FlowLayout(spacing: 14, lineSpacing: 6, alignment: .leading) {
                            ForEach([StrengthLevel.strong, .ok, .weak, .new], id: \.self) { level in
                                HStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(wash(level))
                                        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Theme.accent(for: level).main.opacity(0.5), lineWidth: 1))
                                        .frame(width: 14, height: 14)
                                    Text(state.t(level.title))
                                        .font(.fun(12, .medium))
                                        .foregroundStyle(Theme.textSoft)
                                }
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .card()
        }
    }

    private func wash(_ level: StrengthLevel) -> Color {
        level == .new ? Theme.cardAlt : Theme.accent(for: level).soft
    }
}

private struct HeatCell: View {
    var summary: StudentReport.AreaSummary?

    var body: some View {
        let level = summary?.level ?? .new
        let accent = Theme.accent(for: level)
        let practiced = (summary?.attempts ?? 0) >= 3
        let text = practiced ? "\(Int(((summary?.recentAccuracy ?? 0) * 100).rounded()))" : "–"
        Text(text)
            .font(.fun(15, .semibold))
            .foregroundStyle(practiced ? accent.ink : Theme.lockedText)
            .monospacedDigit()
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(practiced ? accent.soft : Color.clear)
                    .padding(4)
            )
            .accessibilityValue(practiced ? InsightsKit.pct(summary?.recentAccuracy ?? 0) : "–")
    }
}
