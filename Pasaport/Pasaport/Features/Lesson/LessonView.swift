import SwiftUI

/// Full-screen player for any session (roadmap lesson, practice, mock interview).
struct LessonView: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let plan: SessionPlan
    /// Closes the player (the owner removes it from the screen).
    var onClose: () -> Void = {}
    /// Lets the summary screen start a follow-up session (e.g. "review mistakes"); the owner closes this one first.
    var onStartNext: (SessionPlan) -> Void = { _ in }

    @State private var session: LessonSession?
    @State private var answer: AnswerState?
    @State private var result: CheckResult?
    @State private var summary: SessionSummary?
    /// The opening page is on screen (title of the lesson, before the first question).
    @State private var intro = true
    /// The opening page is the "before you start" page: this lesson's new words and rule. It waits for the learner.
    @State private var primer = false
    /// The same page, reopened from inside the lesson.
    @State private var showWords = false
    @State private var confirmQuit = false
    @State private var showGuide = false
    @State private var comboPulse = false
    @State private var nudge = false
    @State private var shake: CGFloat = 0

    struct CheckResult: Equatable {
        var verdict: AnswerVerdict
        var missingGroups: [Int]
    }

    var body: some View {
        ZStack {
            PaperBackground().ignoresSafeArea()
            if let summary {
                SummaryView(summary: summary, onContinue: { onClose() }, onReview: { exercises in
                    onStartNext(SessionBuilder.review(exercises))
                })
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else if intro {
                // A breath before the first question: the lesson's title page, then the page turns.
                Group {
                    if primer, let lesson = planLesson, let unit = state.content.unitOfLesson[lesson.id],
                       let teach = state.content.glosses.teach(forLesson: lesson.id) {
                        // First time through a lesson: what it teaches, before anything is asked.
                        LessonPrimer(lesson: lesson, unit: unit, teach: teach, onStart: endIntro, onClose: onClose)
                    } else {
                        LessonIntro(plan: plan, resume: session.flatMap { s in s.resumedAtQuestion.map { ($0, s.queue.count) } })
                            .contentShape(Rectangle())
                            .onTapGesture { endIntro() }
                    }
                }
                .transition(reduceMotion ? .opacity : .pageTurn)
            } else if let session, let answer {
                player(session: session, answer: answer)
                    .transition(reduceMotion ? .opacity : .pageTurn)
            } else {
                ProgressView()
            }
        }
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        .onAppear(perform: start)
        .onDisappear { Speech.shared.stop() }
        .alert(state.t("לצאת מהשיעור?", "Quit the lesson?"), isPresented: $confirmQuit) {
            Button(state.t("להמשיך ללמוד", "Keep learning"), role: .cancel) {}
            if keepsPlace {
                Button(state.t("לצאת", "Leave")) { onClose() }
            } else {
                Button(state.t("לצאת", "Quit"), role: .destructive) { onClose() }
            }
        } message: {
            Text(keepsPlace
                 ? state.t("המקום שלכם נשמר. בפעם הבאה ממשיכים מאותה שאלה.", "Your place is saved. Next time you continue from the same question.")
                 : state.t("התרגול הזה לא יישמר להמשך.", "This practice round will not be kept for later."))
        }
        .sheet(isPresented: $showGuide) {
            if let unit = currentUnit {
                GuideSheet(unit: unit)
                    .environment(state)
            }
        }
        .sheet(isPresented: $showWords) {
            if let lesson = planLesson, let unit = state.content.unitOfLesson[lesson.id],
               let teach = state.content.glosses.teach(forLesson: lesson.id) {
                LessonPrimer(lesson: lesson, unit: unit, teach: teach, onStart: nil, onClose: { showWords = false })
                    .environment(state)
                    .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
            }
        }
    }

    /// The roadmap lesson this session plays, if it is one.
    private var planLesson: Lesson? {
        guard case .lesson(let id) = plan.kind else { return nil }
        return state.content.lessonIndex[id]
    }

    /// A roadmap lesson remembers where it was left; practice rounds, tests and interviews start fresh.
    private var keepsPlace: Bool {
        if case .lesson = plan.kind { return true }
        return false
    }

    private var currentUnit: CourseUnit? {
        guard let ex = answer?.exercise, let lessonId = state.content.lessonOfExercise[ex.id.components(separatedBy: "#")[0]] else { return nil }
        return state.content.unitOfLesson[lessonId]
    }

    private func start() {
        guard session == nil else { return }
        Feedback.apply(profile: state.profile)
        let s = LessonSession(plan: plan, state: state)
        session = s
        if let ex = s.current {
            answer = makeAnswer(ex, session: s)
            // A lesson opened for the first time starts on its "before you start" page, which waits for
            // the learner. Replays and lessons picked up in the middle get the short title page.
            if let lesson = planLesson, s.resumedAtQuestion == nil, !state.isLessonDone(lesson.id),
               state.content.glosses.teach(forLesson: lesson.id) != nil {
                primer = true
            }
            // The sound lands while the booklet is still opening; the first question follows the title page.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { Feedback.start() }
            if !primer {
                DispatchQueue.main.asyncAfter(deadline: .now() + LessonIntro.duration) { endIntro() }
            }
        } else {
            intro = false
            summary = s.finish()
        }
    }

    /// Turns the title page over to the first question. Safe to call twice (timer and tap).
    private func endIntro() {
        guard intro else { return }
        withAnimation(.easeInOut(duration: 0.5)) { intro = false }
        // The title page does not count toward the time spent on the first question.
        session?.markExerciseStart()
    }

    private func makeAnswer(_ ex: Exercise, session: LessonSession) -> AnswerState {
        let a = AnswerState(exercise: ex, content: state.content)
        a.allowsHints = !session.isTest
        return a
    }

    // MARK: Player

    private func player(session: LessonSession, answer: AnswerState) -> some View {
        VStack(spacing: 0) {
            topBar(session: session, answer: answer)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if session.isTest {
                        Chip(text: state.t("מבחן דילוג · בלי רמזים · עוברים ב־80%", "Skip test · no hints · 80% to pass"),
                             accent: Theme.burgundy, icon: "checkmark.seal")
                    }
                    if session.isRetry {
                        Chip(text: state.t("ניסיון נוסף", "Second chance"), accent: Theme.orange, icon: "arrow.triangle.2.circlepath")
                    }
                    ExerciseBody(answer: answer, locked: result != nil, onAutoSubmit: check)
                        .modifier(Shake(animatableData: shake))
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
                .id(session.index)
                // Each exercise is a new page of the booklet.
                .transition(reduceMotion ? .opacity : .pageTurn)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar(session: session, answer: answer)
        }
    }

    private func topBar(session: LessonSession, answer: AnswerState) -> some View {
        HStack(spacing: 12) {
            Button {
                if session.index == 0 && result == nil { onClose() } else { confirmQuit = true }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.textSoft)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.t("סגירה", "Close"))

            FunProgressBar(value: session.fraction, accent: Theme.green, height: 8)

            if session.combo >= 2 {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill").font(.system(size: 14, weight: .bold))
                    Text("\(session.combo)").font(.fun(15, .bold)).monospacedDigit()
                }
                .foregroundStyle(Theme.orange.ink)
                .scaleEffect(comboPulse ? 1.2 : 1)
                .transition(.scale.combined(with: .opacity))
            }

            // Page number, as in the corner of a passport page.
            Text("\(min(session.index + 1, session.queue.count))/\(session.queue.count)")
                .font(.print(14, .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.textSoft)
                .environment(\.layoutDirection, .leftToRight)

            // This lesson's words and rule, one tap away at any point (not during a test).
            if !session.isTest, let lesson = planLesson, state.content.glosses.teach(forLesson: lesson.id) != nil {
                Button { showWords = true } label: {
                    Image(systemName: "text.book.closed")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.blue.ink)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.t("המילים של השיעור", "This lesson's words"))
            }

        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func bottomBar(session: LessonSession, answer: AnswerState) -> some View {
        if let result {
            FeedbackPanel(exercise: answer.exercise, answer: answer, result: result, hasGuide: currentUnit != nil,
                          onGuide: { showGuide = true }, onContinue: next)
                .transition(.move(edge: .bottom))
        } else if answer.exercise.type != .match {
            VStack(spacing: 0) {
                if nudge {
                    HStack(spacing: 10) {
                        Mascot(mood: .thinking, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.t("כמעט! עוד ניסיון אחד", "Almost! One more try"))
                                .font(.fun(16, .heavy))
                                .foregroundStyle(Theme.orange.ink)
                            Text(state.t("הוספתי רמז למעלה. מה צריך לשנות?", "I added a hint above. What needs to change?"))
                                .font(.fun(14, .medium))
                                .foregroundStyle(Theme.text)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Theme.orange.soft)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                Rectangle().fill(Theme.line).frame(height: 2)
                HStack(spacing: 10) {
                    if answer.exercise.type == .type || answer.exercise.type == .build || (answer.exercise.type == .listen && !answer.usesOptions) {
                        Button {
                            // Skipping counts as a miss and reveals the answer.
                            answer.text = ""
                            answer.placed = []
                            apply(AnswerState.Graded(verdict: .wrong), allowRetry: false)
                        } label: {
                            Text(state.t("לא יודע/ת", "I don't know"))
                                .font(.fun(14, .heavy))
                                .padding(.horizontal, 14)
                                .frame(height: 52)
                        }
                        .buttonStyle(PressableStyle(accent: Theme.blue, filled: false))
                    }
                    BigButton(title: state.t("בדיקה", "Check"), accent: Theme.green, enabled: answer.canCheck, action: check)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 10)
            }
            .background(Theme.card.ignoresSafeArea(edges: .bottom))
        }
    }

    // MARK: Flow

    private func check() {
        guard let answer, result == nil else { return }
        apply(answer.grade())
    }

    /// Tutor-style second chance: the first miss on a "produce it yourself" exercise gives a hint and
    /// another try instead of the answer. The miss is still recorded for the learner's statistics.
    private func offersSecondChance(_ answer: AnswerState, session: LessonSession) -> Bool {
        guard !answer.retried, !session.isRetry, !session.isTest else { return false }
        switch answer.exercise.type {
        case .type, .build: return true
        case .listen: return !answer.usesOptions
        case .speak: return !answer.revealedModel
        case .choice, .cloze, .match: return false
        }
    }

    private func apply(_ graded: AnswerState.Graded, allowRetry: Bool = true) {
        guard let session, let answer, result == nil else { return }
        let correct = graded.verdict.isCorrect
        if !correct, allowRetry, offersSecondChance(answer, session: session) {
            answer.retried = true
            session.noteMissBeforeRetry(given: answer.givenText(lang: state.lang))
            Feedback.wrong()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                answer.revealHint()
                nudge = true
            }
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
            return
        }
        nudge = false
        session.submit(correct: correct, given: answer.givenText(lang: state.lang))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            result = CheckResult(verdict: graded.verdict, missingGroups: graded.missingGroups)
        }
        if correct {
            Feedback.correct(combo: session.combo)
            withAnimation(.spring(response: 0.25, dampingFraction: 0.4)) { comboPulse = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { withAnimation { comboPulse = false } }
        } else {
            Feedback.wrong()
        }
        // Hearing the right Romanian after answering is opt-in; otherwise it waits behind the speaker in the panel.
        if state.profile.speakAnswers, let spoken = answer.exercise.spokenAnswer {
            // Dropped if the learner moves on (or taps another speaker) before the pause is over.
            Speech.shared.speak(spoken, after: correct ? 0.75 : 0.9)
        }
    }

    private func next() {
        // Ignore a second tap that lands during the panel's exit animation.
        guard let session, result != nil, summary == nil else { return }
        // Nothing from this question may be heard on the next one: stops audio that is playing or still pending.
        Speech.shared.stop()
        session.advance()
        if let ex = session.current {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                result = nil
                nudge = false
                answer = makeAnswer(ex, session: session)
            }
            session.markExerciseStart()
        } else {
            let s = session.finish()
            withAnimation(.easeInOut(duration: 0.35)) {
                result = nil
                summary = s
            }
        }
    }
}

