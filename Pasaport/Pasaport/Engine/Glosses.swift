import Foundation

// Word notes: what each Romanian word means in the sentence it stands in, and what each lesson teaches.
// Written per sentence in `content-src/glosses/` and bundled as `glosses.json` by `tools/glosses.py merge`.
// The short keys are the file's own; see that tool for the format.

/// The meaning of one word: Hebrew, English, and the dictionary form it belongs to.
struct WordNote: Codable, Hashable {
    var h: String
    var e: String
    var b: String

    func text(_ lang: AppLang) -> String { lang == .he ? h : e }

    /// A name or a number: the note only repeats the word ("Maria" = Maria), so there is nothing to explain.
    func explainsNothing(about word: String) -> Bool {
        e.compare(word, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            || word.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
            || word.contains("___")
    }
}

/// A group of neighbouring words that means more than its parts ("Îmi pare rău" = sorry).
struct PhraseNote: Codable, Hashable {
    /// Index of the first and of the last word of the phrase.
    var f: Int
    var t: Int
    var h: String
    var e: String

    func text(_ lang: AppLang) -> String { lang == .he ? h : e }
}

struct SentenceNotes: Codable {
    var t: [WordNote]
    var p: [PhraseNote]?
}

/// One row of a lesson's "new words" list.
struct TeachWord: Codable, Hashable, Identifiable {
    var r: String
    var h: String
    var e: String

    var id: String { r }
    func meaning(_ lang: AppLang) -> String { lang == .he ? h : e }
}

/// What a lesson introduces: its new words and the guide sections that explain it.
struct LessonTeach: Codable {
    var w: [TeachWord]
    var g: [Int]
}

struct GlossFile: Codable {
    var sentences: [String: SentenceNotes]
    var forms: [String: WordNote]
    var lessons: [String: LessonTeach]
}

/// One word of a sentence as it is shown: the text on screen, and the note behind it.
struct GlossedWord: Identifiable {
    let id: Int
    /// The word as printed, with its punctuation ("ani.").
    let chunk: String
    /// The word alone ("ani").
    let core: String
    let note: WordNote?
    /// The phrase this word is part of, with the phrase's own words.
    let phrase: (words: String, note: PhraseNote)?
    /// The gap of a fill-in sentence.
    let isBlank: Bool
    /// Where the note comes from, for "this meaning is wrong" reports: sentence key and word index.
    let source: String?

    /// The note, unless it only repeats the word (names, numbers) and is not part of a phrase.
    var helpfulNote: WordNote? {
        guard let note else { return nil }
        return phrase == nil && note.explainsNothing(about: core) ? nil : note
    }
}

final class GlossStore {
    private let file: GlossFile?

    init(url: URL?) {
        if let url, let data = try? Data(contentsOf: url) {
            file = try? JSONDecoder().decode(GlossFile.self, from: data)
        } else {
            file = nil
        }
    }

    var isEmpty: Bool { file == nil }
    var sentenceCount: Int { file?.sentences.count ?? 0 }

    // MARK: Splitting text into words (must match `cores` / `key` in tools/glosses.py)

    /// Punctuation that is not part of a word.
    private static let edge: Set<Character> = [".", ",", "!", "?", ";", ":", "\"", "„", "”", "“", "…", "(", ")", "«", "»", "—", "–"]

    static func core(of chunk: Substring) -> String {
        var s = chunk
        while let first = s.first, edge.contains(first) { s = s.dropFirst() }
        while let last = s.last, edge.contains(last) { s = s.dropLast() }
        return String(s)
    }

    static func norm(_ word: String) -> String {
        word.lowercased().replacingOccurrences(of: "ş", with: "ș").replacingOccurrences(of: "ţ", with: "ț")
    }

    private static func chunks(_ text: String) -> [Substring] {
        text.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
    }

    static func cores(_ text: String) -> [String] {
        chunks(text).map { core(of: $0) }.filter { !$0.isEmpty }
    }

    static func key(_ sentence: String) -> String {
        cores(sentence).map(norm).joined(separator: " ")
    }

    // MARK: Lookups

