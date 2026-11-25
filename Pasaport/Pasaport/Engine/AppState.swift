import Foundation
import Observation

/// Single source of truth for learner progress. Persists to a JSON file after every change.
@Observable
final class AppState {
    var progress: Progress
    let content: ContentStore
    /// Reports the teacher imported from students (latest per student id).
    var reports: [StudentReport]

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private let reportsURL: URL?
    /// True while saved progress exists but could not be read (e.g. the device is still locked after a reboot).
    /// Nothing is written in that state, so the real file can never be overwritten by an empty one.
    @ObservationIgnored private(set) var persistenceBlocked = false
    @ObservationIgnored private var reportsBlocked = false

    var lang: AppLang { progress.profile.lang }
    var profile: Profile {
        get { progress.profile }
        set { progress.profile = newValue; save() }
    }

    /// - Parameter persist: pass `false` for previews / snapshot rendering (nothing is read or written).
    init(content: ContentStore = .shared, persist: Bool = true, progress seed: Progress? = nil) {
        self.content = content
        if persist {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                .appendingPathComponent("Pasaport", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            fileURL = dir.appendingPathComponent("progress.json")
            reportsURL = dir.appendingPathComponent("reports.json")
        } else {
            fileURL = nil
            reportsURL = nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var fresh = Progress()
        // First launch: follow the device language.
        let preferred = Locale.preferredLanguages.first ?? "en"
        fresh.profile.lang = (preferred.hasPrefix("he") || preferred.hasPrefix("iw")) ? .he : .en
        if let seed {
            progress = seed
        } else if let url = fileURL {
            switch AppState.loadProgress(from: url, decoder: decoder) {
            case .loaded(let p): progress = p
            case .missing: progress = fresh
            case .unreadable:
                progress = fresh
                persistenceBlocked = true
            }
        } else {
            progress = fresh
        }
        reports = []
        if let url = reportsURL {
            do {
                let data = try Data(contentsOf: url)
                if let r = try? decoder.decode([StudentReport].self, from: data) {
                    reports = r
                } else {
                    // Keep the undecodable file instead of overwriting it on the next import.
                    let aside = url.deletingLastPathComponent().appendingPathComponent("reports.unreadable-\(Int(Date().timeIntervalSince1970)).json")
                    try? FileManager.default.moveItem(at: url, to: aside)
                }
            } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
                // No reports yet.
            } catch {
                reportsBlocked = true
            }
        }
        seedWordsSeenIfNeeded()
    }

    /// Tries again to read saved progress after a blocked start (call when the app becomes active).
    func retryLoadIfNeeded() {
        guard persistenceBlocked || reportsBlocked else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if persistenceBlocked, let url = fileURL {
            switch AppState.loadProgress(from: url, decoder: decoder) {
            case .loaded(let p):
                progress = p
                persistenceBlocked = false
            case .missing:
                persistenceBlocked = false
            case .unreadable:
                break
            }
        }
        if reportsBlocked, let url = reportsURL, let data = try? Data(contentsOf: url) {
            if let r = try? decoder.decode([StudentReport].self, from: data) { reports = r }
            reportsBlocked = false
        }
    }

    private enum LoadResult {
        case loaded(Progress)
        /// No saved file: a genuine first launch.
        case missing
        /// A file exists but cannot be read right now.
        case unreadable
    }

    /// Loads saved progress. A learner's history must never be lost silently: a good file is copied to a
    /// backup; a file that cannot be decoded is kept aside and the backup is used; a file that cannot even be
    /// read (I/O error, data protection while locked) blocks saving until it can.
    private static func loadProgress(from url: URL, decoder: JSONDecoder) -> LoadResult {
        let fm = FileManager.default
        let backup = url.deletingLastPathComponent().appendingPathComponent("progress.backup.json")
        var mainMissing = false
        do {
            let data = try Data(contentsOf: url)
            if let p = try? decoder.decode(Progress.self, from: data) {
                // Only refresh the backup from a file that holds real history.
                if p.profile.onboarded || p.xp > 0 { try? data.write(to: backup, options: .atomic) }
                return .loaded(p)
            }
            // Undecodable: keep it for recovery instead of letting the next save overwrite it.
            let aside = url.deletingLastPathComponent().appendingPathComponent("progress.unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? fm.moveItem(at: url, to: aside)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            mainMissing = true
        } catch {
            return .unreadable
        }
        do {
            let data = try Data(contentsOf: backup)
            if let p = try? decoder.decode(Progress.self, from: data) { return .loaded(p) }
            return .missing
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return .missing
        } catch {
            return mainMissing ? .unreadable : .missing
        }
    }

    func save() {
        guard !persistenceBlocked else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let url = fileURL, let data = try? encoder.encode(progress) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func saveReports() {
        guard !reportsBlocked else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let url = reportsURL, let data = try? encoder.encode(reports) {
            try? data.write(to: url, options: .atomic)
        }
    }

    // MARK: Recording answers

    /// Records one graded answer. `firstTry` is false when the exercise is a re-ask inside the same session.
    func record(exercise ex: Exercise, correct: Bool, seconds: Double, given: String = "", firstTry: Bool = true, now: Date = Date()) {
        // Item (spaced repetition)
        var item = progress.items[ex.id] ?? ItemStat()
        item.box = min(max(item.box, 0), 5)
        item.seen += 1
        if correct {
            item.correct += 1
            if firstTry { item.box = min(item.box + 1, 5) }
        } else {
            item.box = max(item.box - 2, 0)
        }
        item.lastSeen = now
        let intervalsDays: [Double] = [0, 1, 2, 4, 9, 21]
        let wait = correct ? intervalsDays[item.box] * 86_400 : 600
        item.due = now.addingTimeInterval(wait)
        progress.items[ex.id] = item

        // Only first tries feed skill accuracy, so re-asks do not inflate it.
        if firstTry {
            var skill = progress.skills[ex.skill] ?? SkillStat()
            skill.record(correct: correct, seconds: seconds)
            progress.skills[ex.skill] = skill

            let m = ex.type.modality.rawValue
            var mod = progress.modalities[m] ?? SkillStat()
            mod.record(correct: correct, seconds: seconds)
            progress.modalities[m] = mod
        }

        var day = progress.days[DayKey.key(now)] ?? DayLog()
        day.attempts += 1
        if correct { day.correct += 1 }
        day.seconds += min(max(seconds, 0), 120)
        progress.days[DayKey.key(now)] = day

        if !correct {
            progress.mistakes.append(MistakeEntry(exerciseId: ex.id, given: given, date: now))
            if progress.mistakes.count > 300 { progress.mistakes.removeFirst(progress.mistakes.count - 300) }
        }
        progress.wordsSeen.formUnion(words(of: ex))
        save()
    }

    // MARK: Words met

    /// Dictionary forms of every Romanian word an exercise shows.
    func words(of ex: Exercise) -> Set<String> {
        var out = Set<String>()
        for sentence in ex.readableSentences {
            out.formUnion(content.glosses.bases(in: sentence.text, fill: sentence.fill))
        }
        for pair in ex.pairs ?? [] { out.formUnion(content.glosses.bases(in: pair.ro)) }
        return out
    }

    /// True until the learner has answered a question containing this word.
    func isNewWord(_ note: WordNote) -> Bool {
        !progress.wordsSeen.contains(GlossStore.norm(note.b))
    }

    /// A learner who studied before word notes existed has met the words of the lessons already finished.
    func seedWordsSeenIfNeeded() {
        guard progress.wordsSeen.isEmpty, !content.glosses.isEmpty else { return }
        var seen = Set<String>()
        for lesson in content.orderedLessons where isLessonDone(lesson.id) {
            for ex in lesson.exercises { seen.formUnion(words(of: ex)) }
        }
        guard !seen.isEmpty else { return }
        progress.wordsSeen = seen
        save()
    }

    // MARK: "This meaning is wrong"

    func isNoteFlagged(_ source: String) -> Bool { progress.noteFlags.contains(source) }

    /// Marks (or, on a second tap, unmarks) a word note as wrong.
    func flagNote(_ source: String) {
        if let i = progress.noteFlags.firstIndex(of: source) {
            progress.noteFlags.remove(at: i)
        } else {
            progress.noteFlags.append(source)
            if progress.noteFlags.count > 200 { progress.noteFlags.removeFirst(progress.noteFlags.count - 200) }
        }
        save()
    }

    func addXP(_ amount: Int, now: Date = Date()) {
        guard amount > 0 else { return }
        progress.xp += amount
        var day = progress.days[DayKey.key(now)] ?? DayLog()
        day.xp += amount
        progress.days[DayKey.key(now)] = day
        save()
    }

    // MARK: Lessons left in the middle

    /// A saved place older than this is forgotten: after two weeks it is kinder to start the lesson fresh.
    static let bookmarkLifetime: TimeInterval = 14 * 24 * 3600

    /// Where the lesson was left, if it was left in the middle recently.
    func bookmark(forLesson lessonId: String, now: Date = Date()) -> LessonBookmark? {
        guard let b = progress.bookmarks[lessonId], now.timeIntervalSince(b.savedAt) < AppState.bookmarkLifetime else { return nil }
        return b
    }

    /// Saves (or, with nil, forgets) the place in a lesson.
    func setBookmark(_ bookmark: LessonBookmark?, forLesson lessonId: String) {
        guard progress.bookmarks[lessonId] != bookmark else { return }
        progress.bookmarks[lessonId] = bookmark
        save()
    }

    /// "Question 5 of 12" for a lesson that was left in the middle; nil when there is no saved place.
    func resumePoint(forLesson lessonId: String) -> (question: Int, of: Int)? {
        guard let b = bookmark(forLesson: lessonId), b.index < b.queue.count else { return nil }
        return (b.index + 1, b.queue.count)
    }

    /// Call when a roadmap lesson is finished. Returns achievements unlocked by it.
    @discardableResult
    func completeLesson(_ lessonId: String, accuracy: Double, now: Date = Date()) -> [Achievement] {
        progress.bookmarks[lessonId] = nil
        var r = progress.lessons[lessonId] ?? LessonResult()
        r.completions += 1
        r.bestAccuracy = max(r.bestAccuracy, accuracy)
        r.lastAccuracy = accuracy
        r.lastDate = now
        progress.lessons[lessonId] = r
        var day = progress.days[DayKey.key(now)] ?? DayLog()
        day.lessons += 1
        progress.days[DayKey.key(now)] = day
        save()
        return refreshAchievements(now: now)
    }

    /// Marks lessons as known after a passed skip-ahead test. Lessons already done are left alone, and
    /// nothing is added to today's lesson count: skipped lessons were not studied today.
    func markKnown(lessonIds: [String], accuracy: Double, now: Date = Date()) {
        for id in lessonIds where !isLessonDone(id) {
            var r = progress.lessons[id] ?? LessonResult()
            r.completions = 1
            r.bestAccuracy = max(r.bestAccuracy, accuracy)
            r.lastAccuracy = accuracy
            r.lastDate = now
            progress.lessons[id] = r
        }
        save()
    }

    // MARK: Roadmap state

    func isLessonDone(_ id: String) -> Bool { (progress.lessons[id]?.completions ?? 0) > 0 }
    func stars(_ lessonId: String) -> Int { progress.lessons[lessonId]?.stars ?? 0 }

    func isUnitDone(_ unit: CourseUnit) -> Bool { !unit.lessons.isEmpty && unit.lessons.allSatisfy { isLessonDone($0.id) } }
    func unitProgress(_ unit: CourseUnit) -> Double {
        guard !unit.lessons.isEmpty else { return 0 }
        return Double(unit.lessons.filter { isLessonDone($0.id) }.count) / Double(unit.lessons.count)
    }

    func sectionProgress(_ section: CourseSection) -> Double {
        let lessons = section.units.flatMap(\.lessons)
        guard !lessons.isEmpty else { return 0 }
        return Double(lessons.filter { isLessonDone($0.id) }.count) / Double(lessons.count)
    }

    /// A lesson is unlocked when everything before it in its section is done (or `unlockAll` is on).
    func isLessonUnlocked(_ lessonId: String) -> Bool {
        if progress.profile.unlockAll { return true }
        guard let unit = content.unitOfLesson[lessonId], let section = content.sectionOfUnit[unit.id] else { return true }
        for l in section.units.flatMap(\.lessons) {
            if l.id == lessonId { return true }
            if !isLessonDone(l.id) { return false }
        }
        return true
    }

    func isUnitUnlocked(_ unit: CourseUnit) -> Bool {
        guard let first = unit.lessons.first else { return true }
        return isLessonUnlocked(first.id)
    }

    /// First lesson of the unit that is not done yet (or the last one when all are done).
    func nextLesson(in unit: CourseUnit) -> Lesson? {
        unit.lessons.first { !isLessonDone($0.id) } ?? unit.lessons.last
    }

    /// The lesson the "Continue" button should open: first not-done lesson in roadmap order.
    var continueLesson: Lesson? {
        content.orderedLessons.first { !isLessonDone($0.id) && isLessonUnlocked($0.id) }
            ?? content.orderedLessons.first { !isLessonDone($0.id) }
    }

    var lessonsDone: Int { content.orderedLessons.filter { isLessonDone($0.id) }.count }

    /// Share of the roadmap completed, 0...1.
    var courseProgress: Double {
        content.totalLessons == 0 ? 0 : Double(lessonsDone) / Double(content.totalLessons)
    }

    var stampsEarned: [CourseUnit] { content.course.allUnits.filter { isUnitDone($0) } }

    // MARK: Teacher reports

    /// Imports a report code. Returns the stored report, or nil when the code is invalid.
    @discardableResult
    func importReport(code: String) -> StudentReport? {
        guard let report = StudentReport.decode(code) else { return nil }
        if let i = reports.firstIndex(where: { $0.studentId == report.studentId }) {
            if reports[i].date <= report.date { reports[i] = report }
        } else {
            reports.append(report)
        }
        saveReports()
        return report
    }

    func deleteReport(studentId: String) {
        reports.removeAll { $0.studentId == studentId }
        saveReports()
    }

    func resetProgress() {
        let profile = progress.profile
        progress = Progress()
        progress.profile = profile
        save()
    }
}
