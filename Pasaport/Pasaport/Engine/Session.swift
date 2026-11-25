import Foundation
import Observation

// MARK: - Session kinds

enum SessionKind: Hashable {
    case lesson(id: String)
    case practice
    case mock
    /// A skip-ahead test: passing it marks every lesson of these units as known, without studying them.
    case skip(unitIds: [String])
}

struct SessionPlan: Identifiable, Hashable {
    var id = UUID()
    var kind: SessionKind
    var title: LText
    var exercises: [Exercise]
}

struct SessionSummary: Hashable {
    var kind: SessionKind
    var title: LText
    var xp: Int
    var accuracy: Double
    var seconds: Double
    var total: Int
    var correctFirstTry: Int
    var maxCombo: Int
    var isPerfect: Bool
    var mistakes: [Exercise]
    var newAchievements: [Achievement]
    /// Unit whose stamp was earned by this very session.
    var stampUnit: CourseUnit?
    var streak: Int
    var leveledUp: Bool
    /// Skip-ahead tests only: whether the test was passed, and the units it marked as known.
    var skipPassed: Bool? = nil
    var skippedUnits: [CourseUnit] = []
}

// MARK: - Running session

/// Drives one run through a list of exercises: order, re-asking mistakes, scoring.
@Observable
final class LessonSession {
    let plan: SessionPlan
    private(set) var queue: [Exercise]
    private(set) var index = 0
    private(set) var correctFirstTry = 0
    private(set) var combo = 0
    private(set) var maxCombo = 0
    private(set) var mistakes: [Exercise] = []
    private(set) var hintsUsed = 0

    @ObservationIgnored private var asked: [String: Int] = [:]
    @ObservationIgnored private var requeued: Set<String> = []
    @ObservationIgnored private var finished: SessionSummary?
    @ObservationIgnored private let startedAt = Date()
    @ObservationIgnored private var exerciseStart = Date()
    @ObservationIgnored private let state: AppState
    /// The current exercise has been answered but the learner has not moved on yet.
    @ObservationIgnored private var answeredCurrent = false
    /// Time spent in this lesson before it was left and reopened.
    @ObservationIgnored private var secondsBefore: Double = 0
    let total: Int
    /// Set when the session picked up a lesson that was left in the middle: the question it continues from (1-based).
    private(set) var resumedAtQuestion: Int?

    /// A roadmap lesson reopens where it was left (`resume`); every other kind of session starts fresh.
    init(plan: SessionPlan, state: AppState, resume: Bool = true) {
        self.plan = plan
        self.state = state
        self.queue = plan.exercises
        self.total = plan.exercises.count
        if resume, case .lesson(let id) = plan.kind, let saved = state.bookmark(forLesson: id) {
            restore(saved)
        }
    }

    // MARK: Leaving and coming back

    /// The place to come back to. Nil for sessions that are not roadmap lessons, and before anything was answered.
    var bookmark: LessonBookmark? {
        guard case .lesson(let id) = plan.kind, finished == nil else { return nil }
        let position = index + (answeredCurrent ? 1 : 0)
        guard position > 0 || !asked.isEmpty else { return nil }
        return LessonBookmark(
            lessonId: id, queue: queue.map(\.id), index: position,
            correctFirstTry: correctFirstTry, combo: combo, maxCombo: maxCombo,
            mistakes: mistakes.map(\.id), hintsUsed: hintsUsed, asked: asked, requeued: requeued.sorted(),
            seconds: secondsBefore + Date().timeIntervalSince(startedAt), savedAt: Date())
    }

    /// Writes the current place to the learner's progress. Called after every answer, so the place
    /// survives leaving the lesson and also the app being closed.
    private func savePlace() {
        guard case .lesson(let id) = plan.kind, finished == nil else { return }
        state.setBookmark(bookmark, forLesson: id)
    }

