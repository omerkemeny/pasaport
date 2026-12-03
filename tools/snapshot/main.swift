// Screenshot harness: renders the app's screens off-screen on macOS into PNG files,
// so the UI can be reviewed without a simulator.
//
// Build + run: tools/snapshot/run.sh [filter]

import AppKit
import SwiftUI

let args = CommandLine.arguments
let outDir = URL(fileURLWithPath: args.count > 1 ? args[1] : "build/shots")
let filter = args.count > 2 ? args[2] : ""
let contentDir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["PASAPORT_CONTENT_DIR"] ?? "Pasaport/Pasaport/Resources/content")

try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
Speech.muted = true
SoundPlayer.shared.enabled = false

let content = ContentStore(directory: contentDir)
print("content: \(content.totalLessons) lessons, \(content.totalExercises) exercises, load errors: \(content.loadErrors.count)")
for e in content.loadErrors { print("  LOAD ERROR:", e) }
let swiftProblems = content.validate()
print("swift validation problems: \(swiftProblems.count)")
for p in swiftProblems.prefix(30) { print("  ", p) }

// MARK: - Seeded learners

struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        var z = state
        z = (z ^ (z >> 33)) &* 0xff51afd7ed558ccd
        z = (z ^ (z >> 33)) &* 0xc4ceb9fe1a85ec53
        return z ^ (z >> 33)
    }
}

/// A learner who has finished `lessons` lessons over the last `days` days. `weakAreas` get low accuracy.
func makeState(lang: AppLang, lessons: Int, days: Int = 9, weakAreas: Set<SkillArea> = [.numerals, .articles], name: String = "Noa", teacher: Bool = false, seed: UInt64 = 7) -> AppState {
    var p = Progress()
    p.profile.name = name
    p.profile.avatar = "🦊"
    p.profile.lang = lang
    p.profile.onboarded = true
    p.profile.soundOn = false
    p.profile.autoSpeak = false
    p.profile.hapticsOn = false
    p.profile.isTeacher = teacher
    let state = AppState(content: content, persist: false, progress: p)
    var rng = SeededRandom(state: seed)
    let ordered = content.orderedLessons
    // Spread lessons across sections a little so several areas have data.
    var picked: [Lesson] = []
    let perSection = content.course.sections.map { $0.units.flatMap(\.lessons) }
    var i = 0
    while picked.count < min(lessons, ordered.count) {
        for (s, list) in perSection.enumerated() {
            let share = s == 0 ? 3 : 1
            for k in 0..<share {
                let idx = i * share + k
                if s == 0, idx < list.count, picked.count < lessons { picked.append(list[idx]) }
                if s != 0, i < list.count, k == 0, picked.count < lessons, i % 2 == 0 { picked.append(list[i / 2]) }
            }
        }
        i += 1
        if i > 400 { break }
    }
    var seen = Set<String>()
    picked = picked.filter { seen.insert($0.id).inserted }
    let now = Date()
    for (n, lesson) in picked.enumerated() {
        let dayBack = max(0, days - 1 - (n * days / max(picked.count, 1)))
        let when = Calendar.current.date(byAdding: .day, value: -dayBack, to: now) ?? now
        var correct = 0
        for ex in lesson.exercises {
            let area = content.area(ofSkill: ex.skill)
            let pRight: Double = weakAreas.contains(area) ? 0.45 : (ex.type == .type || ex.type == .build ? 0.78 : 0.9)
            let ok = Double.random(in: 0...1, using: &rng) < pRight
            if ok { correct += 1 }
            state.record(exercise: ex, correct: ok, seconds: Double.random(in: 6...22, using: &rng), given: ok ? "" : "x", firstTry: true, now: when)
        }
        state.addXP(10 + correct, now: when)
        state.completeLesson(lesson.id, accuracy: Double(correct) / Double(max(lesson.exercises.count, 1)), now: when)
    }
    return state
}

// MARK: - Rendering

let phone = CGSize(width: 393, height: 852)