    /// The words of `text` with their notes. For a fill-in sentence pass the answer as `fill`: the notes
    /// are those of the completed sentence, and the gap itself comes back as a blank word.
    func words(in text: String, fill: String? = nil) -> [GlossedWord] {
        let parts = GlossStore.chunks(text)
        let blankAt = parts.firstIndex { $0.contains("___") }
        // With an answer the notes are those of the completed sentence. Without one (a gap that is only
        // part of the prompt, "un scaun – două ___") the sentence was annotated as written, gap included.
        let complete = fill.map { text.replacingOccurrences(of: "___", with: $0) } ?? text
        let sentenceKey = GlossStore.key(complete)
        let notes = file?.sentences[sentenceKey]

        // Which note belongs to which printed word. Words before the gap count from the start of the
        // completed sentence, words after it from its end (the answer may be one word or several).
        let wordsBefore = parts.prefix(blankAt ?? parts.count).filter { !GlossStore.core(of: $0).isEmpty }.count
        let wordsAfter = blankAt.map { parts.suffix(from: $0 + 1).filter { !GlossStore.core(of: $0).isEmpty }.count } ?? 0
        let gapNotes = blankAt != nil && fill == nil ? 1 : 0
        let usable = notes.map { blankAt == nil ? $0.t.count == wordsBefore : $0.t.count >= wordsBefore + wordsAfter + gapNotes } ?? false

        var out: [GlossedWord] = []
        var seenWords = 0
        var afterGap = 0
        for (i, part) in parts.enumerated() {
            if i == blankAt {
                out.append(GlossedWord(id: i, chunk: String(part), core: "", note: nil, phrase: nil, isBlank: true, source: nil))
                continue
            }
            let core = GlossStore.core(of: part)
            guard !core.isEmpty else {
                out.append(GlossedWord(id: i, chunk: String(part), core: "", note: nil, phrase: nil, isBlank: false, source: nil))
                continue
            }
            var index: Int?
            if usable, let notes {
                if let blankAt, i > blankAt {
                    index = notes.t.count - wordsAfter + afterGap
                    afterGap += 1
                } else {
                    index = seenWords
                }
            }
            seenWords += 1
            if let index, let notes {
                var phrase: (String, PhraseNote)?
                if let p = notes.p?.first(where: { index >= $0.f && index <= $0.t }) {
                    let all = GlossStore.cores(complete)
                    if p.t < all.count { phrase = (all[p.f...p.t].joined(separator: " "), p) }
                }
                out.append(GlossedWord(id: i, chunk: String(part), core: core, note: notes.t[index], phrase: phrase,
                                       isBlank: false, source: "\(sentenceKey)#\(index)"))
            } else {
                // A sentence without notes of its own: the word's usual meaning in the course, if it has one.
                out.append(GlossedWord(id: i, chunk: String(part), core: core, note: file?.forms[GlossStore.norm(core)],
                                       phrase: nil, isBlank: false, source: nil))
            }
        }
        return out
    }

    /// Dictionary forms of the words of a sentence (lower case): what "has the learner met this word" is counted by.
    func bases(in text: String, fill: String? = nil) -> [String] {
        words(in: text, fill: fill).compactMap { $0.helpfulNote.map { GlossStore.norm($0.b) } }
    }

    func teach(forLesson id: String) -> LessonTeach? { file?.lessons[id] }

    /// The dictionary form a word form belongs to ("plătiți" → "a plăti"), lower case; nil when unknown.
    func base(ofForm word: String) -> String? {
        file?.forms[GlossStore.norm(word)].map { GlossStore.norm($0.b) }
    }
}

extension Exercise {
    /// The Romanian sentences of this exercise that a learner reads, as (text, answer that fills its gap).
    var readableSentences: [(text: String, fill: String?)] {
        var out: [(String, String?)] = []
        switch type {
        case .cloze, .type:
            if let ro { out.append((ro, ro.contains("___") ? answer : nil)) }
            if type == .type, ro == nil || !(ro ?? "").contains("___"), let answer { out.append((answer, nil)) }
        case .build:
            if let answer { out.append((answer, nil)) }
        case .speak:
            if let ro { out.append((ro, nil)) }
            if let model { out.append((model, nil)) }
        case .choice, .listen:
            if let ro { out.append((ro, nil)) }
        case .match:
            break
        }
        return out
    }
}
