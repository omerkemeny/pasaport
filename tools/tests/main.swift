// Engine tests (no UI). Run: tools/tests/run.sh
import Foundation

var failures = 0
var checks = 0
func expect(_ cond: @autoclosure () -> Bool, _ msg: String, line: Int = #line) {
    checks += 1
    if !cond() { failures += 1; print("FAIL (line \(line)): \(msg)") }
}

let contentDir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["PASAPORT_CONTENT_DIR"] ?? "Pasaport/Pasaport/Resources/content")
let content = ContentStore(directory: contentDir)

// MARK: Content
expect(content.loadErrors.isEmpty, "content load errors: \(content.loadErrors)")
expect(content.totalLessons > 100, "expected >100 lessons, got \(content.totalLessons)")
let problems = content.validate()
expect(problems.isEmpty, "content validation: \(problems.prefix(5))")
expect(Set(content.course.allUnits.map(\.stamp)).count == content.course.allUnits.count, "stamps must be unique")

// MARK: AnswerChecker
expect(AnswerChecker.check("Bună ziua", answer: "Bună ziua!") == .correct, "exact")
expect(AnswerChecker.check("buna ziua", answer: "Bună ziua!") == .correctNoDiacritics, "diacritics tolerated")
expect(AnswerChecker.check("multumesc", answer: "Mulțumesc") == .correctNoDiacritics, "ț tolerated")
expect(AnswerChecker.check("Mulţumesc", answer: "Mulțumesc") == .correct, "cedilla = comma-below")
expect(AnswerChecker.check("multumsec", answer: "Mulțumesc") == .almost, "transposition typo")
expect(AnswerChecker.check("sunt", answer: "sunt", accept: ["eu sunt"]) == .correct, "answer")
expect(AnswerChecker.check("eu sunt", answer: "sunt", accept: ["eu sunt"]) == .correct, "accept list")
expect(AnswerChecker.check("este", answer: "sunt") == .wrong, "wrong word")
expect(AnswerChecker.check("esti", answer: "este") == .wrong, "short words get no typo tolerance")
expect(AnswerChecker.check("", answer: "da") == .wrong, "empty")
expect(AnswerChecker.check("doi", answer: "două") == .wrong, "doi vs două must differ")
expect(AnswerChecker.tiles(for: "Eu locuiesc în Haifa.") == ["Eu", "locuiesc", "în", "Haifa"], "tiles")

let kw = [["sunt", "suntem", "vin"], ["din"]]
expect(AnswerChecker.checkOpen("Sunt din Israel.", keywords: kw).isGood, "open ok")
expect(AnswerChecker.checkOpen("Eu vin din Haifa", keywords: kw).isGood, "open alt")
expect(!AnswerChecker.checkOpen("Israel", keywords: kw).isGood, "open missing")
expect(AnswerChecker.checkOpen("Locuiesc in Tel Aviv", keywords: [["locui*", "stau"]]).isGood, "prefix keyword")
expect(!AnswerChecker.checkOpen("nu stiu", keywords: [["am"], ["ani", "an"]]).isGood, "nu stiu fails age")
expect(AnswerChecker.checkOpen("Am patruzeci de ani", keywords: [["am"], ["ani", "an"]]).isGood, "age ok")
expect(!AnswerChecker.checkOpen("ama anii", keywords: [["am"], ["ani"]]).isGood, "whole-word matching")

// A missing hyphen is a spelling slip, not a wrong answer; but the words still have to be the right ones.
expect(AnswerChecker.check("m am plimbat", answer: "m-am plimbat") == .almost, "hyphen: space instead of hyphen accepted")
expect(AnswerChecker.check("mam plimbat", answer: "m-am plimbat") == .almost, "hyphen: missing hyphen accepted")
expect(AnswerChecker.check("M-am plimbat.", answer: "m-am plimbat") == .correct, "hyphen: exact form is plain correct")
expect(AnswerChecker.check("te-ai plimbat", answer: "m-am plimbat") == .wrong, "hyphen: another person is still wrong")
expect(AnswerChecker.check("am plimbat", answer: "m-am plimbat") == .wrong, "hyphen: dropping the pronoun is still wrong")