@MainActor
func render<V: View>(_ name: String, state: AppState, router: Router = Router(), dark: Bool = false, size: CGSize = phone, settle: TimeInterval = 0.9, @ViewBuilder _ view: () -> V) {
    guard filter.isEmpty || name.contains(filter) else { return }
    let root = view()
        .environment(state)
        .environment(router)
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        .frame(width: size.width, height: size.height)
        .background(Theme.bg)
    let host = NSHostingView(rootView: root)
    host.frame = CGRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    window.orderBack(nil)
    host.layoutSubtreeIfNeeded()
    // Let onAppear, async work and springs settle.
    RunLoop.main.run(until: Date().addingTimeInterval(settle))
    host.layoutSubtreeIfNeeded()
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { print("FAILED \(name)"); return }
    host.cacheDisplay(in: host.bounds, to: rep)
    let url = outDir.appendingPathComponent(name + ".png")
    if let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: url)
        print("wrote \(url.lastPathComponent)")
    }
    window.orderOut(nil)
}

/// First exercise of the given type in roadmap order (optionally from a section).
func firstExercise(_ type: ExerciseType, section: String? = nil, skip: Int = 0) -> Exercise? {
    var n = 0
    for s in content.course.sections where section == nil || s.id == section {
        for ex in s.units.flatMap(\.lessons).flatMap(\.exercises) where ex.type == type {
            if type == .listen && skip == 0 && ex.options == nil { continue }
            if n == skip { return ex }
            n += 1
        }
    }
    return nil
}

/// The sentence-building exercise with the most words: the worst case for the word bank's height.
func longestBuild() -> Exercise? {
    content.exerciseIndex.values.filter { $0.type == .build }
        .max { AnswerChecker.tiles(for: $0.answer ?? "").count < AnswerChecker.tiles(for: $1.answer ?? "").count }
}

@MainActor
func exerciseShot(_ name: String, _ ex: Exercise?, state: AppState, decoys: Int? = nil, prepare: (AnswerState) -> Void = { _ in }, checked: Bool = false) {
    guard let ex else { print("no exercise for \(name)"); return }
    let answer = AnswerState(exercise: ex, content: content, decoys: decoys)
    prepare(answer)
    render(name, state: state) {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "xmark").font(.system(size: 18, weight: .heavy)).foregroundStyle(Theme.textSoft).frame(width: 36, height: 36)
                FunProgressBar(value: 0.4)
            }
            .padding(.horizontal, 14).padding(.top, 54).padding(.bottom, 6)
            ScrollView {
                ExerciseBody(answer: answer, locked: checked, onAutoSubmit: {})
                    .padding(.horizontal, 18).padding(.top, 10)
            }
            if checked {
                let g = answer.grade()
                FeedbackPanel(exercise: ex, answer: answer, result: .init(verdict: g.verdict, missingGroups: g.missingGroups), hasGuide: true, onGuide: {}, onContinue: {})
            } else {
                VStack(spacing: 0) {
                    Rectangle().fill(Theme.line).frame(height: 2)
                    BigButton(title: state.t("בדיקה", "Check"), enabled: answer.canCheck, action: {})
                        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 30)
                }
            }
        }
    }
}

// MARK: - Shots

