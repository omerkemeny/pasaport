import Foundation
import Observation

// MARK: - Public types

/// What the tutor is doing in the current round.
enum TutorMode: Hashable {
    /// The tutor plays the consulate interviewer (open `speak` questions).
    case interview
    /// Mistakes and overdue items, turned into conversation.
    case weakSpots
    /// Teaches a unit's guide cards one by one, with a check question after each.
    case explain(unitId: String)
    /// Five quick questions from one unit.
    case quiz(unitId: String)
    /// Mini dictionary built from the course content.
    case dictionary
}

/// A Romanian phrase with its translation (already localized), shown with a speaker button.
struct TutorExample: Hashable {
    var ro: String
    var tr: String
}

/// One chat bubble.
struct TutorMessage: Identifiable, Hashable {
    enum Role: Hashable { case tutor, learner }
    enum Tone: Hashable { case plain, question, praise, nudge, reveal, card, summary }
    /// Sound + haptic to play when the bubble appears.
    enum Cue: Hashable { case correct, wrong }

    let id: Int
    var role: Role
    /// Interface-language text (already localized). May be empty when the bubble is only Romanian.
    var text: String
    var title: String? = nil
    /// Romanian in focus: shown LTR, big, with a speaker button.
    var ro: String? = nil
    /// Translation of `ro`, shown smaller.
    var roTr: String? = nil
    /// False when `ro` is not real speech (e.g. a "S… d…" letter hint).
    var speakable: Bool = true
    /// Listening question: `ro` is played but not printed.
    var listenOnly: Bool = false
    var examples: [TutorExample] = []
    /// Optional small grid; first row is the header.
    var table: [[String]]? = nil
    var tone: Tone = .plain
    var cue: Cue? = nil
    /// Optional pictogram (SF Symbol name) shown instead of an emoji prefix.
    var icon: String? = nil
    /// Page / slip number such as "2/6", printed in the corner.
    var folio: String? = nil
    /// The untranslated text, when the view should tint the Romanian inside it (`AppState.rich`).
    var source: LText? = nil
    /// Learner message written in Romanian (rendered in the print face, left-to-right).
    var isRomanian: Bool = false
    /// A question asked by the consulate officer (interview-style), not by Râsu.
    var official: Bool = false
    /// Marks the start of a new round (the mode the learner picked), shown as a chapter heading.
    var isChapter: Bool = false
    /// Rubber-stamp text for a summary ("+12 XP").
    var stamp: String? = nil

    var isTutor: Bool { role == .tutor }

    /// Romanian the speaker button / auto-speak reads.
    var speechText: String? {
        guard isTutor, speakable, let ro, !ro.isEmpty else { return nil }
        return ro
    }
}

/// A tappable suggestion above the input.
struct QuickReply: Identifiable, Hashable {
    enum Action: Hashable {
        case start(TutorMode)
        /// Opens the unit picker (`TutorEngine.showUnitPicker`).
        case pickTopic
        /// Index into the current question's options.
        case option(Int)
        case hint, dontKnow, skip, next, finish
        case gotIt, anotherExample, quizMe
    }
    enum Style: Hashable { case answer, primary, normal, quiet }

    var action: Action
    var label: String
    var style: Style = .normal
    /// Label is Romanian (render LTR).
    var isRomanian: Bool = false
    /// Optional pictogram (SF Symbol name) shown before the label.
    var icon: String? = nil

    var id: String { String(describing: action) }
}

// MARK: - Engine

/// Scripted, offline private tutor. Holds the transcript and runs the conversation; no UI code.
///
/// Tutor messages are queued and revealed one by one behind a short "typing" pause
/// (pass `instant: true` for tests to append them synchronously).
@Observable
final class TutorEngine {

    enum Phase: Hashable {
        case idle
        /// A graded question is open (`current` is set).
        case question
        /// A guide card is on screen in explain mode.
        case card
        case dictionary
        /// Round summary shown; mode cards offered again.
        case finished
    }

    // Observable UI state
    private(set) var messages: [TutorMessage] = []
    private(set) var quickReplies: [QuickReply] = []
    private(set) var isTyping = false
    private(set) var mode: TutorMode?
    private(set) var phase: Phase = .idle
    /// The view presents the unit picker while this is true.
    var showUnitPicker = false
    private var current: Question?

    let state: AppState
    /// When true, tutor messages appear immediately (no typing delay). For tests / previews.
    @ObservationIgnored var instant: Bool

    // Delivery queue
    @ObservationIgnored private var outbox: [TutorMessage] = []
    @ObservationIgnored private var pendingReplies: [QuickReply] = []
    @ObservationIgnored private var pumping = false
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var nextId = 0
    @ObservationIgnored private var rng: TutorRNG
    @ObservationIgnored private var lastPhrase: [String: Int] = [:]

    // Round state
    @ObservationIgnored private var queue: [Exercise] = []
    @ObservationIgnored private var qIndex = 0
    @ObservationIgnored private var graded = 0
    @ObservationIgnored private var correctCount = 0
    @ObservationIgnored private var firstTryCount = 0
    @ObservationIgnored private var skipped = 0
    @ObservationIgnored private var lookupsFound = 0
    @ObservationIgnored private var topicCompleted = false
    @ObservationIgnored private var revisit: [Exercise] = []

    // Explain state
    @ObservationIgnored private var unit: CourseUnit?
    @ObservationIgnored private var cardIndex = 0
    @ObservationIgnored private var usedExerciseIds: Set<String> = []
    @ObservationIgnored private var usedExampleKeys: Set<String> = []

    @ObservationIgnored private var dictCache: [DictEntry]?

    init(state: AppState, seed: UInt64 = UInt64.random(in: 1...UInt64.max), instant: Bool = false) {
        self.state = state
        self.rng = TutorRNG(seed: seed)
        self.instant = instant
    }

    // MARK: Read-only helpers for the view

    var isEmpty: Bool { messages.isEmpty }
    var hasOpenQuestion: Bool { phase == .question && current != nil }
    /// Number of graded questions answered correctly in the current round.
    var roundCorrect: Int { correctCount }
    var roundGraded: Int { graded }

    var inputPlaceholder: String {
        if isTyping { return t("Râsu מקליד…", "Râsu is typing…") }
        switch phase {
        case .question:
            if let q = current {
                if q.copying { return t("העתיקו את המשפט…", "Copy the sentence…") }
                switch q.kind {
                case .options: return t("בחרו תשובה או הקלידו אותה…", "Pick an option or type it…")
                case .open: return t("התשובה שלכם ברומנית…", "Your answer in Romanian…")
                case .typed: return t("כתבו ברומנית…", "Type in Romanian…")
                }
            }
        case .dictionary:
            return t("מילה ברומנית, בעברית או באנגלית…", "A word in Romanian, Hebrew or English…")
        default:
            break
        }
        return t("כתבו הודעה…", "Write a message…")
    }

    /// False in dictionary mode, where the learner may type Hebrew or English.
    var expectsRomanian: Bool { phase != .dictionary }