// Every speak model satisfies its keywords; every build answer can be built from its tiles.
for ex in content.exerciseIndex.values {
    if ex.type == .speak, let k = ex.keywords, let m = ex.model {
        expect(AnswerChecker.checkOpen(m, keywords: k).isGood, "\(ex.id): model fails own keywords")
    }
    if ex.type == .build {
        let a = AnswerState(exercise: ex, content: content)
        var pool = a.bank.map { AnswerChecker.fold($0.text) }
        var ok = true
        for w in AnswerChecker.tiles(for: ex.answer ?? "") {
            if let i = pool.firstIndex(of: AnswerChecker.fold(w)) { pool.remove(at: i) } else { ok = false }
        }
        expect(ok, "\(ex.id): answer cannot be built from tiles \(a.bank.map(\.text))")
        // Placing the answer words in order must grade as correct.
        var placed: [Tile] = []
        var rest = a.bank
        for w in AnswerChecker.tiles(for: ex.answer ?? "") {
            if let i = rest.firstIndex(where: { AnswerChecker.fold($0.text) == AnswerChecker.fold(w) }) { placed.append(rest.remove(at: i)) }
        }
        a.placed = placed
        expect(a.grade().verdict.isCorrect, "\(ex.id): correct build graded wrong")

        // Unused tiles: any number from 1 to 5, never a word of the answer or of an accepted variant, never twice.
        let answerCount = AnswerChecker.tiles(for: ex.answer ?? "").count
        var reserved = Set<String>()
        for sentence in [ex.answer ?? ""] + (ex.accept ?? []) {
            for w in AnswerChecker.tiles(for: sentence) { reserved.insert(AnswerChecker.fold(w)) }
        }
        for n in AnswerState.decoyRange {
            let decoys = content.decoyTiles(for: ex, count: n)
            expect(decoys.count == n, "\(ex.id): wanted \(n) unused tiles, got \(decoys.count)")
            let keys = decoys.map { AnswerChecker.fold($0) }
            expect(Set(keys).count == keys.count, "\(ex.id): unused tile repeated in \(decoys)")
            expect(reserved.isDisjoint(with: keys), "\(ex.id): unused tile \(decoys) is a word of the answer")
            expect(AnswerState(exercise: ex, content: content, decoys: n).bank.count == answerCount + n, "\(ex.id): bank size with \(n) unused tiles")
        }
        expect(AnswerState.decoyRange.contains(a.bank.count - answerCount), "\(ex.id): random unused tile count out of range")
        // Borrowed tiles are never another form of an answer word (the exercise's own distractors may be).
        let own = Set((ex.distractors ?? []).flatMap { AnswerChecker.tiles(for: $0) }.map { AnswerChecker.fold($0) })
        let answerBases = Set(([ex.answer ?? ""] + (ex.accept ?? [])).flatMap { AnswerChecker.tiles(for: $0) }.compactMap { content.glosses.base(ofForm: $0) })
        for tile in content.decoyTiles(for: ex, count: 5) where !own.contains(AnswerChecker.fold(tile)) {
            if let base = content.glosses.base(ofForm: tile) {
                expect(!answerBases.contains(base), "\(ex.id): borrowed tile '\(tile)' is a form of an answer word")
            }
            // A subject pronoun can be added to almost any sentence and keep it correct, so none is lent out.
            expect(!ContentStore.subjectPronouns.contains(tile.lowercased()), "\(ex.id): borrowed tile '\(tile)' is a subject pronoun")
        }
    }
    if ex.type == .choice || ex.type == .cloze || (ex.type == .listen && ex.options != nil) {
        let a = AnswerState(exercise: ex, content: content)
        expect(a.options.filter(a.isCorrectOption).count == 1, "\(ex.id): needs exactly one correct option")
        a.selected = a.options.firstIndex(where: a.isCorrectOption)
        expect(a.grade().verdict == .correct, "\(ex.id): correct option graded wrong")
    }
    if ex.type == .type {
        let a = AnswerState(exercise: ex, content: content)
        a.text = ex.answer ?? ""
        expect(a.grade().verdict == .correct, "\(ex.id): typed answer graded wrong")
    }
    if ex.type == .listen && ex.options == nil {
        let a = AnswerState(exercise: ex, content: content)
        a.text = AnswerChecker.fold(ex.ro ?? "")
        expect(a.grade().verdict.isCorrect, "\(ex.id): dictation graded wrong")
    }
}

