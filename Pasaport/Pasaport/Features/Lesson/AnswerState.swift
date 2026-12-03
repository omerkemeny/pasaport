import Foundation
import Observation

struct Tile: Identifiable, Hashable {
    let id: Int
    let text: String
}

struct MatchCard: Identifiable, Hashable {
    let id: Int
    /// Index of the pair this card belongs to.
    let pair: Int
    let text: String
    let isRomanian: Bool
}

/// What the learner has entered so far for the exercise on screen, plus how to grade it.
@Observable
final class AnswerState {
    let exercise: Exercise

    // choice / cloze / listen-with-options
    let options: [LText]
    var selected: Int?

    // type / dictation / speak
    var text: String = ""

    // build
    let bank: [Tile]
    var placed: [Tile] = []

    // match
    let leftCards: [MatchCard]
    let rightCards: [MatchCard]
    var pickedLeft: Int?
    var pickedRight: Int?
    var matchedPairs: Set<Int> = []
    var wrongFlash: Set<Int> = []
    var matchMistakes = 0

    // speak
    var selfRated: Bool?
    var revealedModel = false

    var hintShown = false
    /// The learner already used the "try again" second chance on this exercise.
    var retried = false
    /// Option indices crossed out by the hint.
    var eliminated: Set<Int> = []

    /// How many unused tiles a word bank may carry. The number is drawn fresh for every exercise,
    /// so the learner cannot count on "two words are always left over".
    static let decoyRange = 1...5

    /// `decoys` fixes the number of unused tiles (tests and screenshots); nil draws it at random.
    init(exercise ex: Exercise, content: ContentStore, decoys: Int? = nil) {
        exercise = ex
        options = (ex.options ?? []).shuffled()

        if ex.type == .build, let answer = ex.answer {
            let words = content.tileWords(of: answer)
            let extra = content.decoyTiles(for: ex, count: decoys ?? Int.random(in: AnswerState.decoyRange))
            bank = (words + extra).shuffled().enumerated().map { Tile(id: $0.offset, text: $0.element) }
        } else {
            bank = []
        }

        if ex.type == .match, let pairs = ex.pairs {
            leftCards = pairs.enumerated().map { MatchCard(id: $0.offset, pair: $0.offset, text: $0.element.ro, isRomanian: true) }.shuffled()
            rightCards = pairs.enumerated().map { MatchCard(id: 100 + $0.offset, pair: $0.offset, text: "", isRomanian: false) }.shuffled()
        } else {
            leftCards = []
            rightCards = []
        }
    }

    // MARK: Hints

    /// True when a hint can be offered for this exercise.
    var hasHint: Bool { allowsHints && exercise.type != .match }
    /// Off during a skip-ahead test, which has to show what the learner knows without help.
    var allowsHints = true

    /// Shows the hint; for option questions it also crosses out one wrong option.
    func revealHint() {
        hintShown = true
        if usesOptions, eliminated.isEmpty, options.count > 2,
           let wrong = options.indices.filter({ !isCorrectOption(options[$0]) && $0 != selected }).randomElement() {
            eliminated.insert(wrong)
        }
    }

    /// The authored hint, or one generated from the answer that nudges without giving it away.
    func hintText(lang: AppLang) -> String? {
        let he = lang == .he
        if let h = exercise.hint { return h(lang) }
        switch exercise.type {
        case .choice, .cloze:
            return he ? "מחקתי תשובה אחת שבטוח לא נכונה." : "I crossed out one answer that is definitely wrong."
        case .listen:
            if usesOptions { return he ? "מחקתי תשובה אחת. נסו גם את כפתור הצב להאזנה איטית." : "One answer is crossed out. Try the turtle button for slow audio." }
            return skeletonHint(of: exercise.ro ?? "", lang: lang)
        case .type:
            return skeletonHint(of: exercise.answer ?? "", lang: lang)
        case .build:
            let words = AnswerChecker.tiles(for: exercise.answer ?? "")
            guard let first = words.first else { return nil }
            return he ? "\(words.count) מילים. המילה הראשונה: \(first)" : "\(words.count) words. The first word: \(first)"
        case .speak:
            guard let model = exercise.model else { return nil }
            let start = AnswerChecker.tiles(for: model).prefix(2).joined(separator: " ")
            return he ? "אפשר להתחיל כך: \(start)…" : "You can start with: \(start)…"
        case .match:
            return nil
        }
    }