@MainActor
func runAll() {
    let fresh = makeState(lang: .he, lessons: 0)
    let mid = makeState(lang: .he, lessons: 24)
    let midEn = makeState(lang: .en, lessons: 24)
    let far = makeState(lang: .he, lessons: 70, days: 21, weakAreas: [.verbs])

    render("01-roadmap-fresh-he", state: fresh) { RoadmapView() }
    render("02-roadmap-mid-he", state: mid) { RoadmapView() }
    // Every section's map on its own: the zoom, the spacing of the stops and the city names differ per section.
    for (i, s) in content.course.sections.enumerated() {
        let st = i == 0 ? fresh : (i % 2 == 0 ? far : mid)
        render("02m-map-\(s.id)", state: st, dark: i == 3, size: CGSize(width: 393, height: 470)) {
            RouteMap(section: s, accent: Theme.accent(named: s.color)) { _ in }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .screenBackground()
        }
    }
    render("03-roadmap-mid-en", state: midEn) { RoadmapView() }
    render("04-roadmap-mid-dark", state: mid, dark: true) { RoadmapView() }
    render("05-roadmap-far-he", state: far) { RoadmapView() }
    if let unit = content.course.sections.first?.units.dropFirst(2).first {
        render("06-unit-sheet-he", state: mid) { UnitSheet(unit: unit) }
        render("06b-skip-unlocked-he", state: fresh, size: CGSize(width: 393, height: 760)) { UnitSheet(unit: content.course.sections[0].units[0]) }
        render("06c-skip-locked-en", state: midEn, size: CGSize(width: 393, height: 760)) { UnitSheet(unit: content.course.sections[1].units[5]) }
        do {
            let u = content.course.sections[0].units[0]
            let base = SessionSummary(kind: .skip(unitIds: [u.id]), title: LText(he: "מבחן דילוג: \(u.title.he)", en: "Skip test: \(u.title.en)"),
                                      xp: 24, accuracy: 0.9, seconds: 95, total: 10, correctFirstTry: 9, maxCombo: 6, isPerfect: false,
                                      mistakes: Array(u.lessons[0].exercises.prefix(1)), newAchievements: [], stampUnit: u, streak: 2,
                                      leveledUp: false, skipPassed: true, skippedUnits: [u])
            render("32-skip-passed-he", state: mid, settle: 1.8) { SummaryView(summary: base, onContinue: {}, onReview: { _ in }) }
            var failed = base
            failed.accuracy = 0.6; failed.correctFirstTry = 6; failed.stampUnit = nil; failed.skipPassed = false; failed.skippedUnits = []
            failed.mistakes = Array(u.lessons[0].exercises.prefix(4))
            render("33-skip-failed-en", state: midEn, settle: 1.6) { SummaryView(summary: failed, onContinue: {}, onReview: { _ in }) }
        }
        render("07-guide-he", state: mid) { GuideSheet(unit: unit) }
        render("07b-guide-en", state: midEn) { GuideSheet(unit: unit) }
    }

    exerciseShot("10-choice-he", firstExercise(.choice), state: mid)
    exerciseShot("11-choice-wrong-he", firstExercise(.choice, skip: 3), state: mid, prepare: { a in
        a.selected = a.options.firstIndex { !a.isCorrectOption($0) }
    }, checked: true)
    exerciseShot("12-cloze-he", firstExercise(.cloze), state: mid, prepare: { $0.selected = 0 })
    exerciseShot("13-cloze-right-en", firstExercise(.cloze, skip: 2), state: midEn, prepare: { a in
        a.selected = a.options.firstIndex { a.isCorrectOption($0) }
    }, checked: true)
    do {
        // A lesson left after four answers: the roadmap offers to continue it and the title page says from where.
        let paused = makeState(lang: .en, lessons: 24)
        if let lesson = paused.continueLesson {
            let run = LessonSession(plan: SessionBuilder.lesson(lesson), state: paused)
            for i in 0..<4 { run.submit(correct: i != 1); run.advance() }
            render("13d-roadmap-in-progress-en", state: paused) { RoadmapView() }
            let again = LessonSession(plan: SessionBuilder.lesson(lesson), state: paused)
            render("13e-lesson-intro-resume-en", state: paused, settle: 1.3) {
                LessonIntro(plan: again.plan, resume: again.resumedAtQuestion.map { ($0, again.queue.count) }).screenBackground()
            }
        }
    }
    do {
        // Word notes: the "before you start" page, first-time meanings under the words, and an open note.
        let lesson = content.orderedLessons[4]   // second unit, a lesson with full sentences
        if let unit = content.unitOfLesson[lesson.id], let teach = content.glosses.teach(forLesson: lesson.id) {
            render("16a-primer-he", state: fresh) { LessonPrimer(lesson: lesson, unit: unit, teach: teach, onStart: {}, onClose: {}) }
            render("16b-primer-en-dark", state: makeState(lang: .en, lessons: 0), dark: true) {
                LessonPrimer(lesson: lesson, unit: unit, teach: teach, onStart: {}, onClose: {})
            }
        }
        let cloze = content.orderedLessons.prefix(12).flatMap(\.exercises).first { $0.type == .cloze && GlossStore.cores($0.ro ?? "").count >= 4 }
        exerciseShot("16c-cloze-first-time-he", cloze, state: fresh)
        exerciseShot("16d-cloze-seen-he", cloze, state: far)
        if let ex = cloze, let ro = ex.ro {
            for (name, st, below) in [("16e-note-open-he", far, false), ("16f-note-open-en", makeState(lang: .en, lessons: 70), true)] {
                render(name, state: st, size: CGSize(width: 393, height: 300)) {
                    VStack(alignment: .leading, spacing: 8) {
                        GlossedText(ro.replacingOccurrences(of: "___", with: ex.answer ?? ""), store: content.glosses, font: .fun(23, .bold),
                                    firstTime: false, noteBelow: below, openWord: 1)
                            .romanian()
                    }
                    .card(padding: 16)
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .screenBackground()
                }
            }
        }
    }
    do {
        // The newer units: an opening page from each new kind of lesson, a first question, and the unit sheet.
        for (name, lessonId, st) in [("18a-primer-p2-02-he", "p2-02-l2", fresh), ("18b-primer-p1-22-en", "p1-22-l1", makeState(lang: .en, lessons: 0)),
                                     ("18c-primer-vo-13-he", "vo-13-l1", fresh)] {
            if let lesson = content.lessonIndex[lessonId], let unit = content.unitOfLesson[lessonId], let teach = content.glosses.teach(forLesson: lessonId) {
                render(name, state: st) { LessonPrimer(lesson: lesson, unit: unit, teach: teach, onStart: {}, onClose: {}) }
            } else { print("no primer for \(lessonId)") }
        }
        let past = content.lessonIndex["p2-02-l2"]?.exercises.first { $0.type == .cloze }
        exerciseShot("18d-past-cloze-he", past, state: fresh)
        let build = content.lessonIndex["p2-07-l3"]?.exercises.first { $0.type == .build }
        exerciseShot("18e-reflexive-build-en", build, state: makeState(lang: .en, lessons: 0), decoys: 4)
        if let unit = content.course.allUnits.first(where: { $0.id == "p2-03" }) {
            render("18f-unit-sheet-p2-03-he", state: fresh, size: CGSize(width: 393, height: 820)) { UnitSheet(unit: unit) }
        }
    }
    do {
        // Lessons 16–20 of "Primii pași": opening pages, one question of each new grammar point, a unit sheet.
        for (name, lessonId, st) in [("19a-primer-p1-16-he", "p1-16-l1", fresh), ("19b-primer-p1-19-l3-he", "p1-19-l3", fresh),
                                     ("19c-primer-p1-20-en", "p1-20-l2", makeState(lang: .en, lessons: 0))] {
            if let lesson = content.lessonIndex[lessonId], let unit = content.unitOfLesson[lessonId], let teach = content.glosses.teach(forLesson: lessonId) {
                render(name, state: st) { LessonPrimer(lesson: lesson, unit: unit, teach: teach, onStart: {}, onClose: {}) }
            } else { print("no primer for \(lessonId)") }
        }
        exerciseShot("19d-hurts-cloze-he", content.lessonIndex["p1-19-l3"]?.exercises.first { $0.type == .cloze }, state: fresh)
        exerciseShot("19e-negation-build-he", content.lessonIndex["p1-20-l2"]?.exercises.last { $0.type == .build }, state: fresh, decoys: 5)
        exerciseShot("19f-like-choice-en", content.lessonIndex["p1-17-l1"]?.exercises.first { $0.type == .choice }, state: makeState(lang: .en, lessons: 0))
        if let unit = content.course.allUnits.first(where: { $0.id == "p1-18" }) {
            render("19g-unit-sheet-p1-18-he", state: fresh, size: CGSize(width: 393, height: 820)) { UnitSheet(unit: unit) }
        }
    }
    render("13a-lesson-intro-he", state: mid, settle: 1.3) { LessonIntro(plan: SessionBuilder.lesson(content.orderedLessons[16])).screenBackground() }
    render("13b-lesson-intro-en-dark", state: midEn, dark: true, settle: 1.3) { LessonIntro(plan: SessionBuilder.weakSpots(state: midEn)).screenBackground() }
    exerciseShot("13c-listen-he", firstExercise(.listen, skip: 1), state: mid)
    exerciseShot("14-build-he", firstExercise(.build), state: mid, decoys: 3, prepare: { a in a.placed = Array(a.bank.prefix(2)) })
    exerciseShot("14b-build-1-decoy-he", firstExercise(.build), state: mid, decoys: 1)
    exerciseShot("14c-build-5-decoys-he", longestBuild(), state: mid, decoys: 5)
    exerciseShot("15-build-wrong-he", firstExercise(.build, skip: 1), state: mid, prepare: { a in a.placed = Array(a.bank.prefix(3)) }, checked: true)
    exerciseShot("16-type-he", firstExercise(.type), state: mid, prepare: { $0.text = "buna" })
    exerciseShot("17-type-diacritics-he", firstExercise(.type), state: mid, prepare: { a in
        a.text = AnswerChecker.fold(a.exercise.answer ?? "")
    }, checked: true)
    exerciseShot("18-match-he", firstExercise(.match), state: mid, prepare: { a in a.matchedPairs = [0]; a.pickedLeft = a.leftCards.first { $0.pair == 1 }?.id })
    exerciseShot("19-listen-he", firstExercise(.listen), state: mid)
    exerciseShot("20-speak-he", firstExercise(.speak, section: "in"), state: mid, prepare: { $0.text = "Sunt din Israel" })
    exerciseShot("21-speak-wrong-he", firstExercise(.speak, section: "in", skip: 1), state: mid, prepare: { $0.text = "nu stiu" }, checked: true)
    exerciseShot("22-civics-choice-en", firstExercise(.choice, section: "ro", skip: 2), state: midEn)

    if let lesson = content.orderedLessons.first, let unit = content.unitOfLesson[lesson.id] {
        let s = SessionSummary(kind: .lesson(id: lesson.id), title: lesson.title, xp: 24, accuracy: 0.92, seconds: 214, total: 12,
                               correctFirstTry: 11, maxCombo: 7, isPerfect: false, mistakes: Array(lesson.exercises.prefix(1)),
                               newAchievements: Array(Achievement.all.prefix(1)), stampUnit: nil, streak: 4, leveledUp: false)
        render("30-summary-he", state: mid, settle: 1.6) { SummaryView(summary: s, onContinue: {}, onReview: { _ in }) }
        var s2 = s
        s2.stampUnit = unit
        s2.isPerfect = true
        s2.mistakes = []
        s2.accuracy = 1
        render("31-summary-stamp-en", state: midEn, settle: 1.8) { SummaryView(summary: s2, onContinue: {}, onReview: { _ in }) }
    }

    render("40-mascots", state: mid, size: CGSize(width: 393, height: 300)) {
        HStack {
            ForEach(Array([Mascot.Mood.happy, .cheer, .thinking, .sad, .wink, .proud].enumerated()), id: \.offset) { _, m in
                Mascot(mood: m, size: 60)
            }
        }
    }

    extraShots(fresh: fresh, mid: mid, midEn: midEn, far: far)
}