    static func containsHebrew(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x0590...0x05FF).contains($0.value) }
    }

    // MARK: Public actions

    /// Clears the chat and returns to the start screen.
    func reset() {
        generation += 1
        outbox = []
        pendingReplies = []
        pumping = false
        messages = []
        quickReplies = []
        isTyping = false
        showUnitPicker = false
        mode = nil
        phase = .idle
        current = nil
        resetRound()
    }

    /// Opens the tutor in the mode another screen asked for (starts a fresh chat).
    func handle(_ request: TutorRequest) {
        reset()
        switch request {
        case .interview: start(.interview)
        case .weakSpots: start(.weakSpots)
        case .explain(let unitId): start(.explain(unitId: unitId))
        }
    }

    /// Starts a round in the given mode (continuing the same transcript).
    func start(_ newMode: TutorMode) {
        flush()
        showUnitPicker = false
        resetRound()
        current = nil
        mode = newMode
        var romanianTitle = false
        if case .explain(let id) = newMode { romanianTitle = findUnit(id) != nil }
        messages.append(TutorMessage(id: makeId(), role: .learner, text: label(for: newMode), icon: icon(for: newMode),
                                     isRomanian: romanianTitle, isChapter: true))
        switch newMode {
        case .interview: beginInterview()
        case .weakSpots: beginWeakSpots()
        case .explain(let id): beginExplain(id)
        case .quiz(let id):
            if let u = findUnit(id) {
                unit = u
                beginQuiz(u, lead: [])
            } else {
                missingTopic()
            }
        case .dictionary: beginDictionary()
        }
    }

    /// The learner typed something and pressed send.
    func send(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        flush()
        echo(text, romanian: expectsRomanian && !TutorEngine.containsHebrew(text))
        let f = AnswerChecker.fold(text)
        if (f.isEmpty && text.contains("?")) || ["hint", "רמז", "indiciu", "help"].contains(f) {
            giveHint()
            return
        }
        switch phase {
        case .question: answer(text)
        case .dictionary: dictionaryReply(text)
        case .card: cardChat(text, folded: f)
        case .idle, .finished: freeChat(text)
        }
    }

    /// The learner tapped a quick reply.
    func tap(_ reply: QuickReply) {
        flush()
        switch reply.action {
        case .start(let m):
            start(m)
        case .pickTopic:
            showUnitPicker = true
        case .option(let i):
            echo(reply.label, romanian: reply.isRomanian)
            chooseOption(i)
        case .hint:
            echo(reply.label, romanian: false, icon: reply.icon)
            giveHint()
        case .dontKnow:
            echo(reply.label, romanian: false, icon: reply.icon)
            dontKnow()
        case .skip:
            echo(reply.label, romanian: false, icon: reply.icon)
            skip()
        case .next:
            echo(reply.label, romanian: false, icon: reply.icon)
            next()
        case .finish:
            echo(reply.label, romanian: false, icon: reply.icon)
            finish()
        case .gotIt:
            echo(reply.label, romanian: false, icon: reply.icon)
            gotIt()
        case .anotherExample:
            echo(reply.label, romanian: false, icon: reply.icon)
            anotherExample()
        case .quizMe:
            echo(reply.label, romanian: false, icon: reply.icon)
            quizMe()
        }
    }

    /// Ends the round now (summary + XP).
    func finish() {
        switch phase {
        case .question, .card, .dictionary:
            finishRound(lead: [])
        case .idle, .finished:
            say([tutor(t("בכיף! על מה נעבוד עכשיו?", "Sure! What shall we work on now?"))], replies: modeReplies())
        }
    }

    // MARK: - Delivery

    private func makeId() -> Int {
        nextId += 1
        return nextId
    }

    private func tutor(_ text: String, title: String? = nil, ro: String? = nil, roTr: String? = nil,
                       speakable: Bool = true, listenOnly: Bool = false, examples: [TutorExample] = [],
                       table: [[String]]? = nil, tone: TutorMessage.Tone = .plain, cue: TutorMessage.Cue? = nil,
                       icon: String? = nil, folio: String? = nil, source: LText? = nil, official: Bool = false,
                       stamp: String? = nil) -> TutorMessage {
        TutorMessage(id: makeId(), role: .tutor, text: text, title: title, ro: ro, roTr: roTr,
                     speakable: speakable, listenOnly: listenOnly, examples: examples, table: table, tone: tone, cue: cue,
                     icon: icon, folio: folio, source: source, official: official, stamp: stamp)
    }

    private func echo(_ text: String, romanian: Bool, icon: String? = nil) {
        messages.append(TutorMessage(id: makeId(), role: .learner, text: text, ro: nil, icon: icon, isRomanian: romanian))
    }

    /// Queues tutor messages; `replies` appear once the last one has been "typed".
    private func say(_ msgs: [TutorMessage], replies: [QuickReply]) {
        quickReplies = []
        outbox.append(contentsOf: msgs)
        pendingReplies = replies
        pump()
    }

    private func pump() {
        if pumping { return }
        if outbox.isEmpty {
            isTyping = false
            quickReplies = pendingReplies
            return
        }
        if instant {
            messages.append(contentsOf: outbox)
            outbox = []
            isTyping = false
            quickReplies = pendingReplies
            return
        }
        pumping = true
        isTyping = true
        let delay = TutorEngine.typingDelay(for: outbox[0])
        let gen = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.generation == gen else { return }
            self.pumping = false
            if !self.outbox.isEmpty { self.messages.append(self.outbox.removeFirst()) }
            self.pump()
        }
    }

    /// Shows everything still queued right away (used before handling new learner input).
    private func flush() {
        guard pumping || !outbox.isEmpty else { return }
        generation += 1
        pumping = false
        messages.append(contentsOf: outbox)
        outbox = []
        isTyping = false
        quickReplies = pendingReplies
    }

    /// 0.5–0.9 s, a little longer for longer messages.
    static func typingDelay(for m: TutorMessage) -> Double {
        let length = m.text.count + (m.ro?.count ?? 0) + m.examples.reduce(0) { $0 + $1.ro.count }
        return 0.5 + min(0.4, Double(length) / 300.0)
    }

    // MARK: - Round bookkeeping

    private func resetRound() {
        queue = []
        qIndex = 0
        graded = 0
        correctCount = 0
        firstTryCount = 0
        skipped = 0
        lookupsFound = 0
        topicCompleted = false
        revisit = []
        unit = nil
        cardIndex = 0
        usedExerciseIds = []
        usedExampleKeys = []
    }

    private func label(for m: TutorMode) -> String {
        switch m {
        case .interview: return t("תרגול ראיון", "Interview practice")
        case .weakSpots: return t("חיזוק נקודות חלשות", "Fix my weak spots")
        case .explain(let id): return findUnit(id)?.titleRo ?? t("הסבר על נושא", "Explain a topic")
        case .quiz(let id): return t("בוחן", "Quiz") + " · " + (findUnit(id)?.titleRo ?? "")
        case .dictionary: return t("מה זה אומר?", "What does it mean?")
        }
    }

    /// Pictograms for the modes and the actions around them (SF Symbol names).
    enum Icons {
        static let interview = "building.columns.fill"
        static let weakSpots = "scope"
        static let explain = "text.book.closed.fill"
        static let quiz = "checklist"
        static let dictionary = "character.book.closed.fill"
        static let hint = "lightbulb"
        static let dontKnow = "questionmark.circle"
        static let skip = "arrow.uturn.forward"
        static let next = "arrow.forward"
        static let finish = "flag.checkered"
        static let gotIt = "checkmark"
        static let anotherExample = "plus"
        static let check = "checkmark.seal"
        static let summary = "flag.checkered"
    }

    private func icon(for m: TutorMode) -> String {
        switch m {
        case .interview: return Icons.interview
        case .weakSpots: return Icons.weakSpots
        case .explain(let id): return findUnit(id).map { Glyphs.symbol(for: $0.icon) } ?? Icons.explain
        case .quiz: return Icons.quiz
        case .dictionary: return Icons.dictionary
        }
    }

    private func modeReplies() -> [QuickReply] {
        [
            QuickReply(action: .start(.interview), label: t("ראיון", "Interview"), style: .primary, icon: Icons.interview),
            QuickReply(action: .start(.weakSpots), label: t("נקודות חלשות", "Weak spots"), icon: Icons.weakSpots),
            QuickReply(action: .pickTopic, label: t("הסבר על נושא", "Explain a topic"), icon: Icons.explain),
            QuickReply(action: .start(.dictionary), label: t("מה זה אומר?", "What does it mean?"), icon: Icons.dictionary),
        ]
    }

    private var finishReply: QuickReply {
        QuickReply(action: .finish, label: t("סיום", "Finish"), style: .quiet, icon: Icons.finish)
    }

    private func questionReplies() -> [QuickReply] {
        var out: [QuickReply] = []
        if let q = current, !q.copying, case .options(let opts) = q.kind {
            for (i, o) in opts.enumerated() where !q.eliminated.contains(i) {
                out.append(QuickReply(action: .option(i), label: o(state.lang), style: .answer, isRomanian: o.he == o.en))
            }
        }
        out.append(QuickReply(action: .hint, label: t("רמז", "Hint"), icon: Icons.hint))
        out.append(QuickReply(action: .dontKnow, label: t("לא יודע/ת", "I don't know"), icon: Icons.dontKnow))
        out.append(QuickReply(action: .skip, label: t("דלג", "Skip"), icon: Icons.skip))
        out.append(finishReply)
        return out
    }

    private func copyReplies() -> [QuickReply] {
        [
            QuickReply(action: .next, label: t("הבא", "Next"), style: .primary, icon: Icons.next),
            finishReply,
        ]
    }

    private func cardReplies() -> [QuickReply] {
        [
            QuickReply(action: .gotIt, label: t("הבנתי — הלאה", "Got it — next"), style: .primary, icon: Icons.gotIt),
            QuickReply(action: .anotherExample, label: t("עוד דוגמה", "Another example"), icon: Icons.anotherExample),
            QuickReply(action: .quizMe, label: t("בחנו אותי על זה", "Quiz me on this"), icon: Icons.quiz),
            finishReply,
        ]
    }

    private func findUnit(_ id: String) -> CourseUnit? {
        state.content.course.allUnits.first { $0.id == id }
    }

    private func isFromDoneLesson(_ ex: Exercise) -> Bool {
        guard let lessonId = state.content.lessonOfExercise[ex.id] else { return false }
        return state.isLessonDone(lessonId)
    }

    private func markRevisit(_ ex: Exercise) {
        if !revisit.contains(where: { $0.id == ex.id }) { revisit.append(ex) }
    }

    private func missingTopic() {
        phase = .finished
        say([tutor(t("Hmm, לא מצאתי את הנושא הזה. בואו נבחר משהו אחר:", "Hmm, I couldn't find that topic. Let's pick something else:"))],
            replies: modeReplies())
    }

    // MARK: - Mode starts

    private func beginInterview() {
        let all = state.content.exerciseIndex.values
            .filter { $0.type == .speak && !($0.ro ?? "").isEmpty }
            .sorted { $0.id < $1.id }
        let done = all.filter { isFromDoneLesson($0) }.shuffled(using: &rng)
        let rest = all.filter { !isFromDoneLesson($0) }.shuffled(using: &rng)
        queue = Array((done + rest).prefix(6))
        guard !queue.isEmpty else {
            phase = .finished
            say([tutor(t("עוד אין לי שאלות ראיון בחומרי הקורס. בינתיים, אולי משהו אחר?", "I don't have interview questions in the course yet. Something else meanwhile?"))],
                replies: modeReplies())
            return
        }
        let intro = tutor(t("Bună ziua! מעכשיו אני הפקיד בקונסוליה. אשאל ברומנית, ואתם עונים במשפטים מלאים — בדיוק כמו בראיון האמיתי. \(queue.count) שאלות. מתחילים!",
                            "Bună ziua! From here on I'm the officer at the consulate. I'll ask in Romanian and you answer in full sentences — just like the real interview. \(queue.count) questions. Let's begin!"))
        nextQuestion(lead: [intro])
    }

    private func beginWeakSpots() {
        let plan = SessionBuilder.weakSpots(state: state, count: 14)
        queue = Array(plan.exercises.filter { $0.type != .match && makeQuestion($0) != nil }.prefix(8))
        guard !queue.isEmpty else {
            phase = .finished
            say([tutor(t("עוד אין לי מספיק מידע על הנקודות החלשות. סיימו שיעור או שניים, ואז נחזור לזה יחד.", "I don't have enough to go on yet. Finish a lesson or two and we'll come back to this together."))],
                replies: modeReplies())
            return
        }
        let intro = tutor(t("בואו נחזק כמה דברים שעדיין קצת מבלבלים. \(queue.count) שאלות, בלי לחץ — ואפשר לבקש רמז בכל רגע.",
                            "Let's strengthen a few things that still trip you up. \(queue.count) questions, no pressure — and you can ask for a hint any time."))
        nextQuestion(lead: [intro])
    }

    private func beginExplain(_ unitId: String) {
        guard let u = findUnit(unitId) else { missingTopic(); return }
        unit = u
        cardIndex = 0
        if u.guide.isEmpty {
            mode = .quiz(unitId: u.id)
            let msg = tutor(t("לנושא הזה עוד אין סיכום, אז בואו נעשה בוחן קצר במקום.",
                              "This topic has no notes yet, so let's do a short quiz instead."))
            beginQuiz(u, lead: [msg])
            return
        }
        let n = u.guide.count
        let intro = tutor(t(u.title) + " — " + t("בואו נעבור על זה יחד. יש \(n) כרטיסים קצרים, ואחרי כל אחד אשאל שאלה קטנה כדי לוודא שזה יושב.",
                                                 "let's go through it together. There are \(n) short cards, and after each one I'll ask a quick question to make sure it sticks."))
        showCard(lead: [intro])
    }

    private func beginQuiz(_ u: CourseUnit, lead: [TutorMessage]) {
        let all = u.lessons.flatMap(\.exercises).filter { $0.type != .match && makeQuestion($0) != nil }
        var pool = all.filter { $0.type != .speak && !usedExerciseIds.contains($0.id) }.shuffled(using: &rng)
        if pool.count < 5 {
            let extra = all.filter { ex in !pool.contains { $0.id == ex.id } }.shuffled(using: &rng)
            pool += extra
        }
        queue = Array(pool.prefix(5))
        qIndex = 0
        guard !queue.isEmpty else {
            finishRound(lead: lead + [tutor(t("אין לי שאלות על הנושא הזה עדיין.", "I don't have questions on this topic yet."))])
            return
        }
        let intro = tutor(t("בואו נראה מה נשאר! \(queue.count) שאלות קצרות על \(u.titleRo).",
                            "Let's see what stuck! \(queue.count) quick questions on \(u.titleRo)."))
        nextQuestion(lead: lead + [intro])
    }

    private func beginDictionary() {
        phase = .dictionary
        say([tutor(t("שאלו אותי על כל מילה — ברומנית, בעברית או באנגלית — ואגיד לכם מה היא אומרת, עם דוגמאות מהקורס.",
                     "Ask me about any word — in Romanian, Hebrew or English — and I'll tell you what it means, with examples from the course."))],
            replies: [finishReply])
    }

    // MARK: - Questions

    private struct Question {
        enum Kind {
            case open(keywords: [[String]])
            case options([LText])
            case typed(answer: String, accept: [String])
        }
        var exercise: Exercise
        var kind: Kind
        var misses = 0
        var hintLevel = 0
        /// A graded attempt has been recorded (later ones are not first tries).
        var recorded = false
        var eliminated: Set<Int> = []
        /// After the model answer was revealed in interview: "write it once to make it stick".
        var copying = false
        var copyTries = 0
        var started = Date()
    }

    private func makeQuestion(_ ex: Exercise) -> Question? {
        switch ex.type {
        case .speak:
            guard !(ex.ro ?? "").isEmpty else { return nil }
            return Question(exercise: ex, kind: .open(keywords: ex.keywords ?? []))
        case .choice, .cloze:
            guard let opts = ex.options, opts.count >= 2, ex.answer != nil else { return nil }
            return Question(exercise: ex, kind: .options(opts.shuffled(using: &rng)))
        case .listen:
            guard !(ex.ro ?? "").isEmpty else { return nil }
            if let opts = ex.options, opts.count >= 2, ex.answer != nil {
                return Question(exercise: ex, kind: .options(opts.shuffled(using: &rng)))
            }
            let answer = (ex.answer?.isEmpty == false ? ex.answer : ex.ro) ?? ""
            return Question(exercise: ex, kind: .typed(answer: answer, accept: ex.accept ?? []))
        case .type:
            guard let answer = ex.answer, !answer.isEmpty else { return nil }
            var accept = ex.accept ?? []
            if let ro = ex.ro, ro.contains("___") {
                let stripped = TutorEngine.stripNotes(ro)
                accept.append(stripped.replacingOccurrences(of: "___", with: answer))
                for alt in ex.accept ?? [] { accept.append(stripped.replacingOccurrences(of: "___", with: alt)) }
            }
            return Question(exercise: ex, kind: .typed(answer: answer, accept: accept))
        case .build:
            guard let answer = ex.answer, !answer.isEmpty else { return nil }
            return Question(exercise: ex, kind: .typed(answer: answer, accept: ex.accept ?? []))
        case .match:
            return nil
        }
    }

    /// Asks `queue[qIndex]`, or ends the round when the queue is exhausted.
    private func nextQuestion(lead: [TutorMessage]) {
        while qIndex < queue.count, makeQuestion(queue[qIndex]) == nil { qIndex += 1 }
        guard qIndex < queue.count, var q = makeQuestion(queue[qIndex]) else {
            finishRound(lead: lead)
            return
        }
        q.started = Date()
        current = q
        phase = .question
        let icon: String
        switch mode {
        case .interview: icon = Icons.interview
        case .quiz: icon = Icons.quiz
        default: icon = Icons.weakSpots
        }
        let folio = "\(qIndex + 1)/\(queue.count)"
        let transition = (qIndex > 0 && q.exercise.type == .speak) ? pick("nextQ", TutorPhrases.nextInterviewQuestion) : nil
        say(lead + [questionMessage(q, caption: nil, icon: icon, folio: folio, transition: transition)], replies: questionReplies())
    }

    /// A question slip. `caption` overrides the slip's heading ("Quick check"); speaking questions come from the officer.
    private func questionMessage(_ q: Question, caption: String?, icon: String, folio: String?, transition: String?) -> TutorMessage {
        let ex = q.exercise
        let tr = ex.tr.map { t($0) }
        let prompt = ex.prompt.map { t($0) }
        let title = caption ?? t("שאלה", "Question")
        func slip(_ text: String, ro: String? = nil, roTr: String? = nil, listenOnly: Bool = false) -> TutorMessage {
            tutor(text, title: title, ro: ro, roTr: roTr, listenOnly: listenOnly, tone: .question, icon: icon, folio: folio)
        }
        switch ex.type {
        case .speak:
            let text = transition ?? (qIndex == 0 && mode == .interview ? t("שאלה ראשונה:", "First question:") : "")
            let heading = caption ?? (mode == .interview ? t("הפקיד שואל", "The officer asks") : t("שאלת ראיון", "Interview question"))
            return tutor(text, title: heading, ro: ex.ro, roTr: tr, tone: .question, icon: Icons.interview, folio: folio, official: true)
        case .choice:
            return slip(prompt ?? t("מה התשובה הנכונה?", "Which one is right?"), ro: ex.ro)
        case .cloze:
            return slip(prompt ?? t("איזו מילה חסרה כאן?", "Which word fills the gap?"), ro: ex.ro, roTr: tr)
        case .listen:
            if case .options(let opts) = q.kind {
                let romanianOptions = opts.allSatisfy { $0.he == $0.en }
                let text = romanianOptions ? t("הקשיבו — מה שמעתם?", "Listen — which one did you hear?")
                                           : t("הקשיבו — מה זה אומר?", "Listen — what does it mean?")
                return slip(text, ro: ex.ro, listenOnly: true)
            }
            return slip(t("הקשיבו, וכתבו בדיוק מה ששמעתם.", "Listen, then type exactly what you hear."), ro: ex.ro, listenOnly: true)
        case .type:
            if let ro = ex.ro {
                return slip(prompt ?? t("השלימו את החסר — הקלידו את המילה שחסרה:", "Fill the gap — type the missing word:"), ro: ro, roTr: tr)
            }
            if let tr {
                return slip(t("איך אומרים ברומנית: \"\(tr)\"?", "How do you say “\(tr)” in Romanian?"))
            }
            return slip(prompt ?? t("כתבו ברומנית:", "Write it in Romanian:"))
        case .build:
            if let tr {
                return slip(t("איך אומרים ברומנית: \"\(tr)\"?", "How do you say “\(tr)” in Romanian?"))
            }
            return slip(prompt ?? t("כתבו ברומנית:", "Write it in Romanian:"))
        case .match:
            return slip(prompt ?? "")
        }
    }

    private func answer(_ raw: String) {
        guard let q = current else { return }
        if q.copying { handleCopy(raw); return }
        switch q.kind {
        case .open(let keywords):
            let words = AnswerChecker.fold(raw).split(separator: " ").count
            let good: Bool
            if keywords.isEmpty {
                good = words >= 2
            } else {
                good = AnswerChecker.checkOpen(raw, keywords: keywords).isGood
            }
            if good { correct(.correct, given: raw) } else { wrong(given: raw, tooShort: words < 2) }
        case .options(let opts):
            guard let i = matchOption(raw, opts) else {
                say([tutor(t("בחרו אחת מהאפשרויות שמעל שורת הכתיבה (או הקלידו אותה בדיוק).", "Pick one of the options just above the message box (or type it exactly)."))],
                    replies: questionReplies())
                return
            }
            chooseOption(i)
        case .typed(let answer, let accept):
            let verdict = AnswerChecker.check(raw, answer: answer, accept: accept)
            if verdict.isCorrect { correct(verdict, given: raw) } else { wrong(given: raw) }
        }
    }

    private func matchOption(_ raw: String, _ opts: [LText]) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let n = Int(trimmed), n >= 1, n <= opts.count { return n - 1 }
        if let i = opts.firstIndex(where: { AnswerChecker.sameOption($0.he, raw) || AnswerChecker.sameOption($0.en, raw) }) { return i }
        let f = AnswerChecker.fold(raw)
        return opts.firstIndex { AnswerChecker.fold($0.he) == f || AnswerChecker.fold($0.en) == f }
    }

    private func isCorrectOption(_ o: LText, _ ex: Exercise) -> Bool {
        guard let a = ex.answer else { return false }
        return AnswerChecker.sameOption(o.en, a) || AnswerChecker.sameOption(o.he, a)
    }

    private func chooseOption(_ i: Int) {
        guard phase == .question, var q = current, !q.copying, case .options(let opts) = q.kind, i >= 0, i < opts.count else { return }
        let o = opts[i]
        if isCorrectOption(o, q.exercise) {
            correct(.correct, given: o(state.lang))
        } else {
            q.eliminated.insert(i)
            current = q
            wrong(given: o(state.lang), wrongOption: o)
        }
    }

    private func elapsed(_ q: Question) -> Double { Date().timeIntervalSince(q.started) }

    private func correct(_ verdict: AnswerVerdict, given: String) {
        guard var q = current else { return }
        let ex = q.exercise
        let firstTry = !q.recorded
        state.record(exercise: ex, correct: true, seconds: elapsed(q), given: given, firstTry: firstTry)
        if firstTry { graded += 1 }
        q.recorded = true
        current = q
        correctCount += 1
        if q.misses == 0 && firstTry { firstTryCount += 1 }

        var msgs: [TutorMessage] = []
        let praise: String
        if q.misses > 0 || q.hintLevel > 0 {
            praise = pick("praiseRetry", TutorPhrases.praiseAfterRetry)
        } else if ex.type == .speak {
            praise = pick("praiseInterview", TutorPhrases.praiseInterview)
        } else {
            praise = pick("praise", TutorPhrases.praise)
        }

        if ex.type == .speak {
            msgs.append(tutor(praise, tone: .praise, cue: .correct))
            if let model = ex.model, !model.isEmpty {
                msgs.append(tutor(t("ככה אפשר להגיד את זה בצורה טבעית:", "A natural way to say it:"), ro: model, roTr: ex.modelTr.map { t($0) }))
            }
            if let explain = ex.explain {
                msgs.append(tutor(pick("tip", TutorPhrases.tipLead) + t(explain)))
            }
        } else {
            switch verdict {
            case .correctNoDiacritics:
                msgs.append(tutor(praise + "\n" + t("רק שימו לב לסימנים הקטנים (ă â î ș ț) — כותבים כך:", "Just mind the little marks (ă â î ș ț) — it's written:"),
                                  ro: spelling(for: q, given: given), tone: .praise, cue: .correct))
            case .almost:
                msgs.append(tutor(praise + "\n" + t("טעות הקלדה קטנטנה — האיות המדויק:", "One tiny typo — the exact spelling:"),
                                  ro: spelling(for: q, given: given), tone: .praise, cue: .correct))
            default:
                let parts = revealParts(q)
                msgs.append(tutor(praise, ro: parts.ro, roTr: parts.roTr, tone: .praise, cue: .correct))
            }
            msgs.append(contentsOf: whyMessages(ex))
        }
        resolve(lead: msgs)
    }

    private func wrong(given: String, tooShort: Bool = false, wrongOption: LText? = nil) {
        guard var q = current else { return }
        let ex = q.exercise
        let firstTry = !q.recorded
        state.record(exercise: ex, correct: false, seconds: elapsed(q), given: given, firstTry: firstTry)
        if firstTry { graded += 1 }
        q.recorded = true
        q.misses += 1
        markRevisit(ex)
        current = q

        if q.misses >= 2 {
            reveal(lead: [tutor(pick("missAgain", TutorPhrases.secondMiss), tone: .nudge, cue: .wrong)])
            return
        }

        // First miss: a Socratic nudge, never the answer.
        var lines = [pick("nudge", TutorPhrases.nudgeLead)]
        if ex.type == .speak {
            lines.append(tooShort ? t("נסו לענות במשפט שלם — הפקיד אוהב משפטים מלאים.", "Try a whole sentence — the officer loves full sentences.")
                                  : t("בתשובה חסר עוד משהו חשוב. מה בדיוק שואלים אתכם?", "Something important is still missing. What exactly is the question asking?"))
        } else if let wrongOption {
            let w = wrongOption(state.lang)
            lines.append(t("\"\(w)\" זו לא התשובה.", "“\(w)” isn't it."))
        }
        q.hintLevel = max(q.hintLevel, 0) + 1
        current = q
        let hint = hintMessage(q, level: q.hintLevel, lead: lines.joined(separator: " "))
        var retry = hint ?? tutor(lines.joined(separator: " "), tone: .nudge)
        retry.text += "\n" + pick("tryAgain", TutorPhrases.tryAgain)
        retry.cue = .wrong
        say([retry], replies: questionReplies())
    }

    private func reveal(lead: [TutorMessage]) {
        guard var q = current else { return }
        let ex = q.exercise
        var msgs = lead
        let parts = revealParts(q)
        var text = ex.type == .speak ? t("הנה דרך אחת לענות:", "Here's one way to answer:") : t("התשובה:", "The answer:")
        if let a = parts.answerText { text += " " + a }
        msgs.append(tutor(text, ro: parts.ro, roTr: parts.roTr, tone: .reveal))
        msgs.append(contentsOf: whyMessages(ex))
        if ex.type == .speak {
            q.copying = true
            current = q
            msgs.append(tutor(t("עכשיו כתבו את זה פעם אחת בעצמכם, כדי שזה יידבק (או הקישו \"הבא\").",
                                "Now write it out once yourself so it sticks (or tap “Next”).")))
            say(msgs, replies: copyReplies())
            return
        }
        resolve(lead: msgs)
    }

    private func handleCopy(_ raw: String) {
        guard var q = current, let model = q.exercise.model else { resolve(lead: []); return }
        let a = AnswerChecker.fold(raw), b = AnswerChecker.fold(model)
        let ok = AnswerChecker.check(raw, answer: model).isCorrect
            || AnswerChecker.editDistance(a, b) <= max(2, b.count / 10)
        if ok {
            resolve(lead: [tutor(pick("copied", TutorPhrases.copied), tone: .praise, cue: .correct)])
            return
        }
        q.copyTries += 1
        current = q
        if q.copyTries >= 2 {
            resolve(lead: [tutor(t("כמעט! ככל שכותבים את זה יותר, זה נדבק יותר. ממשיכים.", "Almost! The more you write it, the better it sticks. Let's move on."))])
        } else {
            say([tutor(t("כמעט! השוו מילה במילה עם המשפט למעלה ונסו שוב — או הקישו \"הבא\".", "Almost! Compare it word by word with the sentence above and try once more — or tap “Next”."),
                       ro: model, tone: .nudge)],
                replies: copyReplies())
        }
    }

    private func giveHint() {
        guard phase == .question, var q = current else {
            let replies = phase == .card ? cardReplies() : (phase == .dictionary ? quickReplies : modeReplies())
            say([tutor(t("רמזים אני נותן רק כשיש שאלה פתוחה — בקשו אחד באמצע תרגיל.", "I only give hints while a question is open — ask for one mid-exercise."))], replies: replies)
            return
        }
        if q.copying {
            say([tutor(t("פשוט העתיקו את המשפט הזה:", "Just copy this sentence:"), ro: q.exercise.model)], replies: copyReplies())
            return
        }
        q.hintLevel += 1
        current = q
        if let m = hintMessage(q, level: q.hintLevel, lead: nil) {
            say([m], replies: questionReplies())
        } else {
            say([tutor(t("נגמרו לי הרמזים! נסו בכל זאת — או הקישו \"לא יודע/ת\" ונסתכל על זה יחד.", "I'm out of hints! Give it a go anyway — or tap “I don't know” and we'll look at it together."), tone: .nudge)],
                replies: questionReplies())
        }
    }

    /// The `level`-th hint (1-based) for the question, or nil when none is left.
    /// Option hints may eliminate a wrong option (mutates `current`).
    private func hintMessage(_ q: Question, level: Int, lead: String?) -> TutorMessage? {
        let ex = q.exercise
        var steps: [(text: String, ro: String?, speakable: Bool)] = []
        if let h = ex.hint { steps.append((t(h), nil, true)) }
        switch q.kind {
        case .open:
            if let model = ex.model, let frame = TutorEngine.frame(of: model) {
                steps.append((t("נסו להתחיל כך:", "Try starting like this:"), frame, true))
            }
        case .typed(let answer, _):
            let words = AnswerChecker.tiles(for: answer)
            if !words.isEmpty {
                let initials = words.map { String($0.prefix(1)) + "…" }.joined(separator: " ")
                let text = words.count == 1
                    ? t("מילה אחת, שמתחילה כך:", "It's one word, starting like this:")
                    : t("\(words.count) מילים, שמתחילות כך:", "\(words.count) words, starting like this:")
                steps.append((text, initials, false))
            }
        case .options(let opts):
            // Eliminate a wrong option as long as at least two remain.
            let remaining = opts.indices.filter { !q.eliminated.contains($0) }
            if remaining.count > 2, let drop = remaining.first(where: { !isCorrectOption(opts[$0], ex) }) {
                let w = opts[drop](state.lang)
                steps.append((t("אני יכול להגיד לכם ש-\"\(w)\" זו לא התשובה.", "I can tell you it's not “\(w)”."), nil, true))
                if level == steps.count, var cur = current {
                    cur.eliminated.insert(drop)
                    current = cur
                }
            }
            if steps.isEmpty {
                let strategy = ex.type == .cloze
                    ? t("קראו את המשפט בקול עם כל אחת מהאפשרויות — איזו מתאימה למילים שמסביב?", "Read the sentence aloud with each option — which one fits the words around the gap?")
                    : t("חשבו רגע: איזו אפשרות אפשר לפסול בוודאות? מה שנשאר הוא כנראה התשובה.", "Think it through: which option can you rule out for sure? Whatever is left is probably it.")
                steps.append((strategy, nil, true))
            }
        }
        guard level >= 1, level <= steps.count else { return nil }
        let s = steps[level - 1]
        let text = [lead, s.text].compactMap { $0 }.joined(separator: "\n")
        return tutor(text, ro: s.ro, speakable: s.speakable, tone: .nudge, icon: Icons.hint)
    }

    private func dontKnow() {
        guard phase == .question, var q = current else {
            finish()
            return
        }
        if q.copying { resolve(lead: []); return }
        let firstTry = !q.recorded
        state.record(exercise: q.exercise, correct: false, seconds: elapsed(q), given: "", firstTry: firstTry)
        if firstTry { graded += 1 }
        q.recorded = true
        q.misses = max(q.misses, 2)
        markRevisit(q.exercise)
        current = q
        reveal(lead: [tutor(pick("idk", TutorPhrases.dontKnow), tone: .nudge)])
    }

    private func skip() {
        guard phase == .question, let q = current else {
            if phase == .card { gotIt() }
            return
        }
        if q.copying { resolve(lead: []); return }
        if !q.recorded { skipped += 1 }
        resolve(lead: [tutor(pick("skip", TutorPhrases.skip))])
    }

    private func next() {
        switch phase {
        case .question: skip()
        case .card: gotIt()
        default: finish()
        }
    }

    /// The open question is done (right, revealed or skipped): move on.
    private func resolve(lead: [TutorMessage]) {
        current = nil
        if case .explain = mode {
            cardIndex += 1
            showCard(lead: lead)
        } else {
            qIndex += 1
            nextQuestion(lead: lead)
        }
    }

    // MARK: - Answer presentation

    private struct RevealParts {
        var answerText: String?
        var ro: String?
        var roTr: String?
    }

    private func correctOption(_ ex: Exercise, _ opts: [LText]? = nil) -> LText? {
        (opts ?? ex.options ?? []).first { isCorrectOption($0, ex) }
    }

    private func revealParts(_ q: Question) -> RevealParts {
        let ex = q.exercise
        let tr = ex.tr.map { t($0) }
        switch ex.type {
        case .choice:
            guard let o = correctOption(ex) else { return RevealParts(answerText: ex.answer) }
            if o.he == o.en { return RevealParts(ro: o.en, roTr: nil) }
            return RevealParts(answerText: "\"\(o(state.lang))\"", ro: ex.ro, roTr: ex.ro == nil ? nil : o(state.lang))
        case .cloze:
            let filled = (ex.ro ?? "").replacingOccurrences(of: "___", with: ex.answer ?? "")
            return RevealParts(ro: filled, roTr: tr)
        case .listen:
            if let o = correctOption(ex), o.he != o.en {
                return RevealParts(ro: ex.ro, roTr: o(state.lang))
            }
            return RevealParts(ro: ex.ro, roTr: tr)
        case .type:
            if let ro = ex.ro, let a = ex.answer {
                return RevealParts(ro: TutorEngine.stripNotes(ro).replacingOccurrences(of: "___", with: a), roTr: tr)
            }
            return RevealParts(ro: ex.answer, roTr: tr)
        case .build:
            return RevealParts(ro: ex.answer, roTr: tr)
        case .speak:
            return RevealParts(ro: ex.model, roTr: ex.modelTr.map { t($0) })
        case .match:
            return RevealParts()
        }
    }

    /// The accepted spelling closest to what the learner typed.
    private func spelling(for q: Question, given: String) -> String? {
        guard case .typed(let answer, let accept) = q.kind else { return nil }
        let f = AnswerChecker.fold(given)
        let candidates = [answer] + accept
        if let exact = candidates.first(where: { AnswerChecker.fold($0) == f }) { return exact }
        return candidates.min { AnswerChecker.editDistance(AnswerChecker.fold($0), f) < AnswerChecker.editDistance(AnswerChecker.fold($1), f) }
    }

    private func whyMessages(_ ex: Exercise) -> [TutorMessage] {
        guard let explain = ex.explain, !explain.isEmpty else { return [] }
        return [tutor(pick("why", TutorPhrases.whyLead) + t(explain))]
    }

    // MARK: - Explain a topic

    private func showCard(lead: [TutorMessage]) {
        guard let u = unit else { finishRound(lead: lead); return }
        guard cardIndex < u.guide.count else {
            topicCompleted = true
            finishRound(lead: lead + [tutor(t("זה כל הנושא! Foarte bine!", "That's the whole topic! Foarte bine!"), tone: .praise)])
            return
        }
        let card = u.guide[cardIndex]
        let examples = (card.examples ?? []).map { TutorExample(ro: $0.ro, tr: t($0.tr)) }
        let msg = tutor(t(card.body),
                        title: t(card.title),
                        examples: examples,
                        table: card.table,
                        tone: .card,
                        icon: Icons.explain,
                        folio: "\(cardIndex + 1)/\(u.guide.count)",
                        source: card.body)
        phase = .card
        current = nil
        say(lead + [msg], replies: cardReplies())
    }

    private func gotIt() {
        guard phase == .card, let u = unit, cardIndex < u.guide.count else { return }
        guard let ex = pickCheck(for: u.guide[cardIndex], in: u), var q = makeQuestion(ex) else {
            cardIndex += 1
            showCard(lead: [tutor(pick("onward", TutorPhrases.onward))])
            return
        }
        usedExerciseIds.insert(ex.id)
        q.started = Date()
        current = q
        phase = .question
        let msg = questionMessage(q, caption: t("בדיקה קטנה", "Quick check"), icon: Icons.check, folio: nil, transition: nil)
        say([msg], replies: questionReplies())
    }

    private static func words(_ s: String) -> Set<String> {
        Set(AnswerChecker.fold(s).split(separator: " ").map(String.init).filter { $0.count >= 3 })
    }

    private func cardWords(_ card: GuideCard) -> Set<String> {
        var w = Set<String>()
        for e in card.examples ?? [] { w.formUnion(TutorEngine.words(e.ro)) }
        for row in card.table ?? [] { for cell in row { w.formUnion(TutorEngine.words(cell)) } }
        return w
    }

    private func exerciseWords(_ ex: Exercise) -> Set<String> {
        var parts = [ex.ro, ex.answer, ex.model].compactMap { $0 }
        parts += (ex.options ?? []).filter { $0.he == $0.en }.map(\.en)
        return TutorEngine.words(parts.joined(separator: " "))
    }

    /// A check question for the card: choice/cloze first, the one sharing most words with the card.
    private func pickCheck(for card: GuideCard, in u: CourseUnit) -> Exercise? {
        let all = u.lessons.flatMap(\.exercises).filter { !usedExerciseIds.contains($0.id) && makeQuestion($0) != nil }
        let cw = cardWords(card)
        func best(_ list: [Exercise]) -> Exercise? {
            let scored = list.map { ($0, exerciseWords($0).intersection(cw).count) }
            let top = scored.map { $0.1 }.max() ?? 0
            let tied = scored.filter { $0.1 == top }.map { $0.0 }
            return tied.isEmpty ? nil : tied[Int(rng.next() % UInt64(tied.count))]
        }
        let preferred = all.filter { $0.type == .choice || $0.type == .cloze }
        if let ex = best(preferred) { return ex }
        let fallback = all.filter { $0.type == .listen || $0.type == .type || $0.type == .build }
        return best(fallback)
    }

    private func examplePool(_ u: CourseUnit) -> [(key: String, ex: TutorExample)] {
        var out: [(key: String, ex: TutorExample)] = []
        func add(_ ro: String?, _ tr: LText?) {
            guard let ro, !ro.isEmpty, let tr, !tr.isEmpty, !ro.contains("___") else { return }
            out.append((key: AnswerChecker.fold(ro), ex: TutorExample(ro: ro, tr: t(tr))))
        }
        for card in u.guide { for e in card.examples ?? [] { add(e.ro, e.tr) } }
        for ex in u.lessons.flatMap(\.exercises) {
            switch ex.type {
            case .cloze: add(ex.ro?.replacingOccurrences(of: "___", with: ex.answer ?? ""), ex.tr)
            case .build: add(ex.answer, ex.tr)
            case .type:
                if let ro = ex.ro, let a = ex.answer { add(TutorEngine.stripNotes(ro).replacingOccurrences(of: "___", with: a), ex.tr) }
                else { add(ex.answer, ex.tr) }
            case .speak: add(ex.model, ex.modelTr)
            case .listen: add(ex.ro, ex.tr)
            case .choice, .match: break
            }
        }
        return out
    }

    private func anotherExample() {
        guard let u = unit, cardIndex < u.guide.count else { return }
        let card = u.guide[cardIndex]
        let shown = Set((card.examples ?? []).map { AnswerChecker.fold($0.ro) })
        let cw = cardWords(card)
        var seen = Set<String>()
        let candidates = examplePool(u).filter { item in
            !shown.contains(item.key) && !usedExampleKeys.contains(item.key) && seen.insert(item.key).inserted
        }
        let scored = candidates.map { ($0, TutorEngine.words($0.ex.ro).intersection(cw).count) }
        let top = scored.map { $0.1 }.max() ?? 0
        let tied = scored.filter { $0.1 == top }.map { $0.0 }
        guard !tied.isEmpty else {
            say([tutor(t("נגמרו לי הדוגמאות לכרטיס הזה. אולי בוחן קצר?", "That's all the examples I have for this card. How about a quick quiz?"))], replies: cardReplies())
            return
        }
        let choice = tied[Int(rng.next() % UInt64(tied.count))]
        usedExampleKeys.insert(choice.key)
        say([tutor(pick("example", TutorPhrases.anotherExample), examples: [choice.ex])], replies: cardReplies())
    }

    private func quizMe() {
        guard let u = unit else { return }
        mode = .quiz(unitId: u.id)
        beginQuiz(u, lead: [])
    }

    private func cardChat(_ text: String, folded f: String) {
        let goWords: Set<String> = ["next", "ok", "okay", "da", "gata", "got it", "yes", "הבא", "הבנתי", "כן", "אוקיי", "יאללה"]
        if goWords.contains(f) { gotIt(); return }
        let (msgs, found) = lookupMessages(text)
        if found {
            say(msgs + [tutor(t("נמשיך עם הכרטיס?", "Shall we carry on with the card?"))], replies: cardReplies())
        } else {
            say([tutor(t("אני מורה עם תסריט, אז הודעות חופשיות לא תמיד ברורות לי. כשמוכנים, הקישו \"הבנתי — הלאה\", או בקשו עוד דוגמה.", "I'm a scripted tutor, so free-form messages can lose me. When you're ready, tap “Got it — next”, or ask for another example."))],
                replies: cardReplies())
        }
    }

    private func freeChat(_ text: String) {
        let (msgs, found) = lookupMessages(text)
        if found {
            say(msgs + [tutor(t("מה נעשה עכשיו?", "What shall we do next?"))], replies: modeReplies())
        } else {
            say([tutor(t("בואו נבחר משהו לעשות יחד:", "Let's pick something to do together:"))], replies: modeReplies())
        }
    }

    // MARK: - Dictionary

    private struct DictEntry {
        var ro: String
        var meaning: LText
        var isSentence: Bool
        var roForms: Set<String>
        var meaningForms: Set<String>
    }

    private static let articles = ["un ", "o ", "niste ", "a ", "an ", "the ", "to "]

    private static func forms(_ s: String) -> Set<String> {
        var out = Set<String>()
        let separators: Set<Character> = ["/", ",", ";", "(", ")", "–", "—", "="]
        let pieces = s.split(whereSeparator: { separators.contains($0) }).map(String.init) + [s]
        for p in pieces {
            let f = AnswerChecker.fold(p)
            guard !f.isEmpty else { continue }
            out.insert(f)
            for a in articles where f.hasPrefix(a) && f.count > a.count {
                out.insert(String(f.dropFirst(a.count)))
            }
        }
        return out
    }

    private func dictionary() -> [DictEntry] {
        if let d = dictCache { return d }
        var out: [DictEntry] = []
        var seen = Set<String>()
        func add(_ ro: String?, _ m: LText?) {
            guard let ro, let m, !m.isEmpty else { return }
            let clean = TutorEngine.stripNotes(ro)
            guard !clean.isEmpty, !clean.contains("___") else { return }
            let key = AnswerChecker.fold(clean) + "|" + AnswerChecker.fold(m.en)
            guard seen.insert(key).inserted else { return }
            let count = AnswerChecker.tiles(for: clean).count
            let sentence = count > 3 || (count > 2 && clean.contains(where: { ".!?".contains($0) }))
            out.append(DictEntry(ro: clean, meaning: m, isSentence: sentence,
                                 roForms: TutorEngine.forms(clean),
                                 meaningForms: TutorEngine.forms(m.he).union(TutorEngine.forms(m.en))))
        }
        for u in state.content.course.allUnits {
            for card in u.guide { for e in card.examples ?? [] { add(e.ro, e.tr) } }
            for ex in u.lessons.flatMap(\.exercises) {
                switch ex.type {
                case .match:
                    for p in ex.pairs ?? [] { add(p.ro, p.tr) }
                case .choice, .listen:
                    if let o = correctOption(ex), o.he != o.en, !["true", "false"].contains(AnswerChecker.fold(o.en)) {
                        add(ex.ro, o)
                    } else if ex.type == .listen {
                        add(ex.ro, ex.tr)
                    }
                case .cloze:
                    add(ex.ro?.replacingOccurrences(of: "___", with: ex.answer ?? ""), ex.tr)
                case .build:
                    add(ex.answer, ex.tr)
                case .type:
                    if let ro = ex.ro, let a = ex.answer { add(ro.replacingOccurrences(of: "___", with: a), ex.tr) }
                    else { add(ex.answer, ex.tr) }
                case .speak:
                    add(ex.ro, ex.tr)
                    add(ex.model, ex.modelTr)
                }
            }
        }
        dictCache = out
        return out
    }

    private static func containsWord(_ haystack: String, _ needle: String) -> Bool {
        guard !needle.isEmpty else { return false }
        let h = AnswerChecker.fold(haystack)
        if (" " + h + " ").contains(" " + needle + " ") { return true }
        // Hebrew glues short prefixes to words (ה, ו, ב, ל…): "בבית" contains "בית".
        guard containsHebrew(needle), !needle.contains(" ") else { return false }
        let prefixes: Set<Character> = ["ו", "ה", "ב", "כ", "ל", "מ", "ש"]
        return h.split(separator: " ").contains { w in
            w.count > needle.count && w.count - needle.count <= 2 && w.hasSuffix(needle)
                && w.dropLast(needle.count).allSatisfy { prefixes.contains($0) }
        }
    }

    struct LookupResult {
        /// Romanian query → its meanings.
        var meanings: [TutorExample] = []
        /// Hebrew / English query → how to say it in Romanian.
        var translations: [TutorExample] = []
        var examples: [TutorExample] = []
        var suggestion: TutorExample?
        var found: Bool { !meanings.isEmpty || !translations.isEmpty || !examples.isEmpty }
    }

    /// Searches the course content. Diacritics-insensitive.
    func lookup(_ query: String) -> LookupResult {
        var result = LookupResult()
        let q = AnswerChecker.fold(query)
        guard !q.isEmpty else { return result }
        let variants = TutorEngine.forms(query)
        let entries = dictionary()
        var usedRo = Set<String>()

        for e in entries where !e.isSentence && !e.roForms.isDisjoint(with: variants) {
            guard result.meanings.count < 3, usedRo.insert(AnswerChecker.fold(e.ro) + "|" + AnswerChecker.fold(e.meaning.en)).inserted else { continue }
            result.meanings.append(TutorExample(ro: e.ro, tr: t(e.meaning)))
        }
        for e in entries where !e.isSentence && !e.meaningForms.isDisjoint(with: variants) {
            guard result.translations.count < 3, usedRo.insert(AnswerChecker.fold(e.ro) + "|" + AnswerChecker.fold(e.meaning.en)).inserted else { continue }
            result.translations.append(TutorExample(ro: e.ro, tr: t(e.meaning)))
        }

        let shownRo = Set((result.meanings + result.translations).map { AnswerChecker.fold($0.ro) })
        let others = entries
            .filter { !shownRo.contains(AnswerChecker.fold($0.ro)) && AnswerChecker.tiles(for: $0.ro).count >= 2 }
            .sorted { ($0.ro.count, $0.ro) < ($1.ro.count, $1.ro) }
        func appendExamples(_ matches: (DictEntry) -> Bool) {
            var seen = Set<String>()
            for e in others where result.examples.count < 3 && matches(e) {
                if seen.insert(AnswerChecker.fold(e.ro)).inserted {
                    result.examples.append(TutorExample(ro: e.ro, tr: t(e.meaning)))
                }
            }
        }
        appendExamples { e in
            variants.contains { v in
                TutorEngine.containsWord(e.ro, v) || TutorEngine.containsWord(e.meaning.he, v) || TutorEngine.containsWord(e.meaning.en, v)
            }
        }
        // Inflected Romanian forms: "locuiesc" ↔ "locui".
        if result.examples.isEmpty, result.meanings.isEmpty, q.count >= 4, !TutorEngine.containsHebrew(q) {
            appendExamples { e in
                AnswerChecker.fold(e.ro).split(separator: " ").contains { w in
                    (w.count >= 4 && w.hasPrefix(q)) || (w.count >= 4 && q.hasPrefix(w))
                }
            }
        }

        if !result.found, q.count >= 3 {
            let limit = q.count >= 5 ? 2 : 1
            var best: (DictEntry, Int)?
            for e in entries where !e.isSentence {
                let d = (e.roForms.union(e.meaningForms)).map { AnswerChecker.editDistance($0, q) }.min() ?? Int.max
                if d <= limit, d < (best?.1 ?? Int.max) { best = (e, d) }
            }
            if let b = best { result.suggestion = TutorExample(ro: b.0.ro, tr: t(b.0.meaning)) }
        }
        return result
    }

    private func lookupMessages(_ query: String) -> ([TutorMessage], Bool) {
        let r = lookup(query)
        var msgs: [TutorMessage] = []
        if !r.meanings.isEmpty {
            msgs.append(tutor(t("מצאתי!", "Found it!"), examples: r.meanings, tone: .praise))
        }
        if !r.translations.isEmpty {
            msgs.append(tutor(t("ברומנית אומרים:", "In Romanian you say:"), examples: r.translations, tone: .praise))
        }
        if !r.examples.isEmpty {
            let text = (r.meanings.isEmpty && r.translations.isEmpty)
                ? t("אין לי ערך מילוני בדיוק למילה הזו, אבל הנה היא במשפטים מהקורס:", "I don't have an exact entry, but here it is in sentences from the course:")
                : t("ככה זה נראה במשפטים מהקורס:", "Here it is in sentences from the course:")
            msgs.append(tutor(text, examples: r.examples))
        }
        return (msgs, r.found)
    }

    private func dictionaryReply(_ query: String) {
        let r = lookup(query)
        let res = lookupMessages(query)
        var msgs = res.0
        if res.1 {
            lookupsFound += 1
            msgs.append(tutor(pick("dictMore", TutorPhrases.anotherWord)))
        } else {
            msgs.append(tutor(t("Hmm… לא מצאתי את \"\(query)\" בחומרי הקורס. כדאי לבדוק את האיות, או לנסות את צורת הבסיס של המילה. (את הסימנים ă, ș, ț אפשר גם לדלג — אני מסתדר בלעדיהם.)",
                                "Hmm… I couldn't find “\(query)” in the course material. Maybe check the spelling, or try the basic form of the word. (You can skip ă, ș, ț — I manage without them.)"),
                              tone: .nudge))
            if let s = r.suggestion {
                msgs.append(tutor(t("אולי התכוונתם לזה?", "Did you perhaps mean this?"), ro: s.ro, roTr: s.tr))
            }
        }
        say(msgs, replies: [finishReply])
    }

    // MARK: - End of round

    private func finishRound(lead: [TutorMessage]) {
        current = nil
        let finishedMode = mode
        phase = .finished
        var lines: [String] = []

        if finishedMode == .dictionary {
            lines.append(lookupsFound == 0
                ? t("בפעם הבאה שתיתקלו במילה לא מוכרת — אני כאן.", "Next time you bump into an unfamiliar word — I'm here.")
                : (lookupsFound == 1
                    ? t("בדקנו מילה אחת. סקרנות זה כוח-על!", "We looked up one word. Curiosity is a superpower!")
                    : t("בדקנו \(lookupsFound) מילים. סקרנות זה כוח-על!", "We looked up \(lookupsFound) words. Curiosity is a superpower!")))
        } else if graded == 0 {
            lines.append(topicCompleted
                ? t("עברנו על כל הנושא יחד.", "We went through the whole topic together.")
                : t("הפעם לא הספקנו לענות על שאלות — זה בסדר גמור, חוזרים מתי שרוצים.", "We didn't get to answer anything this time — totally fine, come back whenever you like."))
        } else if correctCount == graded {
            lines.append(t("סיבוב מושלם! \(correctCount) מתוך \(graded). Foarte bine!", "Perfect round! \(correctCount) out of \(graded). Foarte bine!"))
        } else if Double(correctCount) / Double(graded) >= 0.6 {
            lines.append(t("יפה מאוד! ענית נכון על \(correctCount) מתוך \(graded).", "Nicely done! You got \(correctCount) out of \(graded)."))
        } else if correctCount == 0 {
            lines.append(t("הפעם זה היה מאתגר — ובדיוק שם לומדים הכי הרבה.", "That was a tough one — which is exactly where the most learning happens."))
        } else {
            lines.append(t("ענית נכון על \(correctCount) מתוך \(graded) — וכל טעות היום היא משהו שיישאר איתך מחר.", "You got \(correctCount) out of \(graded) — and every slip today is something that'll stay with you tomorrow."))
        }
        if graded > 0, firstTryCount > 0, firstTryCount < correctCount {
            lines.append(t("\(firstTryCount) מהן כבר בניסיון הראשון.", "\(firstTryCount) of them on the first try."))
        }
        if skipped > 0 {
            lines.append(t("דילגנו על \(skipped) — נחזור אליהן בפעם אחרת.", "We skipped \(skipped) — we'll come back to them another time."))
        }
        var skillTitles: [String] = []
        for ex in revisit {
            let title = t(state.content.skill(ex.skill).title)
            if !skillTitles.contains(title) { skillTitles.append(title) }
        }
        if !skillTitles.isEmpty {
            lines.append(t("כדאי לחזור על: ", "Worth revisiting: ") + skillTitles.prefix(3).joined(separator: ", ") + ".")
        }

        let earned = graded > 0 || topicCompleted
        var stamp: String?
        if earned {
            let xp = 10 + correctCount
            state.addXP(xp)
            state.progress.tutorChats += 1
            state.save()
            let fresh = state.refreshAchievements()
            stamp = "+\(xp) XP"
            for a in fresh {
                lines.append(t("תג חדש: ", "New badge: ") + t(a.title))
            }
        }
        lines.append(pick("bye", TutorPhrases.closing))
        say(lead + [tutor(lines.joined(separator: "\n"), title: t("סיכום", "Summary"), tone: .summary, icon: Icons.summary, stamp: stamp)],
            replies: modeReplies())
    }

    // MARK: - Small helpers

    private func t(_ he: String, _ en: String) -> String { state.t(he, en) }
    private func t(_ text: LText) -> String { state.t(text) }

    /// Picks a phrase from the list, never the same one twice in a row.
    private func pick(_ key: String, _ list: [LText]) -> String {
        guard !list.isEmpty else { return "" }
        var i = Int(rng.next() % UInt64(list.count))
        if list.count > 1, i == lastPhrase[key] { i = (i + 1) % list.count }
        lastPhrase[key] = i
        return t(list[i])
    }

    /// Removes bracketed notes such as "(a locui)".
    static func stripNotes(_ s: String) -> String {
        s.replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// The opening words of a model answer, as a sentence frame: "Sunt din…".
    static func frame(of model: String) -> String? {
        let firstSentence = model.split(whereSeparator: { ".!?".contains($0) }).first.map(String.init) ?? model
        let words = firstSentence.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return nil }
        let n = words.count <= 2 ? 1 : min(3, max(1, words.count / 2))
        return words.prefix(n).joined(separator: " ") + "…"
    }
}