// MARK: - Feedback panel

/// Slides up after checking: verdict, the right answer, and — tutor style — *why*.
struct FeedbackPanel: View {
    @Environment(AppState.self) private var state
    let exercise: Exercise
    let answer: AnswerState
    let result: LessonView.CheckResult
    var hasGuide: Bool
    var onGuide: () -> Void
    var onContinue: () -> Void

    private var correct: Bool { result.verdict.isCorrect }
    private var accent: Accent { correct ? Theme.green : Theme.red }

    private static let praiseHe = ["מעולה!", "כל הכבוד!", "בול!", "יפה מאוד!", "Bravo!", "Foarte bine!", "Excelent!", "Perfect!"]
    private static let praiseEn = ["Great!", "Nicely done!", "Spot on!", "Well done!", "Bravo!", "Foarte bine!", "Excelent!", "Perfect!"]
    private static let consoleHe = ["לא נורא", "עוד לא", "ננסה שוב", "לא הפעם"]
    private static let consoleEn = ["Not quite", "Not yet", "Let's retry", "Not this time"]

    private var headline: String {
        let seed = abs(exercise.id.hashValue)
        switch result.verdict {
        case .correct:
            let list = state.lang == .he ? Self.praiseHe : Self.praiseEn
            return list[seed % list.count]
        case .correctNoDiacritics: return state.t("נכון! שימו לב לסימנים", "Correct! Mind the accents")
        case .almost: return state.t("נכון, עם שגיאת הקלדה קטנה", "Correct, with a small typo")
        case .wrong:
            let list = state.lang == .he ? Self.consoleHe : Self.consoleEn
            return list[seed % list.count]
        }
    }