// The number of unused tiles really varies from one exercise to the next.
if let ex = content.exerciseIndex.values.first(where: { $0.type == .build }) {
    let answerCount = AnswerChecker.tiles(for: ex.answer ?? "").count
    let seen = Set((0..<200).map { _ in AnswerState(exercise: ex, content: content).bank.count - answerCount })
    expect(seen == Set(AnswerState.decoyRange), "unused tile counts seen: \(seen.sorted())")
}

// MARK: Progress, unlocking, sessions
func freshState() -> AppState {
    var p = Progress()
    p.profile.name = "Test"
    return AppState(content: content, persist: false, progress: p)
}
let state = freshState()
let lessons = content.orderedLessons
let first = lessons[0], second = lessons[1]
expect(state.isLessonUnlocked(first.id), "first lesson unlocked")
expect(!state.isLessonUnlocked(second.id), "second lesson locked")
for section in content.course.sections {
    if let l = section.units.first?.lessons.first { expect(state.isLessonUnlocked(l.id), "first lesson of section \(section.id) unlocked") }
}
expect(state.continueLesson?.id == first.id, "continue = first lesson")

let session = LessonSession(plan: SessionBuilder.lesson(first), state: state)
var guardCount = 0
var wrongOnce = false
while let ex = session.current, guardCount < 100 {
    guardCount += 1
    if !wrongOnce { wrongOnce = true; session.submit(correct: false, given: "x") } else { session.submit(correct: true) }
    _ = ex
    session.advance()
}
expect(session.isFinished, "session finishes")
expect(guardCount == first.exercises.count + 1, "one mistake is re-asked once (\(guardCount))")
let summary = session.finish()
expect(summary.xp > 10, "xp awarded")
expect(abs(summary.accuracy - Double(first.exercises.count - 1) / Double(first.exercises.count)) < 0.001, "accuracy counts first tries")
expect(state.isLessonDone(first.id), "lesson marked done")
expect(state.isLessonUnlocked(second.id), "next lesson unlocked")
expect(state.progress.streak() == 1, "streak 1 after studying today")
expect(state.progress.achievements["first-lesson"] != nil, "first-lesson achievement")
expect(summary.newAchievements.contains { $0.id == "first-lesson" }, "achievement reported in summary")
expect(state.progress.mistakes.count == 1, "mistake logged")

// Streak across days
var p2 = Progress()
let cal = Calendar.current
for back in [0, 1, 2, 4] { p2.days[DayKey.key(cal.date(byAdding: .day, value: -back, to: Date())!)] = DayLog(xp: 10) }
expect(p2.streak() == 3, "streak counts consecutive days, got \(p2.streak())")
var p3 = Progress()
for back in [1, 2] { p3.days[DayKey.key(cal.date(byAdding: .day, value: -back, to: Date())!)] = DayLog(xp: 10) }
expect(p3.streak() == 2, "streak survives until end of today")
expect(Progress.level(forXP: 0) == 1 && Progress.level(forXP: 60) == 2 && Progress.level(forXP: 149) == 2 && Progress.level(forXP: 150) == 3, "level curve")

