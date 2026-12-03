import SwiftUI

// One icon language for the whole app: single-colour pictograms that print in the ink of whatever
// surrounds them (a stamp, a tag, a data field). No emoji anywhere in the interface.
//
// Content and older code still name icons by emoji; `IconGlyph` translates those to pictograms, so the
// lesson files do not need to change.

enum Glyphs {
    /// Emoji → SF Symbol. Keys are compared without variation selectors.
    private static let table: [String: String] = [
        // Roadmap units
        "👋": "hand.wave.fill", "🙋": "person.text.rectangle.fill", "👨‍👩‍👧": "figure.2.and.child.holdinghands",
        "🔢": "number", "📅": "calendar", "⏰": "alarm.fill", "🎨": "paintpalette.fill", "🛋": "sofa.fill",
        "🚌": "bus.fill", "🍎": "fork.knife", "🔁": "arrow.triangle.2.circlepath", "❓": "questionmark",
        "🕵": "magnifyingglass", "🏠": "house.fill", "🛒": "cart.fill", "🧱": "square.stack.3d.up.fill",
        "👯": "person.2.fill", "🔤": "textformat.abc", "🌈": "circle.lefthalf.filled", "📏": "ruler.fill",
        "🕰": "clock.fill", "🥇": "medal.fill", "⚡": "bolt.fill", "🌀": "arrow.triangle.branch", "🎯": "target",
        "🧭": "safari.fill", "💞": "heart.fill", "🏡": "house.lodge.fill", "🍲": "frying.pan.fill",
        "⌛": "hourglass", "🏃": "figure.run", "🗺": "map.fill", "💼": "briefcase.fill", "🩺": "stethoscope",
        "🌦": "cloud.sun.rain.fill", "🔗": "link", "💬": "bubble.left.and.bubble.right.fill",
        "🧠": "brain.head.profile", "🪪": "person.crop.rectangle.fill", "🌳": "tree.fill",
        "🧑‍💻": "laptopcomputer", "💛": "heart.text.square.fill", "🏢": "building.2.fill", "✋": "hand.raised.fill",
        "🎙": "mic.fill", "🚩": "flag.fill", "🏔": "mountain.2.fill", "⚔": "shield.lefthalf.filled",
        "⚖": "scalemass.fill", "🎻": "music.note", "🥚": "gift.fill", "🏆": "trophy.fill",
        "🏷": "tag.fill", "🏙": "signpost.right.fill", "💊": "pills.fill", "🛏": "bed.double.fill",
        "👷": "wrench.and.screwdriver.fill", "🚆": "tram.fill", "🎭": "theatermasks.fill", "❄": "snowflake",
        "💇": "comb.fill", "😊": "face.smiling.inverse", "🏖": "beach.umbrella.fill", "🚫": "nosign",
        // Sections
        "🚶": "figure.walk", "🧩": "puzzlepiece.fill", "📚": "books.vertical.fill", "🎤": "mic.fill",
        "🇷🇴": "globe.europe.africa.fill",
        // Skill areas and modalities
        "👥": "person.2.fill", "🏛": "building.columns.fill", "👀": "eye.fill", "👂": "ear.fill",
        "✍": "pencil", "🗣": "waveform",
        // Stats, rewards, status
        "🔥": "flame.fill", "🛂": "checkmark.seal.fill", "⭐": "star.fill", "🌟": "sparkles", "✅": "checkmark.circle.fill",
        "⏱": "stopwatch.fill", "🚀": "arrow.up.forward.circle.fill", "🎉": "party.popper.fill", "📗": "book.closed.fill",
        "🎓": "graduationcap.fill", "💎": "diamond.fill", "🌋": "flame.circle.fill", "🧳": "suitcase.fill",
        "🧑‍🏫": "person.wave.2.fill", "💪": "figure.strengthtraining.traditional", "📘": "book.closed.fill",
        "📖": "book.fill", "🔎": "magnifyingglass", "💡": "lightbulb.fill", "🤷": "questionmark.circle",
        "⏭": "forward.end.fill", "🏁": "flag.checkered", "👍": "hand.thumbsup.fill", "➕": "plus", "📝": "square.and.pencil",
        "🔒": "lock.fill", "✨": "sparkles", "🌱": "leaf.fill", "😴": "moon.zzz.fill", "🧗": "figure.climbing",
        "❗": "exclamationmark", "📥": "tray.and.arrow.down.fill", "🙂": "person.fill", "🦊": "person.fill",
        "🐾": "pawprint.fill", "♾": "infinity", "∞": "infinity", "🧑‍💼": "person.fill", "🗓": "calendar",
        "📈": "chart.line.uptrend.xyaxis", "📊": "chart.bar.fill", "🔔": "bell.fill", "🎧": "headphones",
        "🎬": "play.rectangle.fill", "🧮": "number", "📌": "pin.fill", "🪄": "wand.and.stars", "🔄": "arrow.clockwise",
    ]

