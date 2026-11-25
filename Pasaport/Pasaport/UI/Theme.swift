import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// Visual identity: the inside of a passport.
//
// Light mode is the *inside pages* — cool security paper with a faint guilloche, navy ink, coloured
// stamp inks. Dark mode is the *cover* — burgundy leather with gold foil (Romanian passports are burgundy).
// Romanian, the language being learned, is always set in a serif "print" face; the interface around it is
// plain sans. Rewards are ink stamps, never emoji.

// MARK: - Colors

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    /// Color that adapts to light / dark mode.
    init(light: UInt32, dark: UInt32) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
        #else
        self.init(hex: light)
        #endif
    }
}

/// One stamp ink: the solid colour, a darker edge, a pale wash for backgrounds, and a readable text colour.
struct Accent: Hashable {
    var main: Color
    var shadow: Color
    var soft: Color
    /// Text / icon colour that stays readable on `soft` and on pages (at least 4.5:1 in both colour schemes).
    var ink: Color
    /// Text color that is readable on `main`.
    var onMain: Color = .white
}

enum Theme {
    // Surfaces — light: security paper; dark: the burgundy cover.
    static let bg = Color(light: 0xE8EDF2, dark: 0x1B0E12)
    static let card = Color(light: 0xFBFCFD, dark: 0x2A161B)
    static let cardAlt = Color(light: 0xF0F3F7, dark: 0x351D23)
    static let line = Color(light: 0xD3DBE5, dark: 0x4C2C34)
    static let lineStrong = Color(light: 0xB4C0CF, dark: 0x6A404A)
    static let text = Color(light: 0x14233F, dark: 0xF4E8D0)
    static let textSoft = Color(light: 0x52627C, dark: 0xC6AEA4)
    static let locked = Color(light: 0xDCE2EA, dark: 0x3B2329)
    static let lockedShadow = Color(light: 0xC3CCD8, dark: 0x2B181D)
    static let lockedText = Color(light: 0x74829A, dark: 0x9E857C)
    /// Faint lines of the guilloche security pattern.
    static let guilloche = Color(light: 0xC4D0DE, dark: 0x4A2A32)

    // Brand
    /// Passport cover: burgundy with gold foil lettering.
    static let burgundy = Accent(main: Color(light: 0x7A1E2C, dark: 0x9C2A3C), shadow: Color(light: 0x57131E, dark: 0x6E1B29),
                                 soft: Color(light: 0xF4E4E6, dark: 0x3F1B23), ink: Color(light: 0x7A1E2C, dark: 0xF2B9C1),
                                 onMain: Color(hex: 0xF5E3A8))
    static let gold = Accent(main: Color(light: 0xC9A227, dark: 0xDDB94C), shadow: Color(light: 0x9A7A10, dark: 0xB18F26),
                             soft: Color(light: 0xF6EFD6, dark: 0x3B2F14), ink: Color(light: 0x6B5106, dark: 0xECCB6C),
                             onMain: Color(hex: 0x2A1E00))