    /// The right answer in Romanian (nil when the options already show it).
    private var solution: String? {
        switch exercise.type {
        case .choice:
            if correct { return nil }
            return answer.options.first(where: answer.isCorrectOption).map { $0(state.lang) }
        case .cloze:
            guard let ro = exercise.ro, let a = exercise.answer else { return nil }
            return ro.replacingOccurrences(of: "___", with: a)
        case .build: return exercise.answer
        case .type:
            if let ro = exercise.ro, let a = exercise.answer {
                return ro.replacingOccurrences(of: "___", with: a)
            }
            return exercise.answer
        case .listen: return answer.usesOptions ? nil : exercise.ro
        case .speak: return answer.revealedModel ? nil : exercise.model
        case .match: return nil
        }
    }

    private var solutionIsRomanian: Bool {
        if exercise.type == .choice, let opt = answer.options.first(where: answer.isCorrectOption) { return opt.he == opt.en }
        return true
    }

    private var showSolution: Bool {
        guard solution != nil else { return false }
        if !correct { return true }
        // Even when right, show the canonical spelling after a typo / missing diacritics, and the model for open answers.
        return result.verdict != .correct || exercise.type == .speak
    }

    /// The word on the verdict stamp. Romanian on purpose: three more words learned for free.
    private var stampWord: String {
        switch result.verdict {
        case .correct, .correctNoDiacritics: return "CORECT"
        case .almost: return "APROAPE"
        case .wrong: return "NU ÎNCĂ"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                InkStamp(text: stampWord, accent: accent, size: 17, tilt: correct ? -6 : 5)
                    .stampIn()
                Text(headline)
                    .font(.fun(16, .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                // When the answer is right the sentence is not repeated below, so its speaker sits here.
                if !showSolution, let spoken = exercise.spokenAnswer {
                    Button { Speech.shared.speak(spoken) } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(accent.main)
                            .frame(width: 40, height: 36)
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.lineStrong, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(state.t("השמעת המשפט", "Play the sentence"))
                }
                if hasGuide {
                    Button(action: onGuide) {
                        Label(state.t("הסבר", "Guide"), systemImage: "book")
                            .font(.fun(13, .semibold))
                            .foregroundStyle(Theme.blue.ink)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.lineStrong, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if showSolution, let solution {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(solutionLabel)
                                .font(.fun(13, .heavy))
                                .foregroundStyle(accent.ink.opacity(0.8))
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                if solutionIsRomanian && state.lang.isRTL { Spacer(minLength: 0) }
                                if solutionIsRomanian {
                                    // The right sentence, with its word notes (shown under the word: the panel has no room above).
                                    GlossedText(solution, store: state.content.glosses, font: .print(19, .bold), color: accent.ink,
                                                firstTime: false, noteBelow: true)
                                        .fixedSize(horizontal: false, vertical: true)
                                } else {
                                    Text(solution)
                                        .font(.fun(18, .bold))
                                        .foregroundStyle(accent.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                if solutionIsRomanian {
                                    Button { Speech.shared.speak(solution) } label: {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(accent.main)
                                    }
                                    .buttonStyle(.plain)
                                }
                                if !(solutionIsRomanian && state.lang.isRTL) { Spacer(minLength: 0) }
                            }
                            .environment(\.layoutDirection, solutionIsRomanian ? .leftToRight : (state.lang.isRTL ? .rightToLeft : .leftToRight))
                            if exercise.type == .speak, let tr = exercise.modelTr {
                                Text(state.t(tr)).font(.fun(14, .medium)).foregroundStyle(accent.ink.opacity(0.85))
                            } else if exercise.type == .build || exercise.type == .listen, let tr = exercise.tr, !correct || exercise.type == .listen {
                                Text(state.t(tr)).font(.fun(14, .medium)).foregroundStyle(accent.ink.opacity(0.85))
                            }
                        }
                    }
                    if exercise.type == .speak, !correct, !answer.revealedModel, !result.missingGroups.isEmpty, let kw = exercise.keywords {
                        let missing = result.missingGroups.compactMap { kw.indices.contains($0) ? kw[$0].first?.replacingOccurrences(of: "*", with: "…") : nil }
                        Text(state.t("חסר בתשובה: ", "Missing in your answer: ") + missing.joined(separator: ", "))
                            .font(.fun(14, .bold))
                            .foregroundStyle(accent.ink)
                    }
                    if let explain = exercise.explain {
                        HStack(alignment: .top, spacing: 8) {
                            Mascot(mood: correct ? .wink : .thinking, size: 48)
                            Text(state.rich(explain, tint: accent.ink))
                                .font(.fun(16, .medium))
                                .foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.cardAlt))
                    }
                }
            }
            .frame(maxHeight: 190)
            .fixedSize(horizontal: false, vertical: true)

            BigButton(title: state.t("המשך", "Continue"), accent: accent, action: onContinue)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 10)
        .background(
            // A sheet of paper slid over the page, with a rule of ink along its top edge.
            Theme.card
                .overlay(alignment: .top) { Rectangle().fill(accent.main).frame(height: 3) }
                .shadow(color: Theme.text.opacity(0.12), radius: 12, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private var solutionLabel: String {
        if exercise.type == .speak { return state.t("תשובה לדוגמה", "Sample answer") }
        return state.t("התשובה הנכונה", "Correct answer")
    }
}

// MARK: - Unit guide sheet

/// The unit's mini-lesson (grammar notes, examples, tables).
struct GuideSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let unit: CourseUnit

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    MascotSays(text: state.t("הנה מה שחשוב לדעת ביחידה הזאת:", "Here is what matters in this unit:"), mood: .happy, size: 70)
                    ForEach(unit.guide) { card in
                        GuideCardView(card: card)
                    }
                }
                .padding(18)
            }
            .screenBackground()
            .navigationTitle(unit.titleRo)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(state.t("סגירה", "Done")) { dismiss() }.font(.fun(16, .bold))
                }
            }
        }
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
    }
}