// Stamp on unit completion
let unit = content.unitOfLesson[first.id]!
var stamp: CourseUnit?
for l in unit.lessons where !state.isLessonDone(l.id) {
    let s = LessonSession(plan: SessionBuilder.lesson(l), state: state)
    while s.current != nil { s.submit(correct: true); s.advance() }
    stamp = s.finish().stampUnit
}
expect(stamp?.id == unit.id, "stamp earned when the unit's last lesson is finished")
expect(state.stampsEarned.count == 1, "one stamp")

// Practice builders never return empty / duplicate sets
for plan in [SessionBuilder.weakSpots(state: state), SessionBuilder.mixed(state: state), SessionBuilder.listening(state: state), SessionBuilder.mockInterview(state: state)] {
    expect(!plan.exercises.isEmpty, "\(plan.title.en): empty")
    expect(Set(plan.exercises.map(\.id)).count == plan.exercises.count, "\(plan.title.en): duplicates")
}
let freshPlans = freshState()
expect(!SessionBuilder.weakSpots(state: freshPlans).exercises.isEmpty, "weak spots works with no history")
let mock = SessionBuilder.mockInterview(state: state)
expect(mock.exercises.contains { $0.type == .speak }, "mock interview has open questions")
expect(mock.exercises.contains { content.area(ofSkill: $0.skill) == .civics }, "mock interview has civics")
for area in SkillArea.allCases where !content.exercises(inArea: area).isEmpty {
    expect(!SessionBuilder.area(area, state: state).exercises.isEmpty, "area \(area) practice empty")
}

// MARK: Insights + report
let insights = state.insights
expect(insights.readiness > 0 && insights.readiness < 0.2, "readiness small after one unit: \(insights.readiness)")
expect(insights.areas.count >= 8, "areas listed even when untouched: \(insights.areas.count)")
expect(insights.missed.count == 1, "one missed item")

let report = StudentReport.make(from: state)
let code = report.encode()
expect(code.hasPrefix("PSP1."), "code prefix")
expect(code.count < 4000, "code is short enough to paste (\(code.count) chars)")
let decoded = StudentReport.decode("hello teacher,\nhere is my code:\n\(code)\nthanks!")
expect(decoded != nil, "decode from surrounding text")
expect(decoded?.studentId == report.studentId && decoded?.xp == report.xp && decoded?.skills.count == report.skills.count, "roundtrip")
expect(StudentReport.decode("PSP1.notacode!!") == nil, "garbage rejected")
expect(StudentReport.decode("nothing here") == nil, "no code rejected")
let teacher = freshState()
expect(teacher.importReport(code: report.summaryText(content: content, lang: .he)) != nil, "import from Hebrew summary message")
expect(teacher.reports.count == 1, "report stored")
_ = teacher.importReport(code: code)
expect(teacher.reports.count == 1, "same student replaces, not duplicates")
let group = GroupInsights.compute(reports: teacher.reports, content: content)
expect(group.averageReadiness > 0, "group readiness")

// Heavy user report still fits in a message
let heavy = freshState()
for l in lessons.prefix(120) {
    for ex in l.exercises { heavy.record(exercise: ex, correct: ex.id.hashValue % 4 != 0, seconds: 8) }
    heavy.completeLesson(l.id, accuracy: 0.8)
}
let heavyCode = StudentReport.make(from: heavy).encode()
expect(heavyCode.count < 6000, "heavy report code length \(heavyCode.count)")
expect(StudentReport.decode(heavyCode) != nil, "heavy roundtrip")