    // Stamp inks
    static let blue = Accent(main: Color(light: 0x1F4FA3, dark: 0x5C8EE2), shadow: Color(light: 0x163B7C, dark: 0x3E6CB8),
                             soft: Color(light: 0xE1E9F7, dark: 0x1B2641), ink: Color(light: 0x1B4690, dark: 0xAAC5F3))
    static let red = Accent(main: Color(light: 0xC2262E, dark: 0xE1565D), shadow: Color(light: 0x951B22, dark: 0xB03A40),
                            soft: Color(light: 0xFAE4E5, dark: 0x41181D), ink: Color(light: 0xA81E26, dark: 0xF3A4A8))
    static let green = Accent(main: Color(light: 0x1E7F5C, dark: 0x40AF86), shadow: Color(light: 0x145F44, dark: 0x2B8764),
                              soft: Color(light: 0xDEF0E9, dark: 0x15332B), ink: Color(light: 0x17694C, dark: 0x90DEBF))
    static let purple = Accent(main: Color(light: 0x5E3A9E, dark: 0x8F6BD2), shadow: Color(light: 0x452A78, dark: 0x6B4BAA),
                               soft: Color(light: 0xEBE4F5, dark: 0x2B2046), ink: Color(light: 0x52318C, dark: 0xC8B3F1))
    static let orange = Accent(main: Color(light: 0xC96A12, dark: 0xE18B36), shadow: Color(light: 0x9C500A, dark: 0xB56C22),
                               soft: Color(light: 0xF9EAD8, dark: 0x3E2913), ink: Color(light: 0x8F4A08, dark: 0xF3BD86))
    static let teal = Accent(main: Color(light: 0x0F7F85, dark: 0x36ABB1), shadow: Color(light: 0x0A5F64, dark: 0x23868B),
                             soft: Color(light: 0xDBEFF0, dark: 0x133235), ink: Color(light: 0x0B666B, dark: 0x8BDADE))
    static let pink = Accent(main: Color(light: 0xB03A6E, dark: 0xD56B9A), shadow: Color(light: 0x8A2A54, dark: 0xA94E79),
                             soft: Color(light: 0xF7E3ED, dark: 0x3E1B2C), ink: Color(light: 0x952C5B, dark: 0xF1AAC9))
    /// Older call sites say "yellow"; in this identity that is gold foil.
    static let yellow = gold
    /// The "real thing" surfaces (mock interview) wear the passport cover.
    static let passport = Accent(main: Color(light: 0x6E1524, dark: 0x7A1E2C), shadow: Color(light: 0x4B0D18, dark: 0x53121D),
                                 soft: Color(light: 0xF4E4E6, dark: 0x3F1B23), ink: Color(light: 0x6E1524, dark: 0xF0D58A),
                                 onMain: Color(hex: 0xF0D58A))
    static let gray = Accent(main: locked, shadow: lockedShadow, soft: cardAlt, ink: lockedText, onMain: lockedText)

    static func accent(named name: String) -> Accent {
        switch name {
        case "blue": return blue
        case "yellow", "gold": return gold
        case "red": return red
        case "green": return green
        case "purple": return purple
        case "orange": return orange
        case "teal": return teal
        case "pink": return pink
        case "burgundy": return burgundy
        default: return blue
        }
    }

    static func accent(for level: StrengthLevel) -> Accent {
        switch level {
        case .strong: return green
        case .ok: return gold
        case .weak: return red
        case .new: return gray
        }
    }

    static func accent(for area: SkillArea) -> Accent {
        switch area {
        case .vocab: return green
        case .verbs: return orange
        case .nouns: return teal
        case .articles: return pink
        case .adjectives: return purple
        case .numerals: return blue
        case .questions: return gold
        case .pronouns: return teal
        case .phrases: return pink
        case .interview: return burgundy
        case .civics: return blue
        }
    }

    // Shape: paper has modest corners; only stamps are round.
    static let radius: CGFloat = 14
    static let radiusSmall: CGFloat = 9
    static let ledge: CGFloat = 0
}

// MARK: - Typography