struct GuideCardView: View {
    @Environment(AppState.self) private var state
    let card: GuideCard

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(state.t(card.title))
                .font(.fun(18, .heavy))
                .foregroundStyle(Theme.text)
            Text(state.rich(card.body))
                .font(.fun(16, .medium))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            if let table = card.table, table.count > 1 {
                VStack(spacing: 0) {
                    ForEach(Array(table.enumerated()), id: \.offset) { r, row in
                        HStack(spacing: 0) {
                            ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                                Text(GuideTable.cell(cell, lang: state.lang))
                                    .font(.fun(14, r == 0 ? .heavy : .semibold))
                                    .foregroundStyle(r == 0 ? Theme.blue.ink : Theme.text)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 7)
                            }
                        }
                        .background(r == 0 ? Theme.blue.soft : (r % 2 == 0 ? Theme.cardAlt.opacity(0.5) : Color.clear))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.line, lineWidth: 1.5))
            }
            if let examples = card.examples, !examples.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(examples.enumerated()), id: \.offset) { _, e in
                        HStack(alignment: .top, spacing: 10) {
                            Button { Speech.shared.speak(e.ro) } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(Theme.blue.main)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill(Theme.blue.soft))
                            }
                            .buttonStyle(.plain)
                            VStack(alignment: .leading, spacing: 2) {
                                GlossedText(e.ro, store: state.content.glosses, font: .fun(16, .bold), firstTime: false)
                                Text(state.t(e.tr)).font(.fun(14, .medium)).foregroundStyle(Theme.textSoft)
                            }
                            Spacer(minLength: 0)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// Guide tables are authored once for both languages; bilingual cells are written "עברית / English".