    /// "B••• z•••": first letter of every word, the rest masked.
    private func skeletonHint(of answer: String, lang: AppLang) -> String? {
        let words = AnswerChecker.tiles(for: answer)
        guard !words.isEmpty else { return nil }
        let masked = words.map { w -> String in
            guard let first = w.first else { return "" }
            return String(first) + String(repeating: "•", count: max(w.count - 1, 0))
        }.joined(separator: " ")
        return lang == .he ? "כך זה מתחיל: \(masked)" : "It starts like this: \(masked)"
    }

    /// Whether the exercise uses the option list (choice, cloze, or listen with options).
    var usesOptions: Bool {
        switch exercise.type {
        case .choice, .cloze: return true
        case .listen: return !(exercise.options ?? []).isEmpty
        default: return false
        }
    }

    var builtSentence: String { placed.map(\.text).joined(separator: " ") }

    /// True when there is enough input to press "Check".
    var canCheck: Bool {
        switch exercise.type {
        case .choice, .cloze: return selected != nil
        case .listen: return usesOptions ? selected != nil : !text.trimmingCharacters(in: .whitespaces).isEmpty
        case .type: return !text.trimmingCharacters(in: .whitespaces).isEmpty
        case .build: return !placed.isEmpty
        case .match: return matchedPairs.count == (exercise.pairs?.count ?? 0)
        case .speak:
            if revealedModel { return selfRated != nil }
            return text.trimmingCharacters(in: .whitespaces).split(separator: " ").count >= 1
        }
    }

    /// What the learner answered, as text (stored with mistakes for the teacher report).
    func givenText(lang: AppLang) -> String {
        switch exercise.type {
        case .choice, .cloze: return selected.map { options[$0](lang) } ?? ""
        case .listen: return usesOptions ? (selected.map { options[$0](lang) } ?? "") : text
        case .type, .speak: return text
        case .build: return builtSentence
        case .match: return ""
        }
    }

    func isCorrectOption(_ option: LText) -> Bool {
        guard let answer = exercise.answer else { return false }
        return AnswerChecker.sameOption(option.en, answer) || AnswerChecker.sameOption(option.he, answer)
    }

    // MARK: Grading

    struct Graded {
        var verdict: AnswerVerdict
        /// Keyword groups the open answer missed (speak only).
        var missingGroups: [Int] = []
    }

    func grade() -> Graded {
        let ex = exercise
        let answer = ex.answer ?? ""
        switch ex.type {
        case .choice, .cloze:
            guard let i = selected else { return Graded(verdict: .wrong) }
            return Graded(verdict: isCorrectOption(options[i]) ? .correct : .wrong)
        case .listen:
            if usesOptions {
                guard let i = selected else { return Graded(verdict: .wrong) }
                return Graded(verdict: isCorrectOption(options[i]) ? .correct : .wrong)
            }
            return Graded(verdict: AnswerChecker.check(text, answer: answer.isEmpty ? (ex.ro ?? "") : answer, accept: ex.accept ?? []))
        case .type:
            var accept = ex.accept ?? []
            // When the task is a sentence with a blank, typing the whole sentence is fine too.
            if let ro = ex.ro, ro.contains("___") {
                let stripped = ro.replacingOccurrences(of: #"\([^)]*\)"#, with: "", options: .regularExpression)
                accept.append(stripped.replacingOccurrences(of: "___", with: answer))
                for alt in ex.accept ?? [] { accept.append(stripped.replacingOccurrences(of: "___", with: alt)) }
            }
            return Graded(verdict: AnswerChecker.check(text, answer: answer, accept: accept))
        case .build:
            let built = AnswerChecker.normalize(builtSentence)
            let candidates = ([answer] + (ex.accept ?? [])).map(AnswerChecker.normalize)
            return Graded(verdict: candidates.contains(built) ? .correct : .wrong)
        case .match:
            return Graded(verdict: matchMistakes <= 1 ? .correct : .wrong)
        case .speak:
            if revealedModel { return Graded(verdict: selfRated == true ? .correct : .wrong) }
            guard let keywords = ex.keywords, !keywords.isEmpty else {
                return Graded(verdict: text.split(separator: " ").count >= 2 ? .correct : .wrong)
            }
            let result = AnswerChecker.checkOpen(text, keywords: keywords)
            return Graded(verdict: result.isGood ? .correct : .wrong, missingGroups: result.missingGroups)
        }
    }
}

extension ContentStore {
    /// The word tiles of a Romanian sentence: punctuation dropped, sentence-initial capitals lowered
    /// unless the word is a proper noun.
    func tileWords(of sentence: String) -> [String] {
        var words: [String] = []
        for part in sentence.split(whereSeparator: { ".!?".contains($0) }) {
            var partWords = AnswerChecker.tiles(for: String(part))
            if let first = partWords.first, !isProperNoun(first) {
                partWords[0] = first.prefix(1).lowercased() + first.dropFirst()
            }
            words.append(contentsOf: partWords)
        }
        return words
    }

