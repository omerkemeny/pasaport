import SwiftUI

// Building blocks shared by the progress dashboard and the teacher dashboard.
// They compose the screens as pages of a document: passport data fields (caption above value),
// ruled rows separated by hairlines, thin ink bars, and stamps — never a stack of identical cards.

// MARK: - Rules and fields

/// A printed rule: one hairline across (or down) the page.
struct Hairline: View {
    var vertical: Bool = false
    var color: Color = Theme.line

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
            .accessibilityHidden(true)
    }
}

/// A passport data field: a small caption with the value printed beneath it.
struct PassportField: View {
    var caption: String
    var value: String
    var valueColor: Color = Theme.text
    var size: CGFloat = 20
    /// Optional pictogram printed before the caption, in the caption's ink.
    var icon: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                if let icon { IconGlyph(icon, size: 11, weight: .semibold) }
                Text(caption)
                    .font(.fun(12, .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(Theme.textSoft)
            Text(value)
                .font(.fun(size, .bold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption): \(value)")
    }
}

/// One field of a `FieldStrip` / `FieldGrid`.
struct FieldSpec: Identifiable {
    var id: String { caption }
    var caption: String
    var value: String
    var color: Color = Theme.text
    var icon: String? = nil
}

/// Fields side by side, separated by vertical hairlines, like the data block of a passport page.
struct FieldStrip: View {
    var fields: [FieldSpec]
    var size: CGFloat = 20

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(fields.enumerated()), id: \.offset) { i, f in
                if i > 0 {
                    Hairline(vertical: true).padding(.horizontal, 10)
                }
                PassportField(caption: f.caption, value: f.value, valueColor: f.color, size: size, icon: f.icon)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Fields in rows of `columns`, rows divided by hairlines.
struct FieldGrid: View {
    var fields: [FieldSpec]
    var columns: Int = 3
    var size: CGFloat = 20

    var body: some View {
        let rows = stride(from: 0, to: fields.count, by: columns).map { Array(fields[$0..<min($0 + columns, fields.count)]) }
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                if i > 0 { Hairline() }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(0..<columns, id: \.self) { c in
                        if c > 0 { Hairline(vertical: true).padding(.horizontal, 10).opacity(c < row.count ? 1 : 0) }
                        if c < row.count {
                            let f = row[c]
                            PassportField(caption: f.caption, value: f.value, valueColor: f.color, size: size, icon: f.icon)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Heading of an inked list inside a sheet ("Your strong points", "Needs work").
struct InkListHeader: View {
    var icon: String
    var title: String
    var accent: Accent
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            IconGlyph(icon, size: 15, weight: .bold)
            Text(title)
                .font(.fun(17, .bold))
            Spacer(minLength: 4)
            if let trailing {
                Text(trailing)
                    .font(.fun(13, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSoft)
            }
        }
        .foregroundStyle(accent.ink)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Coloured tag naming a StrengthLevel ("Strong", "Needs work"…).
struct InsightLevelChip: View {
    @Environment(AppState.self) private var state
    var level: StrengthLevel

    var body: some View {
        Chip(text: state.t(level.title), accent: Theme.accent(for: level))
    }
}

/// Pictogram + title (+ optional subtitle) heading inside a sheet.
struct InsightCardHeader: View {
    var icon: String
    var title: String
    var subtitle: String? = nil
    var accent: Accent = Theme.blue

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            GlyphTile(icon: icon, accent: accent, size: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.fun(17, .bold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.fun(14, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ink bars and numbers

/// A thin line of ink along a ruled track. Grows from the leading edge once `revealed` turns true.
struct InkBar: View {
    var value: Double
    var accent: Accent = Theme.blue
    var height: CGFloat = 6
    var revealed: Bool = true

    var body: some View {
        GeometryReader { geo in
            let v = min(max(value, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.line)
                Capsule()
                    .fill(accent.main)
                    .frame(width: v <= 0 ? 0 : max(height, geo.size.width * v * (revealed ? 1 : 0)))
                    .opacity(revealed || v <= 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(InsightsKit.pct(value))
    }
}

/// A percentage that can count up: animate `value` from 0 and the digits roll with it.
struct CountingPercent: View, Animatable {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(InsightsKit.pct(value))
            .monospacedDigit()
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Ring of ink drawn around a number (readiness).
struct InkRing: View {
    var value: Double
    var ink: Color
    var track: Color
    var lineWidth: CGFloat = 7

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(value, 0), 1))
                .stroke(ink, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        // Clockwise from twelve o'clock in every language (a mirrored rotation would start it at six).
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: - Reveal once, when scrolled into view

private struct RevealViewportKey: EnvironmentKey { static let defaultValue: CGFloat = 800 }

extension EnvironmentValues {
    /// Height of the scroll view that hosts `revealOnScroll` content.
    var revealViewport: CGFloat {
        get { self[RevealViewportKey.self] }
        set { self[RevealViewportKey.self] = newValue }
    }
}

/// Put on a screen's ScrollView: names its coordinate space and measures its height.
private struct RevealScrollArea: ViewModifier {
    @State private var height: CGFloat = 800

    func body(content: Content) -> some View {
        content
            .coordinateSpace(name: InsightsKit.scrollSpace)
            .environment(\.revealViewport, height)
            .background(
                GeometryReader { g in
                    Color.clear
                        .onAppear { height = g.size.height }
                        .onChange(of: g.size.height) { _, h in height = h }
                }
            )
    }
}

/// Flips `revealed` to true (animated, unless Reduce Motion is on) the first time the view scrolls into sight.
private struct RevealOnScroll: ViewModifier {
    @Binding var revealed: Bool
    var animation: Animation
    @Environment(\.revealViewport) private var viewport
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.background(
            GeometryReader { g in
                let y = g.frame(in: .named(InsightsKit.scrollSpace)).minY
                Color.clear
                    .onAppear { check(y) }
                    .onChange(of: y) { _, new in check(new) }
                    .onChange(of: viewport) { _, _ in check(y) }
            }
        )
    }

    private func check(_ y: CGFloat) {
        guard !revealed, y < viewport - 40 else { return }
        if reduceMotion {
            revealed = true
        } else {
            withAnimation(animation) { revealed = true }
        }
    }
}

extension View {
    func revealScrollArea() -> some View { modifier(RevealScrollArea()) }

    func revealOnScroll(_ revealed: Binding<Bool>, animation: Animation = .easeOut(duration: 0.55)) -> some View {
        modifier(RevealOnScroll(revealed: revealed, animation: animation))
    }
}

// MARK: - Rows

/// Icon, title, bar and a percentage: the basic "how good is X" ruled row.
struct InsightMeterRow: View {
    var icon: String?
    var title: String
    var subtitle: String? = nil
    var value: Double
    var valueText: String
    var accent: Accent
    var titleIsRomanian: Bool = false
    var barHeight: CGFloat = 6
    var revealed: Bool = true

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let icon {
                IconGlyph(icon, size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textSoft)
                    .frame(width: 24, height: 22)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    titleText
                    Spacer(minLength: 4)
                    Text(valueText)
                        .font(.fun(17, .bold))
                        .foregroundStyle(accent == Theme.gray ? Theme.lockedText : accent.ink)
                        .monospacedDigit()
                }
                InkBar(value: value, accent: accent, height: barHeight, revealed: revealed)
                if let subtitle {
                    Text(subtitle)
                        .font(.fun(13, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var titleText: some View {
        if titleIsRomanian {
            Text(title).font(.print(16)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true).romanian()
        } else {
            Text(title).font(.fun(16, .semibold)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Kept for source compatibility: now a passport field (caption above value).
struct InsightStatTile: View {
    var icon: String
    var value: String
    var label: String
    var accent: Accent

    var body: some View {
        PassportField(caption: label, value: value, icon: icon)
    }
}

/// The mascot with a short note, for empty states. No bubble card: the note is printed on the page.
struct InsightEmptyState: View {
    var text: String
    var mood: Mascot.Mood = .thinking

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Mascot(mood: mood, size: 52)
            Text(text)
                .font(.fun(15, .medium))
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// One "most missed" ruled line: the Romanian item in print, its skill beneath, a count at the trailing edge.
struct InsightMissedRow: View {
    var label: String
    var skillTitle: String
    var areaIcon: String
    var chip: String
    var chipAccent: Accent = Theme.red

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconGlyph(areaIcon, size: 15, weight: .semibold)
                .foregroundStyle(Theme.textSoft)
                .frame(width: 22, height: 24)
            VStack(alignment: .leading, spacing: 3) {
                InsightRomanianText(text: label, font: .print(17))
                Text(skillTitle)
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(chip)
                .font(.fun(13, .semibold))
                .monospacedDigit()
                .foregroundStyle(chipAccent.ink)
                .padding(.top, 3)
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

/// Romanian text inside a page that may be Hebrew: set in print, read left to right, but hung from the
/// same edge as the surrounding column (the right edge in Hebrew) so it lines up with the text around it.
struct InsightRomanianText: View {
    var text: String
    var font: Font = .print(17)
    var color: Color = Theme.text
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .multilineTextAlignment(direction == .rightToLeft ? .trailing : .leading)
            .fixedSize(horizontal: false, vertical: true)
            .romanian()
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Modalities

struct InsightModalityRow: Identifiable {
    var id: String { modality.rawValue }
    var modality: Modality
    var attempts: Int
    var accuracy: Double
    var level: StrengthLevel
}

/// The four ways of answering, as a 2 × 2 block of fields, each with its own ink bar.
struct InsightModalityBars: View {
    @Environment(AppState.self) private var state
    var rows: [InsightModalityRow]
    @State private var revealed = false

    var body: some View {
        let pairs = stride(from: 0, to: rows.count, by: 2).map { Array(rows[$0..<min($0 + 2, rows.count)]) }
        VStack(spacing: 0) {
            ForEach(Array(pairs.enumerated()), id: \.offset) { i, pair in
                if i > 0 { Hairline().padding(.vertical, 12) }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(pair.enumerated()), id: \.element.id) { j, row in
                        if j > 0 { Hairline(vertical: true).padding(.horizontal, 12) }
                        cell(row)
                    }
                    if pair.count == 1 { Spacer().frame(maxWidth: .infinity) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .revealOnScroll($revealed)
    }

    private func cell(_ row: InsightModalityRow) -> some View {
        let practiced = row.attempts > 0
        let accent = practiced ? InsightsKit.accuracyAccent(row.accuracy) : Theme.gray
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                IconGlyph(row.modality.icon, size: 12, weight: .semibold)
                Text(state.t(row.modality.title))
                    .font(.fun(13, .medium))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Theme.textSoft)
            Text(practiced ? InsightsKit.pct(row.accuracy) : "–")
                .font(.fun(22, .bold))
                .monospacedDigit()
                .foregroundStyle(practiced ? Theme.text : Theme.lockedText)
            InkBar(value: practiced ? row.accuracy : 0, accent: accent, height: 5, revealed: revealed)
            Text(practiced ? state.t("\(row.attempts) תשובות", "\(row.attempts) answers") : state.t("עוד לא תורגל", "Not practiced yet"))
                .font(.fun(12, .regular))
                .foregroundStyle(Theme.textSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    static func rows(from insights: Insights) -> [InsightModalityRow] {
        insights.modalities.map { m in
            let recent = Insights.recentAccuracy(m.stat)
            return InsightModalityRow(
                modality: m.modality, attempts: m.stat.attempts, accuracy: recent,
                level: StrengthLevel.classify(attempts: m.stat.attempts, mastery: m.stat.mastery, recentAccuracy: recent))
        }
    }

    static func rows(from report: StudentReport) -> [InsightModalityRow] {
        Modality.allCases.map { m in
            let s = report.modalities[m.rawValue]
            return InsightModalityRow(modality: m, attempts: s?.attempts ?? 0, accuracy: s?.recentAccuracy ?? 0, level: s?.level ?? .new)
        }
    }
}

// MARK: - Charts (drawn in ink)

/// Seven days of XP drawn in ink on a ruled baseline, with the daily goal as a dashed rule.
/// Past days are navy ink, today is blue ink; the bars grow once when the chart first comes into view.
struct XPWeekChart: View {
    struct Day: Identifiable {
        var id: String
        var label: String
        var xp: Int
        var isToday: Bool
    }

    var days: [Day]
    var goal: Int
    var chartHeight: CGFloat = 132
    @State private var revealed = false

    var body: some View {
        let maxXP = max(goal, days.map(\.xp).max() ?? 0, 1)
        let valueSpace: CGFloat = 18
        let barArea = chartHeight - valueSpace
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                // Goal rule.
                GeometryReader { geo in
                    let y = geo.size.height - barArea * CGFloat(goal) / CGFloat(maxXP)
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                    .stroke(Theme.gold.main, style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                }
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(days) { d in
                        bar(d, maxXP: maxXP, barArea: barArea)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: chartHeight)
            .overlay(alignment: .bottom) { Hairline(color: Theme.lineStrong) }
            HStack(spacing: 0) {
                ForEach(days) { d in
                    Text(d.label)
                        .font(.fun(12, d.isToday ? .bold : .medium))
                        .foregroundStyle(d.isToday ? Theme.blue.ink : Theme.textSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .revealOnScroll($revealed, animation: .spring(response: 0.55, dampingFraction: 0.86))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days.map { "\($0.label) \($0.xp) XP" }.joined(separator: ", "))
    }

    private func bar(_ d: Day, maxXP: Int, barArea: CGFloat) -> some View {
        let ink: Color = d.isToday ? Theme.blue.main : Theme.text.opacity(0.78)
        let h = d.xp == 0 ? 0 : max(6, barArea * CGFloat(d.xp) / CGFloat(maxXP))
        return VStack(spacing: 4) {
            if d.xp > 0 {
                Text("\(d.xp)")
                    .font(.fun(12, d.isToday ? .bold : .medium))
                    .foregroundStyle(d.isToday ? Theme.blue.ink : Theme.textSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .monospacedDigit()
                    .opacity(revealed ? 1 : 0)
            }
            UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous)
                .fill(ink)
                .frame(width: 14, height: revealed ? h : 0)
        }
    }
}

/// Small line chart drawn in ink (oldest → newest; mirrored in RTL so time flows the reading way).
struct XPSparkline: View {
    var values: [Int]
    var accent: Accent = Theme.blue

    var body: some View {
        GeometryReader { geo in
            let pts = points(in: geo.size)
            ZStack {
                // Ruled baseline.
                Path { p in
                    p.move(to: CGPoint(x: 0, y: geo.size.height - 0.5))
                    p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height - 0.5))
                }
                .stroke(Theme.lineStrong, lineWidth: 1)
                if pts.count > 1 {
                    Path { p in
                        p.move(to: CGPoint(x: pts[0].x, y: geo.size.height))
                        for pt in pts { p.addLine(to: pt) }
                        p.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: geo.size.height))
                        p.closeSubpath()
                    }
                    .fill(accent.main.opacity(0.08))
                    Path { p in
                        p.move(to: pts[0])
                        for pt in pts.dropFirst() { p.addLine(to: pt) }
                    }
                    .stroke(accent.main, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    ForEach(Array(pts.enumerated()), id: \.offset) { i, pt in
                        Circle()
                            .fill(values[i] > 0 ? accent.main : Theme.card)
                            .overlay(Circle().strokeBorder(values[i] > 0 ? accent.main : Theme.lineStrong, lineWidth: 1))
                            .frame(width: i == pts.count - 1 ? 9 : 6, height: i == pts.count - 1 ? 9 : 6)
                            .position(pt)
                    }
                }
            }
        }
        .flipsForRightToLeftLayoutDirection(true)
        .accessibilityElement()
        .accessibilityLabel(values.map(String.init).joined(separator: ", "))
    }

    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
        let maxV = CGFloat(max(values.max() ?? 1, 1))
        let inset: CGFloat = 6
        let w = size.width - inset * 2
        let h = size.height - inset * 2
        return values.enumerated().map { i, v in
            CGPoint(x: inset + w * CGFloat(i) / CGFloat(values.count - 1),
                    y: inset + h * (1 - CGFloat(v) / maxV))
        }
    }
}

// MARK: - QR

/// Crisp QR code image on a white tile (QR needs dark-on-light even in dark mode).
struct QRCodeImage: View {
    var text: String

    var body: some View {
        if let cg = InsightsKit.qrImage(for: text) {
            Image(decorative: cg, scale: 1)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .padding(14)
                .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Color.white))
        } else {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.textSoft)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.cardAlt))
        }
    }
}