    /// SF Symbol for an icon name that may be an emoji or already a symbol name.
    static func symbol(for icon: String) -> String {
        let trimmed = icon.trimmingCharacters(in: .whitespaces)
        if trimmed.unicodeScalars.allSatisfy({ $0.isASCII }) && !trimmed.isEmpty { return trimmed }
        // Drop variation selectors so "⚡️" and "⚡" match.
        let key = String(String.UnicodeScalarView(trimmed.unicodeScalars.filter { $0.value != 0xFE0F }))
        return table[key] ?? "circle.hexagongrid.fill"
    }

    /// All symbol names used by the table (checked for existence by the screenshot harness).
    static var allSymbols: [String] { Array(Set(table.values)).sorted() + ["circle.hexagongrid.fill"] }
}

/// A pictogram. Accepts an SF Symbol name or a legacy emoji; takes its colour from the surrounding `foregroundStyle`.
struct IconGlyph: View {
    var icon: String
    var size: CGFloat
    var weight: Font.Weight

    init(_ icon: String, size: CGFloat = 18, weight: Font.Weight = .semibold) {
        self.icon = icon
        self.size = size
        self.weight = weight
    }

    var body: some View {
        Image(systemName: Glyphs.symbol(for: icon))
            .font(.system(size: size, weight: weight))
            .accessibilityHidden(true)
    }
}

/// A pictogram on a small inked tile — used where a row needs a leading icon.
struct GlyphTile: View {
    var icon: String
    var accent: Accent
    var size: CGFloat = 40
    var filled: Bool = false

    var body: some View {
        IconGlyph(icon, size: size * 0.44, weight: .semibold)
            .foregroundStyle(filled ? accent.onMain : accent.ink)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).fill(filled ? accent.main : accent.soft))
    }
}

// MARK: - Avatar

/// The learner's avatar: a wax seal with their initial, in the colour they picked.
/// `Profile.avatar` stores the colour key; anything else (old emoji avatars) falls back to burgundy.
struct SealAvatar: View {
    static let colorKeys = ["burgundy", "blue", "green", "gold", "purple", "teal", "orange", "pink"]

    var name: String
    var key: String
    var size: CGFloat = 44

    static func accent(for key: String) -> Accent {
        colorKeys.contains(key) ? Theme.accent(named: key) : Theme.burgundy
    }

    private var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.first.map { String($0).uppercased() } ?? "?"
    }

    var body: some View {
        let accent = SealAvatar.accent(for: key)
        ZStack {
            // Scalloped wax edge.
            Rosette(petals: 14, depth: 0.12, strands: 1)
                .fill(accent.main)
            Circle()
                .strokeBorder(accent.onMain.opacity(0.55), lineWidth: max(1, size * 0.03))
                .padding(size * 0.14)
            Text(initial)
                .font(.system(size: size * 0.42, weight: .bold, design: .serif))
                .foregroundStyle(accent.onMain)
        }
        .frame(width: size, height: size)
        .shadow(color: accent.shadow.opacity(0.35), radius: 0, x: 0, y: size * 0.04)
        .accessibilityHidden(true)
    }
}