// Forward compatibility: progress saved by an older version (missing newer fields) still loads.
let oldJSON = #"{"profile":{"name":"Old","lang":"he","onboarded":true},"xp":120,"lessons":{"p1-01-l1":{"completions":2,"bestAccuracy":0.9}},"days":{"2026-11-01":{"xp":20}}}"#
let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
let old = try? dec.decode(Progress.self, from: Data(oldJSON.utf8))
expect(old != nil, "old progress file decodes")
expect(old?.profile.name == "Old" && old?.profile.dailyGoal == 30 && old?.xp == 120, "old fields kept, new fields defaulted")
expect(old?.lessons["p1-01-l1"]?.completions == 2 && old?.lessons["p1-01-l1"]?.stars == 3, "nested partial records decode")
let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
// Dates are stored with one-second precision, so compare two generations of the file instead of the live value.
let gen1 = try? dec.decode(Progress.self, from: enc.encode(state.progress))
let gen2 = gen1.flatMap { try? dec.decode(Progress.self, from: enc.encode($0)) }
expect(gen1 != nil && gen1 == gen2, "progress JSON roundtrip is stable")
expect(gen1?.xp == state.progress.xp && gen1?.items.count == state.progress.items.count && gen1?.skills == state.progress.skills, "roundtrip keeps xp, items, skills")

// MARK: Word notes
do {
    let notes = content.glosses
    expect(!notes.isEmpty, "word notes: glosses.json is bundled")
    expect(GlossStore.key("Bună dimineața!") == "bună dimineața", "word notes: sentence key drops punctuation and case")
    expect(GlossStore.key("„Mulţumesc”, a spus.") == "mulțumesc a spus", "word notes: quotes dropped, cedilla forms folded")
    expect(GlossStore.cores("Eu ___ în Haifa.") == ["Eu", "___", "în", "Haifa"], "word notes: words of a sentence")

    // Every sentence a learner can read has a note for every word, taken from that very sentence.
    var sentences = 0, words = 0
    for lesson in content.orderedLessons {
        for ex in lesson.exercises {
            for sentence in ex.readableSentences {
                sentences += 1
                let list = notes.words(in: sentence.text, fill: sentence.fill)
                expect(list.contains { $0.isBlank } == sentence.text.contains("___"), "\(ex.id): gap detected in «\(sentence.text)»")
                for word in list where !word.isBlank && !word.core.isEmpty {
                    words += 1
                    expect(word.note != nil && word.source != nil, "\(ex.id): no note for '\(word.core)' in «\(sentence.text)»")
                    if let note = word.note {
                        expect(!note.h.isEmpty && !note.e.isEmpty && !note.b.isEmpty, "\(ex.id): empty note for '\(word.core)'")
                    }
                }
            }
        }
        // Each lesson says what it teaches.
        let unit = content.unitOfLesson[lesson.id]
        if let teach = notes.teach(forLesson: lesson.id) {
            expect((3...12).contains(teach.w.count), "\(lesson.id): \(teach.w.count) new words")
            expect(teach.g.allSatisfy { $0 >= 0 && $0 < (unit?.guide.count ?? 0) }, "\(lesson.id): guide index out of range")
        } else {
            expect(false, "\(lesson.id): no 'before you start' entry")
        }
    }
    expect(sentences > 1500 && words > 6000, "word notes: \(sentences) sentences, \(words) words checked")
    for unit in content.course.allUnits {
        for card in unit.guide {
            for example in card.examples ?? [] {
                let list = notes.words(in: example.ro)
                expect(list.allSatisfy { $0.core.isEmpty || $0.note != nil }, "\(unit.id) guide: no note in «\(example.ro)»")
            }
        }
    }

    // A fill-in sentence takes its notes from the completed sentence: words after the gap line up from the end.
    if let ex = content.exerciseIndex.values.first(where: { $0.type == .cloze && ($0.ro ?? "").hasPrefix("___") == false
        && ($0.ro ?? "").components(separatedBy: "___").last.map { GlossStore.cores($0).count >= 2 } == true }), let ro = ex.ro {
        let gapped = notes.words(in: ro, fill: ex.answer).filter { !$0.isBlank && !$0.core.isEmpty }
        let whole = notes.words(in: ro.replacingOccurrences(of: "___", with: ex.answer ?? "")).filter { !$0.core.isEmpty }
        expect(gapped.last?.note == whole.last?.note && gapped.first?.note == whole.first?.note, "\(ex.id): notes around the gap line up")
        expect(gapped.last?.source == whole.last?.source, "\(ex.id): note sources around the gap line up")
    }

    // A word is "new" until a question containing it has been answered.
    let st = freshState()
    let lesson = content.orderedLessons[0]
    if let ex = lesson.exercises.first(where: { !$0.readableSentences.isEmpty }), let sentence = ex.readableSentences.first,
       let note = notes.words(in: sentence.text, fill: sentence.fill).compactMap(\.note).first {
        expect(st.isNewWord(note), "words met: new before any answer")
        st.record(exercise: ex, correct: false, seconds: 3)
        expect(!st.isNewWord(note), "words met: not new once a question with it was answered")
    }
    // A learner with finished lessons from before word notes existed has met those lessons' words.
    var old = Progress()
    old.lessons[lesson.id] = LessonResult(completions: 1, bestAccuracy: 1, lastAccuracy: 1, lastDate: Date())
    let veteran = AppState(content: content, persist: false, progress: old)
    expect(!veteran.progress.wordsSeen.isEmpty, "words met: seeded from finished lessons")
    expect(freshState().progress.wordsSeen.isEmpty, "words met: nothing seeded for a new learner")

    // "This meaning is wrong": toggles, is saved, and travels with the student's report.
    st.flagNote("am nouă ani#1")
    expect(st.isNoteFlagged("am nouă ani#1"), "flag: set")
    let report = StudentReport.decode(StudentReport.make(from: st).encode())
    expect(report?.flaggedNotes == ["am nouă ani#1"], "flag: carried by the report code")
    st.flagNote("am nouă ani#1")
    expect(!st.isNoteFlagged("am nouă ani#1") && StudentReport.make(from: st).flaggedNotes == nil, "flag: second tap clears it")
}