enum GuideTable {
    /// Picks the interface language's half of a bilingual cell; Romanian cells pass through unchanged.
    static func cell(_ raw: String, lang: AppLang) -> String {
        let parts = raw.components(separatedBy: " / ")
        func hasHebrew(_ s: String) -> Bool { s.unicodeScalars.contains { (0x0590...0x05FF).contains($0.value) } }
        if parts.count == 2, hasHebrew(parts[0]) != hasHebrew(parts[1]) {
            let he = hasHebrew(parts[0]) ? parts[0] : parts[1]
            let en = hasHebrew(parts[0]) ? parts[1] : parts[0]
            return lang == .he ? AppState.rtl(he) : en
        }
        return lang == .he ? AppState.rtl(raw) : raw
    }
}

extension Exercise {
    /// The whole Romanian sentence of the right answer, for the speaker shown after checking
    /// (nil where the exercise has no sentence of its own to say).
    var spokenAnswer: String? {
        switch type {
        case .cloze:
            guard let ro, let answer else { return nil }
            return ro.replacingOccurrences(of: "___", with: answer)
        case .build: return answer
        case .type:
            if let ro, let answer { return ro.replacingOccurrences(of: "___", with: answer) }
            return answer
        case .speak: return model
        case .choice, .listen, .match: return nil
        }
    }
}

