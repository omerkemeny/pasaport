import SwiftUI

/// A unit's passport stamp, drawn as a postmark: the city around the top of the ring, ROMÂNIA around the
/// bottom, the unit's pictogram in the middle. Earned stamps are inked in the section colour and sit
/// slightly crooked, as if stamped by hand; unearned ones are a blind emboss in the paper.
struct StampView: View {
    var unit: CourseUnit
    var accent: Accent
    var earned: Bool = true
    var size: CGFloat = 110

    /// Stable pseudo-random tilt per unit so a page of stamps looks hand-stamped.
    private var tilt: Double {
        let h = unit.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Double(h % 15) - 7
    }

    var body: some View {
        let ink = earned ? accent.ink : Theme.lineStrong
        let city = unit.stamp.uppercased()
        // Long names ("DROBETA-TURNU SEVERIN") shrink to stay on the upper arc.
        let cityFont = min(size * 0.115, size * 1.9 / CGFloat(max(city.count, 6)))
        ZStack {
            if earned {
                Circle().fill(accent.soft.opacity(0.75))
                Rosette(petals: 16, depth: 0.16, strands: 2)
                    .stroke(ink.opacity(0.18), lineWidth: 0.6)
                    .padding(size * 0.2)
            }
            Circle().strokeBorder(ink, lineWidth: max(1.2, size * 0.035))
            Circle()
                .strokeBorder(ink.opacity(earned ? 0.75 : 0.8), style: StrokeStyle(lineWidth: max(0.8, size * 0.012), dash: earned ? [] : [size * 0.03, size * 0.03]))
                .padding(size * 0.2)
            ArcText(text: city, radius: size * 0.385, fontSize: cityFont, top: true)
                .foregroundStyle(ink)
            ArcText(text: "ROMÂNIA", radius: size * 0.385, fontSize: size * 0.085, top: false)
                .foregroundStyle(ink.opacity(earned ? 0.85 : 0.7))
            // Small stars separate the two arcs, as on real postmarks.
            ForEach([0.0, 180.0], id: \.self) { a in
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.05))
                    .foregroundStyle(ink.opacity(0.8))
                    .offset(x: -size * 0.385)
                    .rotationEffect(.degrees(a))
            }
            IconGlyph(unit.icon, size: size * 0.26, weight: .semibold)
                .foregroundStyle(ink.opacity(earned ? 1 : 0.7))
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(earned ? tilt : 0))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel(unit.stamp)
    }
}

/// Text set along the top or the bottom of a circle, always reading left to right.
struct ArcText: View {
    var text: String
    var radius: CGFloat
    var fontSize: CGFloat
    /// True: along the top, letters upright. False: along the bottom, letters upright too (so the baseline flips).
    var top: Bool

    /// Rough advance width of a serif capital, in ems, so narrow and wide letters are spaced evenly.
    private static func advance(_ ch: Character) -> Double {
        switch ch {
        case "I", "Î", "J", "1", ".", ",", "'": return 0.44
        case " ": return 0.36
        case "-": return 0.42
        case "M", "W": return 0.98
        case "L", "T", "E", "F", "S", "Ș", "Ț", "P": return 0.66
        default: return 0.76
        }
    }

    var body: some View {
        let chars = Array(text)
        let widths = chars.map { ArcText.advance($0) }
        let perEm = Double(fontSize / radius) * 180 / .pi
        let total = widths.reduce(0, +) * perEm
        // Centre angle of each letter along the arc.
        let centers: [Double] = {
            var out: [Double] = []
            var x = 0.0
            for w in widths {
                out.append((x + w / 2) * perEm - total / 2)
                x += w
            }
            return out
        }()
        ZStack {
            ForEach(Array(chars.enumerated()), id: \.offset) { i, ch in
                let angle = top ? centers[i] : -centers[i]
                Text(String(ch))
                    .font(.system(size: fontSize, weight: .bold, design: .serif))
                    .rotationEffect(.degrees(top ? 0 : 180))
                    .offset(y: -radius)
                    .rotationEffect(.degrees(top ? angle : angle + 180))
            }
        }
    }
}

/// The stamp slamming onto the page (lesson summary, when a unit is completed):
/// a gold rosette draws itself, then the stamp drops and thumps.
struct StampSlam: View {
    var unit: CourseUnit
    var accent: Accent
    @State private var landed = false
    @State private var drawn = false

    var body: some View {
        ZStack {
            Rosette(petals: 18, depth: 0.2, strands: 3)
                .trim(from: 0, to: drawn ? 1 : 0)
                .stroke(Theme.gold.main.opacity(0.8), lineWidth: 1)
                .frame(width: 230, height: 230)
            StampView(unit: unit, accent: accent, size: 156)
                .scaleEffect(landed ? 1 : 2.4)
                .opacity(landed ? 1 : 0)
                .blur(radius: landed ? 0 : 4)
                .rotationEffect(.degrees(landed ? 0 : -14))
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.4)) { drawn = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.55)) { landed = true }
                Feedback.stamp()
            }
        }
    }
}