    /// Picks the lesson up from a saved place. Ignored when the lesson's content changed since
    /// (an exercise is gone) — then the lesson simply starts from the beginning.
    private func restore(_ saved: LessonBookmark) {
        let byId = Dictionary(plan.exercises.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let restored = saved.queue.compactMap { byId[$0] }
        guard restored.count == saved.queue.count, restored.count >= plan.exercises.count,
              saved.index >= 0, saved.index <= restored.count else { return }
        queue = restored
        index = saved.index
        correctFirstTry = min(saved.correctFirstTry, total)
        combo = saved.combo
        maxCombo = saved.maxCombo
        mistakes = saved.mistakes.compactMap { byId[$0] }
        hintsUsed = saved.hintsUsed
        asked = saved.asked
        requeued = Set(saved.requeued)
        secondsBefore = saved.seconds
        if saved.index < restored.count { resumedAtQuestion = saved.index + 1 }
    }

    /// Share of first-try correct answers needed to pass a skip-ahead test.
    static let skipPassMark = 0.8

    /// A skip-ahead test is a real test: no hints, no second chances, and mistakes are not asked again.
    var isTest: Bool {
        if case .skip = plan.kind { return true }
        return false
    }

    var current: Exercise? { index < queue.count ? queue[index] : nil }
    var isFinished: Bool { index >= queue.count }
    /// True when the current exercise is a second chance for an earlier mistake.
    var isRetry: Bool { current.map { (asked[$0.id] ?? 0) > 0 } ?? false }

    /// 0...1 for the progress bar: answered slots over all slots (re-asks extend the bar smoothly).
    var fraction: Double { queue.isEmpty ? 1 : Double(index) / Double(queue.count) }

    func markExerciseStart() { exerciseStart = Date() }
    func usedHint() { hintsUsed += 1 }

    /// Records the answer for the current exercise. Wrong answers come back once more later in the session.
    func submit(correct: Bool, given: String = "") {
        guard let ex = current else { return }
        let firstTry = (asked[ex.id] ?? 0) == 0
        let seconds = Date().timeIntervalSince(exerciseStart)
        state.record(exercise: ex, correct: correct, seconds: seconds, given: given, firstTry: firstTry)
        asked[ex.id, default: 0] += 1
        if correct {
            if firstTry { correctFirstTry += 1 }
            combo += 1
            maxCombo = max(maxCombo, combo)
        } else {
            combo = 0
            if firstTry { mistakes.append(ex) }
            // A missed exercise comes back once at the end of the session (not in a test).
            if !isTest, requeued.insert(ex.id).inserted { queue.append(ex) }
        }
        answeredCurrent = true
        savePlace()
    }

    /// Records a first miss when the learner immediately gets a second chance (with a hint) on the same exercise.
    /// The exercise stays current; the following `submit` counts as a retry.
    func noteMissBeforeRetry(given: String = "") {
        guard let ex = current, (asked[ex.id] ?? 0) == 0 else { return }
        let seconds = Date().timeIntervalSince(exerciseStart)
        state.record(exercise: ex, correct: false, seconds: seconds, given: given, firstTry: true)
        asked[ex.id, default: 0] += 1
        combo = 0
        mistakes.append(ex)
        exerciseStart = Date()
        savePlace()
    }

    func advance() {
        if index < queue.count { index += 1 }
        answeredCurrent = false
        exerciseStart = Date()
        savePlace()
    }

    var accuracy: Double { total == 0 ? 1 : Double(correctFirstTry) / Double(total) }

    /// Ends the session: awards XP, marks the lesson, returns everything the summary screen shows.
    func finish() -> SessionSummary {
        // XP and completion are awarded exactly once, however often this is called.
        if let finished { return finished }
        let levelBefore = state.progress.level
        let perfect = mistakes.isEmpty && total > 0
        var xp = 10 + correctFirstTry
        if perfect { xp += 5 }
        if maxCombo >= 5 { xp += 3 }
        if case .mock = plan.kind { xp += 10 }

        var stampUnit: CourseUnit?
        var fresh: [Achievement] = []
        var skipPassed: Bool?
        var skippedUnits: [CourseUnit] = []
        switch plan.kind {
        case .skip(let unitIds):
            let passed = total > 0 && accuracy >= LessonSession.skipPassMark
            skipPassed = passed
            if passed {
                let all = state.content.course.allUnits
                let units = unitIds.compactMap { id in all.first { $0.id == id } }.filter { !state.isUnitDone($0) }
                state.markKnown(lessonIds: units.flatMap(\.lessons).map(\.id), accuracy: accuracy)
                skippedUnits = units
                stampUnit = units.last
                xp += 5 * units.count
            }
            state.addXP(xp)
            fresh = state.refreshAchievements()
        case .lesson(let id):
            let unit = state.content.unitOfLesson[id]
            let unitWasDone = unit.map { state.isUnitDone($0) } ?? false
            state.addXP(xp)
            fresh = state.completeLesson(id, accuracy: accuracy)
            if let unit, !unitWasDone, state.isUnitDone(unit) { stampUnit = unit }
        case .practice:
            state.addXP(xp)
            fresh = state.refreshAchievements()
        case .mock:
            state.progress.mockInterviews += 1
            state.addXP(xp)
            fresh = state.refreshAchievements()
        }

        let summary = SessionSummary(
            kind: plan.kind, title: plan.title, xp: xp, accuracy: accuracy,
            seconds: secondsBefore + Date().timeIntervalSince(startedAt), total: total,
            correctFirstTry: correctFirstTry, maxCombo: maxCombo, isPerfect: perfect,
            mistakes: mistakes, newAchievements: fresh, stampUnit: stampUnit,
            streak: state.progress.streak(), leveledUp: state.progress.level > levelBefore,
            skipPassed: skipPassed, skippedUnits: skippedUnits)
        finished = summary
        return summary
    }
}

// MARK: - Building sessions

enum SessionBuilder {