// MARK: - Phrases

/// Varied tutor lines, so praise and encouragement don't sound canned.
enum TutorPhrases {
    static let praise: [LText] = [
        LText(he: "Bravo! בדיוק ככה.", en: "Bravo! Exactly right."),
        LText(he: "Foarte bine! עבודה יפה.", en: "Foarte bine! Very good."),
        LText(he: "Perfect! ככה בדיוק אומרים את זה.", en: "Perfect! That's exactly how you say it."),
        LText(he: "Super! רואים שזה כבר יושב.", en: "Super! It's really sinking in."),
        LText(he: "Excelent! יפה מאוד.", en: "Excelent! Beautifully done."),
        LText(he: "יש! בול.", en: "Yes! Spot on."),
    ]
    static let praiseInterview: [LText] = [
        LText(he: "Foarte bine! ככה בדיוק עונים בקונסוליה.", en: "Foarte bine! That's exactly how you answer at the consulate."),
        LText(he: "Bravo! תשובה ברורה ומלאה — הפקיד מהנהן בסיפוק.", en: "Bravo! Clear and complete — the officer nods, satisfied."),
        LText(he: "Excelent! זה נשמע ממש טבעי.", en: "Excelent! That sounds really natural."),
        LText(he: "Perfect! ענית בדיוק על מה ששאלו.", en: "Perfect! You answered exactly what was asked."),
    ]
    static let praiseAfterRetry: [LText] = [
        LText(he: "הנה! ידעתי שזה יגיע.", en: "There it is! I knew you'd get it."),
        LText(he: "Bravo! ככה לומדים — מנסים שוב ומצליחים.", en: "Bravo! That's how learning works — try again and nail it."),
        LText(he: "יפה! הרמז עזר, וכל השאר — שלכם.", en: "Nice! The hint helped, the rest was all you."),
        LText(he: "Foarte bine! לא ויתרתם, וזה השתלם.", en: "Foarte bine! You didn't give up, and it paid off."),
    ]
    static let nudgeLead: [LText] = [
        LText(he: "כמעט! Hai să încercăm din nou.", en: "Close! Hai să încercăm din nou — let's try again."),
        LText(he: "לא נורא, טעויות הן חלק מהעניין.", en: "No worries, mistakes are part of the deal."),
        LText(he: "Hmm, לא בדיוק. בואו נחשוב על זה רגע.", en: "Hmm, not quite. Let's think about it for a second."),
        LText(he: "קרוב! עוד ניסיון אחד.", en: "Close! One more go."),
    ]
    static let tryAgain: [LText] = [
        LText(he: "נסו שוב.", en: "Try again."),
        LText(he: "עוד ניסיון?", en: "Another try?"),
        LText(he: "קדימה, אתם יכולים.", en: "Go on, you've got this."),
    ]
    static let secondMiss: [LText] = [
        LText(he: "זה מבלבל, אני יודע. בואו נראה יחד.", en: "It's a tricky one, I know. Let's look at it together."),
        LText(he: "לא נורא בכלל — בשביל זה אנחנו מתאמנים.", en: "No big deal — that's what practice is for."),
        LText(he: "Hai să vedem — בואו נראה את התשובה.", en: "Hai să vedem — let's see the answer."),
    ]
    static let dontKnow: [LText] = [
        LText(he: "אין בעיה — בשביל זה אני כאן.", en: "No problem — that's what I'm here for."),
        LText(he: "בכיף, בואו נלמד את זה עכשיו.", en: "Sure, let's learn it right now."),
        LText(he: "לגמרי בסדר לא לדעת. הנה:", en: "Totally fine not to know. Here:"),
    ]
    static let whyLead: [LText] = [
        LText(he: "למה? ", en: "Why? "),
        LText(he: "הטריק כאן: ", en: "The trick here: "),
        LText(he: "ההיגיון: ", en: "Here's the logic: "),
        LText(he: "שווה לזכור: ", en: "Worth remembering: "),
    ]
    static let tipLead: [LText] = [
        LText(he: "טיפ לראיון: ", en: "Interview tip: "),
        LText(he: "שווה לדעת: ", en: "Good to know: "),
    ]
    static let skip: [LText] = [
        LText(he: "בסדר, מדלגים — נתפוס את זה בפעם אחרת.", en: "Okay, skipping — we'll catch it another time."),
        LText(he: "אין בעיה, ממשיכים הלאה.", en: "No problem, moving on."),
    ]
    static let nextInterviewQuestion: [LText] = [
        LText(he: "Următoarea întrebare (השאלה הבאה):", en: "Următoarea întrebare (next question):"),
        LText(he: "ממשיכים:", en: "Moving on:"),
        LText(he: "Bine. ועכשיו:", en: "Bine. And now:"),
    ]
    static let copied: [LText] = [
        LText(he: "Perfect! עכשיו זה שלכם.", en: "Perfect! Now it's yours."),
        LText(he: "Bravo! כתבתם את זה בעצמכם — זה כבר נדבק.", en: "Bravo! You wrote it yourself — it's sticking already."),
    ]
    static let onward: [LText] = [
        LText(he: "ממשיכים לכרטיס הבא.", en: "On to the next card."),
        LText(he: "Hai mai departe!", en: "Hai mai departe! (let's keep going)"),
    ]
    static let anotherExample: [LText] = [
        LText(he: "הנה עוד אחת:", en: "Here's another one:"),
        LText(he: "עוד דוגמה מהקורס:", en: "Another example from the course:"),
        LText(he: "ומה דעתכם על זו?", en: "And how about this one?"),
    ]
    static let anotherWord: [LText] = [
        LText(he: "רוצים לבדוק עוד מילה?", en: "Want to look up another word?"),
        LText(he: "עוד מילה? אני כאן.", en: "Another word? I'm here."),
    ]
    static let closing: [LText] = [
        LText(he: "מה עכשיו? Pa pa, או עוד סיבוב?", en: "What next? Pa pa, or another round?"),
        LText(he: "מה נעשה עכשיו?", en: "What shall we do now?"),
        LText(he: "רוצים עוד סיבוב?", en: "Fancy another round?"),
    ]
}

// MARK: - Deterministic RNG

/// SplitMix64: seeded so tutor conversations are reproducible in tests.
struct TutorRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