// MARK: - Opening page

/// The title page a session opens on: its emblem is drawn in, the title settles, and after a moment
/// the page turns to the first question. Nothing is asked and nothing is spoken here.
struct LessonIntro: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let plan: SessionPlan
    /// Set when the lesson is picked up where it was left: (question to continue from, questions in all).
    var resume: (question: Int, of: Int)? = nil

    /// How long the page stays before it turns by itself (a tap turns it sooner).
    static let duration: TimeInterval = 1.7

    @State private var drawn = false
    @State private var settled = false

    private var unit: CourseUnit? {
        guard case .lesson(let id) = plan.kind else { return nil }
        return state.content.unitOfLesson[id]
    }

    private var accent: Accent {
        if let unit, let section = state.content.sectionOfUnit[unit.id] { return Theme.accent(named: section.color) }
        switch plan.kind {
        case .mock: return Theme.burgundy
        case .skip: return Theme.gold
        default: return Theme.blue
        }
    }

    private var icon: String {
        if let unit { return unit.icon }
        switch plan.kind {
        case .mock: return "mic.fill"
        case .skip: return "forward.end.fill"
        default: return "arrow.triangle.2.circlepath"
        }
    }

    private var caption: String {
        switch plan.kind {
        case .lesson(let id):
            guard let unit, let n = unit.lessons.firstIndex(where: { $0.id == id }) else { return state.t("שיעור", "Lesson") }
            return state.t("שיעור \(n + 1) מתוך \(unit.lessons.count)", "Lesson \(n + 1) of \(unit.lessons.count)")
        case .practice: return state.t("תרגול", "Practice")
        case .mock: return state.t("ראיון לדוגמה", "Practice interview")
        case .skip: return state.t("מבחן דילוג", "Skip test")
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Rosette(petals: 16, depth: 0.2, strands: 3)
                    .trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(accent.main.opacity(0.8), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                    .rotationEffect(.degrees(drawn ? 0 : -24))
                Circle()
                    .fill(accent.soft)
                    .padding(26)
                    .scaleEffect(settled ? 1 : 0.6)
                    .opacity(settled ? 1 : 0)
                IconGlyph(icon, size: 40, weight: .semibold)
                    .foregroundStyle(accent.ink)
                    .scaleEffect(settled ? 1 : 0.5)
                    .opacity(settled ? 1 : 0)
            }
            .frame(width: 148, height: 148)

            VStack(spacing: 8) {
                Text(caption)
                    .font(.fun(14, .semibold))
                    .foregroundStyle(accent.ink)
                    .monospacedDigit()
                if let unit {
                    Text(unit.titleRo)
                        .font(.print(30, .bold))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.center)
                        .environment(\.layoutDirection, .leftToRight)
                }
                Text(state.t(plan.title))
                    .font(unit == nil ? .fun(26, .bold) : .fun(17, .medium))
                    .foregroundStyle(unit == nil ? Theme.text : Theme.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : 10)

            HStack(spacing: 8) {
                Perforation().frame(width: 44)
                Text(resume.map { state.t("ממשיכים משאלה \($0.question) מתוך \($0.of)", "Continuing from question \($0.question) of \($0.of)") }
                     ?? state.t("\(plan.exercises.count) שאלות", "\(plan.exercises.count) questions"))
                    .font(.fun(13, resume == nil ? .medium : .semibold))
                    .foregroundStyle(resume == nil ? Theme.textSoft : accent.ink)
                    .monospacedDigit()
                    .fixedSize()
                Perforation().frame(width: 44)
            }
            .opacity(settled ? 1 : 0)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .onAppear {
            if reduceMotion {
                drawn = true
                withAnimation(.easeOut(duration: 0.3)) { settled = true }
            } else {
                withAnimation(.easeOut(duration: 0.9)) { drawn = true }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.72).delay(0.22)) { settled = true }
            }
        }
    }
}