/// Fuzzes the scripted tutor: random modes, random typed answers and quick replies. Any crash fails the run.
@MainActor
func tutorSelfTest() {
    var rng = SeededRandom(state: 99)
    let units = content.course.allUnits.map(\.id)
    var totalMessages = 0
    var finishedRounds = 0
    for seed in 1...120 {
        let state = makeState(lang: seed % 2 == 0 ? .he : .en, lessons: [0, 6, 40][seed % 3], seed: UInt64(seed))
        let engine = TutorEngine(state: state, seed: UInt64(seed), instant: true)
        let unit = units[Int.random(in: 0..<units.count, using: &rng)]
        let modes: [TutorMode] = [.interview, .weakSpots, .explain(unitId: unit), .quiz(unitId: unit), .dictionary]
        engine.start(modes[seed % modes.count])
        let chatsBefore = state.progress.tutorChats
        for _ in 0..<80 {
            let roll = Int.random(in: 0..<10, using: &rng)
            if roll < 5, let reply = engine.quickReplies.randomElement(using: &rng) {
                engine.tap(reply)
            } else {
                let texts = ["nu știu", "?", "hint", "Sunt din Israel", "Mă numesc Dan și am 40 de ani", "da", "mamă", "bună ziua", "אמא", "xyz", " ", "Locuiesc în Haifa cu familia mea"]
                engine.send(texts[Int.random(in: 0..<texts.count, using: &rng)])
            }
        }
        engine.finish()
        totalMessages += engine.messages.count
        if state.progress.tutorChats > chatsBefore { finishedRounds += 1 }
        engine.reset()
    }
    print("tutor self-test: 120 conversations, \(totalMessages) messages, \(finishedRounds) rounds counted, no crash")
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    if filter == "selftest" {
        tutorSelfTest()
    } else {
        runAll()
    }
}