// MARK: Leaving a lesson in the middle
do {
    let st = freshState()
    let lesson = content.orderedLessons[0]
    let n = lesson.exercises.count
    expect(st.resumePoint(forLesson: lesson.id) == nil, "bookmark: none before the lesson is opened")

    // Opening a lesson and leaving at once saves nothing.
    _ = LessonSession(plan: SessionBuilder.lesson(lesson), state: st)
    expect(st.progress.bookmarks.isEmpty, "bookmark: nothing saved before the first answer")

    // Answer three questions (the second one wrong), then leave.
    let a = LessonSession(plan: SessionBuilder.lesson(lesson), state: st)
    a.submit(correct: true); a.advance()
    a.submit(correct: false); a.advance()
    a.submit(correct: true); a.advance()
    expect(st.resumePoint(forLesson: lesson.id)?.question == 4, "bookmark: continues from question 4")
    expect(st.resumePoint(forLesson: lesson.id)?.of == n + 1, "bookmark: the missed question is still waiting at the end")
    expect(st.continueLesson?.id == lesson.id, "bookmark: the lesson is not counted as done")

    // The saved place survives the app being closed (progress is written to disk as JSON).
    let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
    let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
    let reloaded = try! decoder.decode(Progress.self, from: encoder.encode(st.progress))
    expect(reloaded.bookmarks[lesson.id]?.index == 3, "bookmark: survives saving and loading")
    // Progress saved by an older version of the app has no bookmarks and still loads.
    expect((try? decoder.decode(Progress.self, from: Data("{\"xp\": 5}".utf8)))?.bookmarks.isEmpty == true, "bookmark: old save files load")

    // Reopening the lesson lands on the same question with the same score.
    let b = LessonSession(plan: SessionBuilder.lesson(lesson), state: st)
    expect(b.resumedAtQuestion == 4, "resume: session says it continues from question 4")
    expect(b.index == 3, "resume: index restored (\(b.index))")
    expect(b.current?.id == lesson.exercises[3].id, "resume: same question")
    expect(b.queue.count == n + 1 && b.queue.last?.id == lesson.exercises[1].id, "resume: missed question is asked again at the end")
    expect(b.correctFirstTry == 2 && b.mistakes.map(\.id) == [lesson.exercises[1].id], "resume: score restored")
    expect(b.total == n, "resume: total unchanged")
    let attemptsBefore = st.progress.totalAttempts

    // Leaving after answering but before "Continue": the answered question is not asked again.
    b.submit(correct: true)
    let c = LessonSession(plan: SessionBuilder.lesson(lesson), state: st)
    expect(c.index == 4 && c.correctFirstTry == 3, "resume: an answered question is not repeated")
    expect(st.progress.totalAttempts == attemptsBefore + 1, "resume: answers are recorded once")

    // Finish the lesson: it completes once and the saved place is forgotten.
    while !c.isFinished { c.submit(correct: true); c.advance() }
    expect(c.isRetry == false, "resume: finished")
    let summary = c.finish()
    expect(st.isLessonDone(lesson.id), "resume: lesson completes")
    expect(summary.correctFirstTry == n - 1 && summary.mistakes.count == 1, "resume: summary counts the whole lesson (\(summary.correctFirstTry)/\(n))")
    expect(st.progress.bookmarks[lesson.id] == nil, "bookmark: forgotten when the lesson is finished")
    expect(st.progress.lessons[lesson.id]?.completions == 1, "resume: completion counted once")
    expect(LessonSession(plan: SessionBuilder.lesson(lesson), state: st).resumedAtQuestion == nil, "resume: a finished lesson starts fresh")

    // Leaving on the very last verdict: reopening goes straight to the summary.
    let st2 = freshState()
    let d = LessonSession(plan: SessionBuilder.lesson(lesson), state: st2)
    for i in 0..<n { d.submit(correct: true); if i < n - 1 { d.advance() } }
    let e = LessonSession(plan: SessionBuilder.lesson(lesson), state: st2)
    expect(e.isFinished && e.resumedAtQuestion == nil, "resume: nothing left to ask after the last answer")
    expect(e.finish().isPerfect && st2.isLessonDone(lesson.id), "resume: last-answer exit still completes the lesson")

    // A second chance on the same question is remembered too.
    let st3 = freshState()
    let f = LessonSession(plan: SessionBuilder.lesson(lesson), state: st3)
    f.noteMissBeforeRetry()
    let g = LessonSession(plan: SessionBuilder.lesson(lesson), state: st3)
    expect(g.index == 0 && g.isRetry && g.mistakes.count == 1, "resume: a used second chance is not offered twice")

    // Old saved places expire; other kinds of session never save one; a place that no longer matches the content is ignored.
    let old = Date().addingTimeInterval(-AppState.bookmarkLifetime - 60)
    st3.progress.bookmarks[lesson.id]?.savedAt = old
    expect(st3.resumePoint(forLesson: lesson.id) == nil, "bookmark: expires after two weeks")
    expect(LessonSession(plan: SessionBuilder.lesson(lesson), state: st3).index == 0, "bookmark: an expired place is not restored")
    let st4 = freshState()
    let practice = LessonSession(plan: SessionBuilder.review(Array(lesson.exercises.prefix(4))), state: st4)
    practice.submit(correct: true); practice.advance()
    let test = LessonSession(plan: SessionBuilder.skipTest(units: [content.course.sections[0].units[0]], state: st4), state: st4)
    test.submit(correct: true); test.advance()
    expect(st4.progress.bookmarks.isEmpty, "bookmark: practice rounds and skip tests save no place")
    st4.progress.bookmarks[lesson.id] = LessonBookmark(lessonId: lesson.id, queue: ["no-such-exercise"], index: 1, correctFirstTry: 1, combo: 1,
                                                       maxCombo: 1, mistakes: [], hintsUsed: 0, asked: [:], requeued: [], seconds: 3, savedAt: Date())
    let h = LessonSession(plan: SessionBuilder.lesson(lesson), state: st4)
    expect(h.index == 0 && h.resumedAtQuestion == nil && h.queue.count == n, "bookmark: a place from changed content is ignored")
}