    static func lesson(_ lesson: Lesson) -> SessionPlan {
        SessionPlan(kind: .lesson(id: lesson.id), title: lesson.title, exercises: lesson.exercises)
    }

    /// Pool the learner is allowed to be quizzed on: finished lessons, or the first lessons when nothing is finished yet.
    /// A skip-ahead test over the given units: questions drawn evenly from every lesson, so passing
    /// it really shows the material is known. One unit gives 10 questions; several give up to 18.
    static func skipTest(units: [CourseUnit], state: AppState) -> SessionPlan {
        let lessons = units.flatMap(\.lessons)
        let count = min(max(10, units.count * 4), 18)
        // Round-robin over the lessons, each lesson's exercises in random order.
        var piles = lessons.map { $0.exercises.shuffled() }.filter { !$0.isEmpty }
        piles.shuffle()
        var picked: [Exercise] = []
        var seen: Set<String> = []
        while picked.count < count, !piles.isEmpty {
            for i in piles.indices.reversed() {
                guard picked.count < count else { break }
                let ex = piles[i].removeLast()
                if seen.insert(ex.id).inserted { picked.append(ex) }
                if piles[i].isEmpty { piles.remove(at: i) }
            }
        }
        let title: LText
        if units.count == 1, let unit = units.first {
            title = LText(he: "מבחן דילוג: \(unit.title.he)", en: "Skip test: \(unit.title.en)")
        } else {
            title = LText(he: "מבחן קפיצה: \(units.count) תחנות", en: "Jump test: \(units.count) stops")
        }
        return SessionPlan(kind: .skip(unitIds: units.map(\.id)), title: title, exercises: spread(picked.shuffled()))
    }

    /// The units a learner must already know to jump straight to `unit`: every unfinished unit
    /// before it in its section. Empty when the unit is already open.
    static func unitsBlocking(_ unit: CourseUnit, state: AppState) -> [CourseUnit] {
        guard let section = state.content.sectionOfUnit[unit.id] else { return [] }
        var out: [CourseUnit] = []
        for u in section.units {
            if u.id == unit.id { break }
            if !state.isUnitDone(u) { out.append(u) }
        }
        return out
    }

    static func knownPool(state: AppState) -> [Exercise] {
        let done = state.content.orderedLessons.filter { state.isLessonDone($0.id) }
        if !done.isEmpty { return done.flatMap(\.exercises) }
        return state.content.orderedLessons.prefix(2).flatMap(\.exercises)
    }

    /// How urgently an exercise needs review. Higher = sooner.
    static func urgency(_ ex: Exercise, state: AppState, now: Date) -> Double {
        guard let item = state.progress.items[ex.id] else { return 1.0 }
        var score = Double(item.wrong) * 2.0 + Double(5 - item.box) * 0.6
        if item.due <= now { score += 2.0 }
        let skillStat = state.progress.skills[ex.skill]
        if let s = skillStat, s.attempts >= 3 { score += (1 - Insights.recentAccuracy(s)) * 3 }
        return score
    }

    /// Mistakes and overdue items first; never the same exercise twice.
    static func weakSpots(state: AppState, count: Int = 12, now: Date = Date()) -> SessionPlan {
        let pool = knownPool(state: state)
        let ranked = pool.shuffled().sorted { urgency($0, state: state, now: now) > urgency($1, state: state, now: now) }
        let picked = spread(Array(ranked.prefix(count)))
        return SessionPlan(kind: .practice, title: LText(he: "חיזוק נקודות חלשות", en: "Fix my weak spots"), exercises: picked)
    }

