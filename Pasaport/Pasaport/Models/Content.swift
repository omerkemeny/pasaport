import Foundation

// MARK: - Localized text

/// App UI / explanation language. Romanian is the *target* language and is never a UI language.
enum AppLang: String, Codable, CaseIterable, Identifiable {
    case he, en
    var id: String { rawValue }
    var isRTL: Bool { self == .he }
    var displayName: String { self == .he ? "עברית" : "English" }
}

/// A string localized into the learner languages.
/// In JSON it is either a plain string (same text for every language, e.g. Romanian)
/// or an object `{"he": "...", "en": "..."}`.
struct LText: Codable, Hashable {
    var he: String
    var en: String

    init(he: String, en: String) { self.he = he; self.en = en }
    init(_ same: String) { he = same; en = same }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer().decode(String.self) {
            he = single; en = single; return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let h = try c.decodeIfPresent(String.self, forKey: .he)
        let e = try c.decodeIfPresent(String.self, forKey: .en)
        he = h ?? e ?? ""
        en = e ?? h ?? ""
    }

    func encode(to encoder: Encoder) throws {
        if he == en {
            var c = encoder.singleValueContainer()
            try c.encode(he)
        } else {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(he, forKey: .he)
            try c.encode(en, forKey: .en)
        }
    }

    enum CodingKeys: String, CodingKey { case he, en }

    func callAsFunction(_ lang: AppLang) -> String { lang == .he ? he : en }
    var isEmpty: Bool { he.isEmpty && en.isEmpty }
}

// MARK: - Course structure

struct Course: Codable {
    var sections: [CourseSection]

    var allUnits: [CourseUnit] { sections.flatMap(\.units) }
    var allLessons: [Lesson] { allUnits.flatMap(\.lessons) }
}

/// A big chapter of the roadmap (e.g. "Language basics", "Interview", "Romania").
struct CourseSection: Codable, Identifiable, Hashable {
    var id: String
    var titleRo: String
    var title: LText
    var subtitle: LText
    /// Theme color name, see `Theme.color(named:)`: blue, yellow, red, green, purple, orange, teal, pink.
    var color: String
    var icon: String
    var units: [CourseUnit]
}

/// One stop on the roadmap. Finishing every lesson earns the unit's passport stamp.
struct CourseUnit: Codable, Identifiable, Hashable {
    var id: String
    var titleRo: String
    var title: LText
    var subtitle: LText
    /// Emoji shown on the roadmap node.
    var icon: String
    /// Romanian city / landmark printed on the passport stamp.
    var stamp: String
    /// Short grammar / usage guide shown before lessons and used by the tutor.
    var guide: [GuideCard]
    var lessons: [Lesson]
}

struct GuideCard: Codable, Hashable, Identifiable {
    var id: String { title.en + "|" + body.en.prefix(24) }
    var title: LText
    var body: LText
    var examples: [GuideExample]?
    /// Optional table; first row is the header.
    var table: [[String]]?

    enum CodingKeys: String, CodingKey { case title, body, examples, table }
}

struct GuideExample: Codable, Hashable {
    var ro: String
    var tr: LText
}

struct Lesson: Codable, Identifiable, Hashable {
    var id: String
    var title: LText
    var exercises: [Exercise]
}

// MARK: - Exercises

enum ExerciseType: String, Codable, CaseIterable {
    /// Multiple choice. `prompt` asks, optional `ro` is the Romanian text in focus, `options`, `answer`.
    case choice
    /// Romanian sentence in `ro` with `___`; pick from `options`. `answer` fills the blank. `tr` translates.
    case cloze
    /// Translate `tr` into Romanian by ordering word tiles. `answer` is the Romanian sentence; `distractors` are extra tiles.
    case build
    /// Type the Romanian answer. `prompt` asks, `tr` (text to translate) or `ro` (sentence with `___`). `answer` + `accept`.
    case type
    /// Match Romanian words with their meaning. `pairs`.
    case match
    /// Hear `ro` (text-to-speech). If `options` exist choose, otherwise type what you heard.
    case listen
    /// Interview-style open question in `ro`. Learner writes a free answer, checked against `keywords`; `model` is a sample answer.
    case speak
}