    /// `count` unused tiles for a build exercise. The exercise's own authored distractors come first
    /// (a random subset when fewer are wanted); when more are wanted, words are borrowed from the other
    /// sentence-building exercises of the same unit, then of the same section. A borrowed word is never
    /// one of the words of the answer or of an accepted variant, and no tile appears twice.
    func decoyTiles(for ex: Exercise, count: Int) -> [String] {
        guard count > 0 else { return [] }
        var taken = Set<String>()
        for sentence in [ex.answer].compactMap({ $0 }) + (ex.accept ?? []) {
            for w in AnswerChecker.tiles(for: sentence) { taken.insert(AnswerChecker.fold(w)) }
        }
        var picked: [String] = []
        func take(_ candidates: [String]) {
            for w in candidates where picked.count < count {
                let key = AnswerChecker.fold(w)
                if key.isEmpty || !taken.insert(key).inserted { continue }
                picked.append(w)
            }
        }
        take((ex.distractors ?? []).flatMap { AnswerChecker.tiles(for: $0) }.shuffled())
        guard picked.count < count, let lessonId = lessonOfExercise[ex.id], let unit = unitOfLesson[lessonId] else { return picked }
        // A borrowed word must not be another form of a word in the answer ("ajungem" beside "ajunge",
        // "plătiți" beside "plătesc"): that is exactly the tile that builds a second correct sentence.
        // The exercise's own distractors may do this on purpose; they were written and checked for it.
        var answerBases = Set<String>()
        for sentence in [ex.answer].compactMap({ $0 }) + (ex.accept ?? []) {
            for w in AnswerChecker.tiles(for: sentence) {
                if let base = glosses.base(ofForm: w) { answerBases.insert(base) }
            }
        }
        func unrelated(_ words: [String]) -> [String] {
            words.filter { w in glosses.base(ofForm: w).map { !answerBases.contains($0) } ?? true }
        }
        take(unrelated(borrowableWords(in: [unit], excluding: ex.id)).shuffled())
        if picked.count < count, let section = sectionOfUnit[unit.id] {
            take(unrelated(borrowableWords(in: section.units.filter { $0.id != unit.id }, excluding: ex.id)).shuffled())
        }
        return picked
    }

    /// Words that can serve as extra unused tiles: the distractors and the answer words of the
    /// sentence-building exercises in `units`. Proper nouns are left out — a stray city or name
    /// reads as a mistake in the exercise rather than as a wrong choice.
    private func borrowableWords(in units: [CourseUnit], excluding exerciseId: String) -> [String] {
        var words: [String] = []
        for other in units.flatMap(\.lessons).flatMap(\.exercises) where other.type == .build && other.id != exerciseId {
            words.append(contentsOf: (other.distractors ?? []).flatMap { AnswerChecker.tiles(for: $0) })
            if let answer = other.answer { words.append(contentsOf: tileWords(of: answer)) }
        }
        return words.filter {
            !isProperNoun($0) && $0.first?.isUppercase != true && !ContentStore.subjectPronouns.contains($0.lowercased())
        }
    }

    /// Romanian drops the subject pronoun, so a stray "eu" or "noi" tile can be added to almost any
    /// sentence and still give a correct one ("Eu nu am niciun prieten") that the exercise would mark
    /// wrong. They are never lent out as extra tiles.
    static let subjectPronouns: Set<String> = ["eu", "tu", "el", "ea", "noi", "voi", "ei", "ele", "dumneavoastră"]

    /// Capitalised words that also appear capitalised in the middle of sentences are proper nouns
    /// (România, Maria, București…) and keep their capital on word tiles.
    func isProperNoun(_ word: String) -> Bool {
        guard let first = word.first, first.isUppercase else { return false }
        return properNouns.contains(word)
    }

    var properNouns: Set<String> {
        if let cached = ContentStore.properNounCache[ObjectIdentifier(self)] { return cached }
        var set = Set<String>()
        for ex in exerciseIndex.values {
            for sentence in [ex.ro, ex.answer, ex.model].compactMap({ $0 }) {
                // Split into sentences so words right after . ! ? are not mistaken for proper nouns.
                let parts = sentence.split(whereSeparator: { ".!?:„”\"".contains($0) })
                for part in parts {
                    let words = AnswerChecker.tiles(for: String(part))
                    for w in words.dropFirst() where w.first?.isUppercase == true { set.insert(w) }
                }
            }
        }
        ContentStore.properNounCache[ObjectIdentifier(self)] = set
        return set
    }

    private static var properNounCache: [ObjectIdentifier: Set<String>] = [:]
}