    /// Endless mixed practice: mostly things due for review, plus a few fresh ones.
    static func mixed(state: AppState, count: Int = 12, now: Date = Date()) -> SessionPlan {
        let pool = knownPool(state: state).shuffled()
        let ranked = pool.sorted { urgency($0, state: state, now: now) > urgency($1, state: state, now: now) }
        let urgent = Array(ranked.prefix(count / 2))
        let rest = pool.filter { ex in !urgent.contains { $0.id == ex.id } }.prefix(count - urgent.count)
        return SessionPlan(kind: .practice, title: LText(he: "תרגול חופשי", en: "Mixed practice"), exercises: spread(urgent + rest))
    }

    static func area(_ area: SkillArea, state: AppState, count: Int = 12, now: Date = Date()) -> SessionPlan {
        let pool = state.content.exercises(inArea: area).shuffled()
        let ranked = pool.sorted { urgency($0, state: state, now: now) > urgency($1, state: state, now: now) }
        return SessionPlan(kind: .practice, title: area.title, exercises: spread(Array(ranked.prefix(count))))
    }

    static func skill(_ skill: Skill, state: AppState, count: Int = 12, now: Date = Date()) -> SessionPlan {
        let pool = state.content.exercises(withSkill: skill.id).shuffled()
        let ranked = pool.sorted { urgency($0, state: state, now: now) > urgency($1, state: state, now: now) }
        return SessionPlan(kind: .practice, title: skill.title, exercises: spread(Array(ranked.prefix(count))))
    }

    /// Re-run of specific exercises (e.g. the mistakes of the session that just ended).
    static func review(_ exercises: [Exercise]) -> SessionPlan {
        var seen = Set<String>()
        let unique = exercises.filter { seen.insert($0.id).inserted }
        return SessionPlan(kind: .practice, title: LText(he: "חזרה על טעויות", en: "Review mistakes"), exercises: unique)
    }

    /// Listening drill: real listen exercises plus sentences from other exercises turned into dictation / comprehension.
    static func listening(state: AppState, count: Int = 10) -> SessionPlan {
        var out: [Exercise] = []
        for ex in knownPool(state: state).shuffled() {
            if ex.type == .listen {
                out.append(ex)
            } else if let derived = listenVersion(of: ex) {
                out.append(derived)
            }
            if out.count >= count { break }
        }
        return SessionPlan(kind: .practice, title: LText(he: "הבנת הנשמע", en: "Listening"), exercises: out)
    }

    /// Dictation version of a build / cloze exercise: hear the full sentence and type it.
    static func listenVersion(of ex: Exercise) -> Exercise? {
        var sentence: String?
        switch ex.type {
        case .build: sentence = ex.answer
        case .cloze:
            if let ro = ex.ro, let a = ex.answer { sentence = ro.replacingOccurrences(of: "___", with: a) }
        default: sentence = nil
        }
        guard let s = sentence, AnswerChecker.tiles(for: s).count <= 6 else { return nil }
        var d = Exercise(id: ex.id + "#listen", type: .listen, skill: ex.skill)
        d.ro = s
        d.answer = s
        d.tr = ex.tr
        d.explain = ex.tr
        return d
    }

    /// Mock interview: open personal questions followed by Romania knowledge questions.
    static func mockInterview(state: AppState, personal: Int = 6, civics: Int = 6) -> SessionPlan {
        let all = Array(state.content.exerciseIndex.values)
        let open = all.filter { $0.type == .speak }.shuffled().prefix(personal)
        let facts = all.filter { state.content.area(ofSkill: $0.skill) == .civics && $0.type != .speak && $0.type != .match }
            .shuffled().prefix(civics)
        return SessionPlan(kind: .mock, title: LText(he: "סימולציית ראיון", en: "Mock interview"), exercises: Array(open) + Array(facts))
    }

    /// Reorders so the same skill does not appear back to back when avoidable.
    static func spread(_ list: [Exercise]) -> [Exercise] {
        var remaining = list
        var out: [Exercise] = []
        while !remaining.isEmpty {
            let lastSkill = out.last?.skill
            let i = remaining.firstIndex { $0.skill != lastSkill } ?? 0
            out.append(remaining.remove(at: i))
        }
        return out
    }
}