// MARK: Skip-ahead tests
do {
    let st = freshState()
    let section = content.course.sections[0]
    let u0 = section.units[0], u1 = section.units[1], u3 = section.units[3]

    // One unit: 10 different questions drawn from every lesson of the unit.
    let plan = SessionBuilder.skipTest(units: [u0], state: st)
    expect(plan.exercises.count == 10, "skip test has 10 questions (\(plan.exercises.count))")
    expect(Set(plan.exercises.map(\.id)).count == plan.exercises.count, "skip test: no duplicates")
    let fromLessons = Set(plan.exercises.compactMap { content.lessonOfExercise[$0.id] })
    expect(fromLessons == Set(u0.lessons.map(\.id)), "skip test draws from every lesson of the unit")

    // Failing (7 of 10) changes nothing on the roadmap and mistakes are not asked again.
    let failing = LessonSession(plan: plan, state: st)
    var asked = 0
    while failing.current != nil { failing.submit(correct: asked < 7); failing.advance(); asked += 1 }
    expect(asked == 10, "a test never re-asks mistakes (\(asked))")
    let failed = failing.finish()
    expect(failed.skipPassed == false && failed.stampUnit == nil && failed.skippedUnits.isEmpty, "70% does not pass")
    expect(!st.isUnitDone(u0) && st.lessonsDone == 0, "failed test leaves the roadmap untouched")
    expect(!st.isUnitUnlocked(u1), "next unit still locked after a failed test")

    // Passing (8 of 10) marks the whole unit as known and opens the next one.
    let passing = LessonSession(plan: SessionBuilder.skipTest(units: [u0], state: st), state: st)
    var n = 0
    while passing.current != nil { passing.submit(correct: n >= 2); passing.advance(); n += 1 }
    let passed = passing.finish()
    expect(passed.skipPassed == true && passed.stampUnit?.id == u0.id, "80% passes and earns the stamp")
    expect(st.isUnitDone(u0) && st.isUnitUnlocked(u1), "unit done, next unit open")
    expect(st.progress.days.values.reduce(0) { $0 + $1.lessons } == 0, "skipped lessons do not count as studied today")
    let xpAfter = st.progress.xp
    _ = passing.finish()
    expect(st.progress.xp == xpAfter, "finishing a test twice awards nothing more")

    // Jumping: the test covers every unfinished unit before the target, and passing opens the target.
    let blocking = SessionBuilder.unitsBlocking(u3, state: st)
    expect(blocking.map(\.id) == [u1.id, section.units[2].id], "blocking units = unfinished units before the target")
    expect(SessionBuilder.unitsBlocking(u1, state: st).isEmpty, "an open unit has nothing blocking it")
    let jumpPlan = SessionBuilder.skipTest(units: blocking, state: st)
    expect(jumpPlan.exercises.count == 10 && Set(jumpPlan.exercises.map(\.id)).count == 10, "jump test size")
    let jump = LessonSession(plan: jumpPlan, state: st)
    while jump.current != nil { jump.submit(correct: true); jump.advance() }
    let jumped = jump.finish()
    expect(jumped.skippedUnits.count == 2 && jumped.stampUnit?.id == section.units[2].id, "jump marks both units")
    expect(st.isUnitUnlocked(u3) && !st.isUnitDone(u3), "target unit is open but not done")
    expect(st.stampsEarned.count == 3, "three stamps after skipping")

    // A long jump is capped at 18 questions.
    let far = freshState()
    let many = SessionBuilder.unitsBlocking(section.units[section.units.count - 1], state: far)
    expect(SessionBuilder.skipTest(units: many, state: far).exercises.count == min(max(10, many.count * 4), 18), "long jump test is capped")
}

print("\(checks) checks, \(failures) failures")
exit(failures == 0 ? 0 : 1)