extension Font {
    /// Interface text (Hebrew / English): the system sans, set a little tighter and heavier than default.
    static func fun(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    /// Romanian "print": the serif face used for everything in the language being learned.
    static func print(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

extension View {
    /// Romanian text: always left-to-right (even inside the Hebrew interface) and set in the serif print face.
    func romanian() -> some View {
        environment(\.layoutDirection, .leftToRight)
            .fontDesign(.serif)
    }
}

// MARK: - Localisation helper

extension AppState {
    /// Inline bilingual UI string: `state.t("שלום", "Hello")`.
    func t(_ he: String, _ en: String) -> String { lang == .he ? AppState.rtl(he) : en }
    func t(_ text: LText) -> String { lang == .he ? AppState.rtl(text.he) : text.en }
    func t(_ text: LText?) -> String { text.map { t($0) } ?? "" }

    /// Hebrew text with Romanian inside it needs help from the bidi algorithm: a leading right-to-left
    /// mark fixes the paragraph direction, and every Latin run ("-oară: bunic → bunică", "(un, o, niște)",
    /// "1–15") is wrapped in a left-to-right isolate so its punctuation stays attached to it.
    static func rtl(_ s: String) -> String {
        guard s.unicodeScalars.contains(where: { (0x0590...0x05FF).contains($0.value) }) else { return s }
        return "\u{200F}" + BidiText.segments(s).map { $0.isLatin ? "\u{2066}" + $0.text + "\u{2069}" : $0.text }.joined()
    }

    /// Explanation text with the Romanian words tinted, so they stand out from the Hebrew / English around them.
    func rich(_ text: LText, tint: Color = Theme.blue.ink) -> AttributedString {
        guard lang == .he else { return AttributedString(text.en) }
        var out = AttributedString("\u{200F}")
        for seg in BidiText.segments(text.he) {
            if seg.isLatin {
                var part = AttributedString("\u{2066}" + seg.text + "\u{2069}")
                part.foregroundColor = tint
                out += part
            } else {
                out += AttributedString(seg.text)
            }
        }
        return out
    }
}

/// Splits mixed Hebrew / Latin text into runs.
enum BidiText {
    struct Segment { var text: String; var isLatin: Bool }

    private static func isLatin(_ c: Character) -> Bool {
        guard let u = c.unicodeScalars.first?.value else { return false }
        return (0x41...0x5A).contains(u) || (0x61...0x7A).contains(u) || (0xC0...0x24F).contains(u)
    }
    private static func isDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }
    /// Characters that may sit inside a Latin run without ending it.
    private static let inner: Set<Character> = [" ", "-", "–", "/", "→", ",", ":", ";", "'", "’", "!", "?", ".", "=", "+", "…", "„", "”", "“", "\"", "(", ")", "*", "_", "•"]

    static func segments(_ s: String) -> [Segment] {
        let chars = Array(s)
        var out: [Segment] = []
        var plain = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            // A hyphen opens a Romanian suffix ("-ul") unless it is glued to a Hebrew prefix ("ו-frate").
            let afterHebrew = i > 0 && chars[i - 1].unicodeScalars.contains { (0x05D0...0x05EA).contains($0.value) }
            let opensWithMark = (c == "-" || c == "„") && i + 1 < chars.count && isLatin(chars[i + 1]) && !afterHebrew
            guard isLatin(c) || isDigit(c) || opensWithMark else {
                plain.append(c)
                i += 1
                continue
            }
            // Extend to the last Latin letter / digit before the next Hebrew (or other) character.
            var last = isLatin(c) || isDigit(c) ? i : i + 1
            var hasLatin = isLatin(c) || opensWithMark
            var k = i + 1
            while k < chars.count {
                let ch = chars[k]
                if isLatin(ch) { last = k; hasLatin = true } else if isDigit(ch) { last = k } else if !inner.contains(ch) { break }
                k += 1
            }
            var end = last
            // Punctuation glued to the Romanian belongs to it: "Bravo!", "Ce faci?", a suffix written "a-".
            if end + 1 < chars.count, ["!", "?", "-"].contains(chars[end + 1]), hasLatin,
               end + 2 >= chars.count || !isLatin(chars[end + 2]) {
                end += 1
            }
            let run = String(chars[i...end])
            let isRange = !hasLatin && run.contains(where: { $0 == "–" || $0 == "-" }) && run.filter(isDigit).count >= 2
            if hasLatin || isRange {
                // Balance a closing bracket that was opened inside the run.
                var text = run
                if text.filter({ $0 == "(" }).count > text.filter({ $0 == ")" }).count, end + 1 < chars.count, chars[end + 1] == ")" {
                    text.append(")")
                    end += 1
                }
                // Keep a leading suffix hyphen on the same line as its word.
                if text.hasPrefix("-") { text = "-\u{2060}" + text.dropFirst() }
                if !plain.isEmpty { out.append(Segment(text: plain, isLatin: false)); plain = "" }
                out.append(Segment(text: text, isLatin: true))
                i = end + 1
            } else {
                // Plain number: leave it to the surrounding text.
                plain.append(contentsOf: String(chars[i...last]))
                i = last + 1
            }
        }
        if !plain.isEmpty { out.append(Segment(text: plain, isLatin: false)) }
        return out
    }
}

// MARK: - Buttons

/// A stamped label: a flat block of ink that presses into the paper.
/// (`ledge` is kept for source compatibility; this identity has no 3D ledges.)
struct PressableStyle: ButtonStyle {
    var accent: Accent = Theme.blue
    var radius: CGFloat = Theme.radius
    var ledge: CGFloat = 0
    var filled: Bool = true
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && enabled
        let face = enabled ? (filled ? accent.main : Theme.card) : Theme.locked
        let edge = enabled ? (filled ? accent.shadow : Theme.lineStrong) : Theme.lockedShadow
        let fg = enabled ? (filled ? accent.onMain : accent.ink) : Theme.lockedText
        let shape = RoundedRectangle(cornerRadius: min(radius, 22), style: .continuous)
        return configuration.label
            .foregroundStyle(fg)
            // Printed-label depth: one tight shadow under the block only (never under the label), gone while pressed.
            .background(
                shape.fill(face)
                    .shadow(color: Theme.text.opacity(pressed || !enabled ? 0 : 0.14), radius: 0, x: 0, y: pressed ? 0 : 2)
            )
            .overlay(shape.strokeBorder(edge.opacity(filled ? 0.55 : 1), lineWidth: filled ? 1 : 1.5))
            .scaleEffect(pressed ? 0.97 : 1)
            .offset(y: pressed ? 2 : 0)
            .brightness(pressed ? -0.04 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: pressed)
    }
}