struct MatchPair: Codable, Hashable {
    var ro: String
    var tr: LText
}

struct Exercise: Codable, Identifiable, Hashable {
    var id: String
    var type: ExerciseType
    /// Skill id from the skills catalog, e.g. "verbs.a-fi", "vocab.family", "civics.symbols".
    var skill: String
    var prompt: LText?
    var ro: String?
    var tr: LText?
    var options: [LText]?
    var answer: String?
    var accept: [String]?
    var distractors: [String]?
    var pairs: [MatchPair]?
    /// For `speak`: every inner group must be satisfied by at least one of its alternatives.
    var keywords: [[String]]?
    /// For `speak`: sample answer in Romanian.
    var model: String?
    /// Translation of `model`.
    var modelTr: LText?
    /// Why the answer is what it is. Shown after answering; the heart of the tutor-style feedback.
    var explain: LText?
    /// A nudge that does not give the answer away.
    var hint: LText?
}

// MARK: - Skills catalog

/// Broad areas the insights are grouped by.
enum SkillArea: String, Codable, CaseIterable, Identifiable {
    case vocab, verbs, nouns, articles, adjectives, numerals, questions, pronouns, phrases, interview, civics
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .vocab: return "📚"
        case .verbs: return "⚡️"
        case .nouns: return "🧱"
        case .articles: return "🔤"
        case .adjectives: return "🎨"
        case .numerals: return "🔢"
        case .questions: return "❓"
        case .pronouns: return "👥"
        case .phrases: return "💬"
        case .interview: return "🎤"
        case .civics: return "🏛️"
        }
    }

    var title: LText {
        switch self {
        case .vocab: return LText(he: "אוצר מילים", en: "Vocabulary")
        case .verbs: return LText(he: "פעלים", en: "Verbs")
        case .nouns: return LText(he: "שמות עצם", en: "Nouns")
        case .articles: return LText(he: "יידוע", en: "Articles")
        case .adjectives: return LText(he: "שמות תואר", en: "Adjectives")
        case .numerals: return LText(he: "מספרים", en: "Numbers")
        case .questions: return LText(he: "מילות שאלה", en: "Question words")
        case .pronouns: return LText(he: "כינויים", en: "Pronouns")
        case .phrases: return LText(he: "ביטויים ושיחה", en: "Phrases & conversation")
        case .interview: return LText(he: "ראיון", en: "Interview")
        case .civics: return LText(he: "רומניה: תרבות ואזרחות", en: "Romania: culture & civics")
        }
    }
}

struct Skill: Codable, Identifiable, Hashable {
    var id: String
    var area: SkillArea
    var title: LText
}

/// How the learner had to respond; used for the "modalities" insight.
enum Modality: String, Codable, CaseIterable, Identifiable {
    case recognize, listen, write, compose
    var id: String { rawValue }

    var title: LText {
        switch self {
        case .recognize: return LText(he: "זיהוי וקריאה", en: "Reading & recognition")
        case .listen: return LText(he: "הבנת הנשמע", en: "Listening")
        case .write: return LText(he: "כתיבה", en: "Writing")
        case .compose: return LText(he: "ניסוח תשובות", en: "Composing answers")
        }
    }

    var icon: String {
        switch self {
        case .recognize: return "👀"
        case .listen: return "👂"
        case .write: return "✍️"
        case .compose: return "🗣️"
        }
    }
}

extension ExerciseType {
    var modality: Modality {
        switch self {
        case .choice, .cloze, .match: return .recognize
        case .listen: return .listen
        case .type: return .write
        case .build, .speak: return .compose
        }
    }
}
