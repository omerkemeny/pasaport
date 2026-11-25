import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Formatting, clipboard and QR helpers shared by the progress dashboard and the teacher dashboard.
enum InsightsKit {

    // MARK: Numbers & time

    static func pct(_ value: Double) -> String {
        "\(Int((min(max(value, 0), 1) * 100).rounded()))%"
    }

    static func minutes(_ seconds: Double) -> Int { max(0, Int((seconds / 60).rounded())) }

    /// "45 min" / "3h 20m" (Hebrew: "45 דק׳" / "3 שע׳ 20 דק׳").
    static func duration(_ seconds: Double, lang: AppLang) -> String {
        let total = minutes(seconds)
        let h = total / 60, m = total % 60
        if lang == .he {
            if h == 0 { return "\(m) דק׳" }
            return m == 0 ? "\(h) שע׳" : "\(h) שע׳ \(m) דק׳"
        }
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    static func daysAgo(_ date: Date, now: Date = Date()) -> Int {
        let cal = Calendar.current
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: now)).day ?? 0
        return max(0, d)
    }

    /// "today", "yesterday", "2 days ago"…
    static func relativeDay(_ date: Date, lang: AppLang, now: Date = Date()) -> String {
        let d = daysAgo(date, now: now)
        switch d {
        case 0: return lang == .he ? "היום" : "today"
        case 1: return lang == .he ? "אתמול" : "yesterday"
        case 2: return lang == .he ? "לפני יומיים" : "2 days ago"
        default: return lang == .he ? "לפני \(d) ימים" : "\(d) days ago"
        }
    }

    static func shortDate(_ date: Date, lang: AppLang) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: lang == .he ? "he_IL" : "en_US")
        f.setLocalizedDateFormatFromTemplate("d MMM")
        return f.string(from: date)
    }

    /// Short weekday name for a "yyyy-MM-dd" key.
    static func weekdayLabel(_ key: String, lang: AppLang) -> String {
        guard let date = DayKey.date(key) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: lang == .he ? "he_IL" : "en_US")
        f.dateFormat = lang == .he ? "EEEEE" : "EEE"
        return f.string(from: date)
    }

    /// "Dana, Avi and 2 more".
    static func names(_ names: [String], lang: AppLang, max: Int = 3) -> String {
        guard !names.isEmpty else { return "" }
        let shown = names.prefix(max)
        let rest = names.count - shown.count
        let sep = ", "
        if rest > 0 {
            return shown.joined(separator: sep) + (lang == .he ? " ועוד \(rest)" : " and \(rest) more")
        }
        if shown.count == 1 { return shown[shown.startIndex] }
        let head = shown.dropLast().joined(separator: sep)
        let last = shown[shown.index(before: shown.endIndex)]
        return lang == .he ? "\(head) ו\(last)" : "\(head) and \(last)"
    }

    /// "missed 3×" / "3 טעויות".
    static func missedChip(_ n: Int, lang: AppLang) -> String {
        if lang == .he { return n == 1 ? "טעות אחת" : "\(n) טעויות" }
        return "missed \(n)×"
    }

    /// Wraps Romanian text in Unicode LTR isolates so it stays intact inside a Hebrew sentence.
    static func ltr(_ s: String) -> String { "\u{2066}\(s)\u{2069}" }

    /// Name of the coordinate space used by `revealOnScroll`.
    static let scrollSpace = "insights.scroll"

    /// Removes emoji (and their joiners / variation selectors) from text that is shown or shared,
    /// then tidies the spaces they leave behind.
    static func plain(_ s: String) -> String {
        let kept = s.unicodeScalars.filter { u in
            if u.value == 0xFE0F || u.value == 0x200D || u.value == 0x20E3 { return false }
            if (0x1F1E6...0x1F1FF).contains(u.value) { return false }
            if u.properties.isEmojiPresentation { return false }
            if u.properties.isEmoji && u.value >= 0x2300 { return false }
            return true
        }
        let text = String(String.UnicodeScalarView(kept))
        return text
            .components(separatedBy: "\n")
            .map { line in
                var l = line
                while l.contains("  ") { l = l.replacingOccurrences(of: "  ", with: " ") }
                return l.trimmingCharacters(in: .whitespaces)
            }
            .joined(separator: "\n")
    }

    // MARK: Machine-readable zone

    /// Latin capitals for a name, as a passport's machine-readable zone prints it:
    /// Romanian diacritics folded, Hebrew transliterated, everything else dropped.
    static func mrzName(_ name: String) -> String {
        let hebrew: [Character: String] = [
            "א": "A", "ב": "B", "ג": "G", "ד": "D", "ה": "H", "ו": "V", "ז": "Z", "ח": "H", "ט": "T", "י": "Y",
            "כ": "K", "ך": "K", "ל": "L", "מ": "M", "ם": "M", "נ": "N", "ן": "N", "ס": "S", "ע": "A", "פ": "P",
            "ף": "F", "צ": "TS", "ץ": "TS", "ק": "K", "ר": "R", "ש": "SH", "ת": "T",
        ]
        let folded = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US")).uppercased()
        var out = ""
        for ch in folded {
            if let h = hebrew[ch] { out += h } else if ch.isASCII && ch.isLetter { out.append(ch) } else if ch == " " || ch == "-" { out += "<" }
        }
        return String(out.prefix(16))
    }

    /// One MRZ-style line built from real data: `P<ROU<NOA<<<<LVL04<XP0485<STAMPS07<<<`.
    static func mrzLine(name: String, level: Int, xp: Int, stamps: Int, width: Int = 40) -> String {
        var n = mrzName(name)
        while n.count < 7 { n += "<" }
        if !n.hasSuffix("<<") { n += "<<" }
        func pad(_ v: Int, _ digits: Int) -> String {
            let s = String(min(max(v, 0), Int(pow(10, Double(digits))) - 1))
            return String(repeating: "0", count: max(0, digits - s.count)) + s
        }
        var line = "P<ROU<" + n + "LVL" + pad(level, 2) + "<XP" + pad(xp, 4) + "<STAMPS" + pad(stamps, 2)
        while line.count < width { line += "<" }
        return line
    }

    // MARK: Colours

    static func readinessAccent(_ r: Double) -> Accent {
        if r < 0.25 { return Theme.orange }
        if r < 0.5 { return Theme.yellow }
        if r < 0.75 { return Theme.blue }
        return Theme.green
    }

    /// Colour for a plain accuracy number (group averages have no StrengthLevel of their own).
    static func accuracyAccent(_ a: Double) -> Accent {
        if a < 0.65 { return Theme.red }
        if a < 0.8 { return Theme.yellow }
        return Theme.green
    }

    static func accent(forUnit unit: CourseUnit, content: ContentStore) -> Accent {
        content.sectionOfUnit[unit.id].map { Theme.accent(named: $0.color) } ?? Theme.blue
    }

    // MARK: Clipboard

    static func copyToClipboard(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    static func clipboardText() -> String? {
        #if os(iOS)
        return UIPasteboard.general.string
        #elseif os(macOS)
        return NSPasteboard.general.string(forType: .string)
        #else
        return nil
        #endif
    }

    // MARK: QR

    /// Black-on-white QR image of `text`, or nil when the text is too long for a QR code.
    static func qrImage(for text: String, scale: CGFloat = 8) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "L"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return CIContext().createCGImage(scaled, from: scaled.extent)
    }
}