/// Full-width primary action ("Check", "Continue").
struct BigButton: View {
    var title: String
    var accent: Accent = Theme.green
    var enabled: Bool = true
    var filled: Bool = true
    var icon: String? = nil
    var action: () -> Void

    var body: some View {
        Button {
            guard enabled else { return }
            action()
        } label: {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .bold)) }
                Text(title)
                    .font(.fun(17, .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(accent: accent, filled: filled, enabled: enabled))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Pages

/// A sheet of paper: hairline edge and the faintest lift off the desk.
struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    var fill: Color = Theme.card
    var stroke: Color = Theme.line
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        content
            .padding(padding)
            // The border sits under the content (not over it), so a word note that pops out of the card is not crossed by it.
            .background(shape.strokeBorder(stroke, lineWidth: 1))
            .background(shape.fill(fill).shadow(color: Theme.text.opacity(0.05), radius: 5, x: 0, y: 2))
    }
}

extension View {
    func card(padding: CGFloat = 16, fill: Color = Theme.card, stroke: Color = Theme.line) -> some View {
        modifier(CardModifier(padding: padding, fill: fill, stroke: stroke))
    }

    /// Standard screen background: security paper with its guilloche.
    func screenBackground() -> some View {
        background(PaperBackground().ignoresSafeArea())
    }
}

// MARK: - Progress

/// A line of ink being drawn along a ruled track.
struct FunProgressBar: View {
    var value: Double
    var accent: Accent = Theme.green
    var height: CGFloat = 16
    var track: Color = Theme.line

    var body: some View {
        let h = min(height, 12)
        GeometryReader { geo in
            let v = min(max(value, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(accent.main)
                    .frame(width: v <= 0 ? 0 : max(h, geo.size.width * v))
            }
        }
        .frame(height: h)
        .frame(height: height)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
        .accessibilityElement()
        .accessibilityValue("\(Int(value * 100))%")
    }
}

/// Circular progress ring with centered content.
struct ProgressRing<Content: View>: View {
    var value: Double
    var accent: Accent = Theme.green
    var lineWidth: CGFloat = 10
    @ViewBuilder var content: () -> Content

    var body: some View {
        let w = min(lineWidth, 8)
        ZStack {
            Circle().stroke(Theme.line, lineWidth: w)
            Circle()
                .trim(from: 0, to: min(max(value, 0), 1))
                .stroke(accent.main, style: StrokeStyle(lineWidth: w, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.7, dampingFraction: 0.8), value: value)
            content()
        }
    }
}

// MARK: - Small pieces

/// A tag, like the printed labels on a document. `icon` may be an SF Symbol name or a legacy emoji.
struct Chip: View {
    var text: String
    var accent: Accent = Theme.blue
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let icon { IconGlyph(icon, size: 12, weight: .bold) }
            Text(text).font(.fun(13, .semibold)).lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .foregroundStyle(accent.ink)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(accent.soft))
    }
}

