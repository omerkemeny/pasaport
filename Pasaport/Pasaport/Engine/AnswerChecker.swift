import Foundation

/// Result of checking a typed or built answer.
enum AnswerVerdict: Equatable {
    case correct
    /// Right words, but Romanian diacritics (ă â î ș ț) were missing or wrong. Counts as correct, with a note.
    case correctNoDiacritics
    /// One small typo. Counts as correct, with a note.
    case almost
    case wrong

    var isCorrect: Bool { self != .wrong }
}

enum AnswerChecker {

    // MARK: Normalisation

    /// Lowercased, punctuation removed, whitespace collapsed, legacy cedilla letters unified. Keeps diacritics.
    static func normalize(_ s: String) -> String {
        var t = s.lowercased()
        // Legacy cedilla forms → comma-below forms.
        t = t.replacingOccurrences(of: "ş", with: "ș").replacingOccurrences(of: "ţ", with: "ț")
        let dropped: Set<Character> = [".", ",", "!", "?", ";", ":", "\"", "„", "”", "“", "(", ")", "…", "«", "»"]
        t = String(t.map { dropped.contains($0) ? " " : $0 })
        t = t.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
        let parts = t.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
        return parts.joined(separator: " ")
    }

    /// `normalize` plus diacritics stripped (ă→a, â→a, î→i, ș→s, ț→t).
    static func fold(_ s: String) -> String {
        let map: [Character: Character] = ["ă": "a", "â": "a", "î": "i", "ș": "s", "ț": "t"]
        return String(normalize(s).map { map[$0] ?? $0 })
    }

    // MARK: Typed answers

    static func check(_ input: String, answer: String, accept: [String] = []) -> AnswerVerdict {
        let candidates = [answer] + accept
        let n = normalize(input)
        guard !n.isEmpty else { return .wrong }
        if candidates.contains(where: { normalize($0) == n }) { return .correct }
        let f = fold(input)
        if candidates.contains(where: { fold($0) == f }) { return .correctNoDiacritics }
        // A hyphenated form written without its hyphen ("m am plimbat", "mam plimbat" for "m-am plimbat")
        // is the right answer with a spelling slip: accept it and show the correct spelling.
        func joined(_ s: String) -> String { s.filter { $0 != "-" && $0 != " " } }
        if candidates.contains(where: { fold($0).contains("-") && joined(fold($0)) == joined(f) }) { return .almost }
        // Allow a single typo on answers long enough for it to be an obvious slip.
        for c in candidates {
            let fc = fold(c)
            if fc.count >= 6, editDistance(fc, f) <= 1 { return .almost }
            if fc.count >= 16, editDistance(fc, f) <= 2 { return .almost }
        }
        return .wrong
    }

    /// For multiple choice / cloze: exact option match after normalisation.
    static func sameOption(_ a: String, _ b: String) -> Bool { normalize(a) == normalize(b) }

    // MARK: Open (interview) answers

    struct OpenResult: Equatable {
        /// Index of every keyword group that was not satisfied.
        var missingGroups: [Int]
        var wordCount: Int
        var isGood: Bool { missingGroups.isEmpty && wordCount >= 2 }
    }

    /// Each group is satisfied when the answer contains any of its alternatives (diacritics-insensitive, whole-word prefix match).
    static func checkOpen(_ input: String, keywords: [[String]]) -> OpenResult {
        let f = " " + fold(input) + " "
        let words = fold(input).split(separator: " ")
        var missing: [Int] = []
        for (i, group) in keywords.enumerated() {
            let ok = group.contains { alt in
                let a = fold(alt)
                guard !a.isEmpty else { return false }
                // "*" suffix means prefix match ("locui*" matches "locuiesc"); otherwise whole words.
                if alt.hasSuffix("*") {
                    let stem = fold(String(alt.dropLast()))
                    return words.contains { $0.hasPrefix(stem) }
                }
                return f.contains(" " + a + " ")
            }
            if !ok { missing.append(i) }
        }
        return OpenResult(missingGroups: missing, wordCount: words.count)
    }

    // MARK: Tiles

    /// Splits a Romanian sentence into word tiles (punctuation removed, original casing kept except the first word is lowercased unless it looks like a proper noun).
    static func tiles(for sentence: String) -> [String] {
        let dropped: Set<Character> = [".", ",", "!", "?", ";", ":", "\"", "„", "”", "“", "…"]
        let cleaned = String(sentence.map { dropped.contains($0) ? " " : $0 })
        return cleaned.split(separator: " ").map(String.init)
    }

    // MARK: Edit distance

    static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        var cur = [Int](repeating: 0, count: y.count + 1)
        for i in 1...x.count {
            cur[0] = i
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                cur[j] = Swift.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
                // Transposition counts as one edit.
                if i > 1, j > 1, x[i - 1] == y[j - 2], x[i - 2] == y[j - 1] {
                    cur[j] = Swift.min(cur[j], prev[j - 1])
                }
            }
            swap(&prev, &cur)
        }
        return prev[y.count]
    }
}