/// A passport data field: small caption, value beneath it.
struct StatPill: View {
    var icon: String
    var value: String
    var accent: Accent
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let caption {
                Text(caption)
                    .font(.fun(10, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .lineLimit(1)
                    .fixedSize()
            }
            HStack(spacing: 4) {
                IconGlyph(icon, size: 13, weight: .bold).foregroundStyle(accent.main)
                Text(value)
                    .font(.fun(16, .bold))
                    .foregroundStyle(Theme.text)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(caption.map { "\($0): \(value)" } ?? value)
    }
}

/// Section heading with a small cross-stitch mark, borrowed from Romanian embroidery.
struct SectionTitle: View {
    var text: String
    var body: some View {
        HStack(spacing: 10) {
            StitchMark(color: Theme.burgundy.main)
                .frame(width: 22, height: 10)
            Text(text)
                .font(.fun(19, .bold))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 0)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// Round button that reads Romanian text aloud.
struct SpeakerButton: View {
    var text: String
    var size: CGFloat = 48
    var accent: Accent = Theme.blue
    var slow: Bool = false
    /// Draws a slow ring around the button until it is first pressed: "the audio is here, and it waits for you".
    var invite: Bool = false
    @State private var bounce = false
    @State private var played = false
    @State private var ring = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            Speech.shared.speak(text, slow: slow)
            bounce.toggle()
            played = true
        } label: {
            Image(systemName: slow ? "tortoise.fill" : "speaker.wave.2.fill")
                .font(.system(size: size * 0.38, weight: .semibold))
                .frame(width: size, height: size)
                .symbolEffect(.bounce, value: bounce)
        }
        .buttonStyle(PressableStyle(accent: accent, radius: size / 2))
        .clipShape(Circle())
        .background {
            if invite && !played && !reduceMotion {
                Circle().stroke(accent.main.opacity(0.45), lineWidth: 2)
                    .scaleEffect(ring ? 1.32 : 1)
                    .opacity(ring ? 0 : 1)
                    .onAppear { withAnimation(.easeOut(duration: 1.7).repeatForever(autoreverses: false)) { ring = true } }
            }
        }
        .accessibilityLabel(slow ? "Play slowly" : "Play audio")
    }
}

/// Wrapping layout for word tiles and chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 10
    var alignment: HorizontalAlignment = .center

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = computeRows(maxWidth: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x: CGFloat
            switch alignment {
            case .leading: x = bounds.minX
            case .trailing: x = bounds.maxX - row.width
            default: x = bounds.minX + (bounds.width - row.width) / 2
            }
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for (i, sub) in subviews.enumerated() {
            let size = sub.sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > maxWidth, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(i)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - Celebration

/// Gold-leaf flakes drifting down: a calmer, on-theme stand-in for rainbow confetti.
struct ConfettiView: View {
    var count: Int = 90
    var duration: Double = 3.2
    @State private var start = Date()

    private struct Piece {
        var x: Double
        var drift: Double
        var delay: Double
        var speed: Double
        var size: Double
        var spin: Double
        var color: Color
    }

    private let pieces: [Piece]

    init(count: Int = 90, duration: Double = 3.2) {
        self.count = count
        self.duration = duration
        let colors: [Color] = [Theme.gold.main, Theme.gold.main, Theme.gold.shadow, Theme.burgundy.main, Theme.blue.main]
        var rng = SystemRandomNumberGenerator()
        pieces = (0..<min(count, 60)).map { i in
            Piece(x: Double.random(in: 0...1, using: &rng),
                  drift: Double.random(in: -0.12...0.12, using: &rng),
                  delay: Double.random(in: 0...0.9, using: &rng),
                  speed: Double.random(in: 0.45...0.9, using: &rng),
                  size: Double.random(in: 5...10, using: &rng),
                  spin: Double.random(in: 1.5...5, using: &rng),
                  color: colors[i % colors.count])
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t < duration + 1.5 else { return }
                for p in pieces {
                    let local = t - p.delay
                    guard local > 0 else { continue }
                    let progress = local * p.speed / duration
                    guard progress < 1.25 else { continue }
                    let x = (p.x + p.drift * progress + 0.03 * sin(local * 2 + p.spin)) * size.width
                    let y = -20 + progress * (size.height + 40)
                    let fade = progress > 0.8 ? max(0, 1 - (progress - 0.8) / 0.45) : 1
                    var piece = ctx
                    piece.opacity = fade * 0.9
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(local * p.spin))
                    // A flake seen edge-on thins out as it tumbles.
                    let h = p.size * (0.25 + 0.75 * abs(cos(local * p.spin * 0.8)))
                    let rect = CGRect(x: -p.size / 2, y: -h / 2, width: p.size, height: h)
                    piece.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(p.color))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { start = Date() }
    }
}

// MARK: - Shake effect for wrong answers

struct Shake: GeometryEffect {
    var travel: CGFloat = 8
    var shakes: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * shakes * 2), y: 0))
    }
}
