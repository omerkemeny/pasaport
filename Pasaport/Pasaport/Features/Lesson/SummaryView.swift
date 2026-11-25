import SwiftUI

/// End-of-session celebration: XP, accuracy, time, new stamp / achievements, and what to review.
struct SummaryView: View {
    @Environment(AppState.self) private var state
    let summary: SessionSummary
    var onContinue: () -> Void
    var onReview: ([Exercise]) -> Void

    @State private var shownXP = 0
    @State private var appeared = false

    /// A skip-ahead test that was not passed: no celebration, an honest "not yet".
    private var skipFailed: Bool { summary.skipPassed == false }

    private var mood: Mascot.Mood {
        if skipFailed { return .thinking }
        if summary.isPerfect { return .cheer }
        return summary.accuracy >= 0.6 ? .proud : .happy
    }

    private var title: String {
        if skipFailed { return state.t("עוד לא — את זה שווה ללמוד", "Not yet — this one is worth studying") }
        if summary.skipPassed == true {
            return summary.skippedUnits.count > 1
                ? state.t("קפצתם קדימה \(summary.skippedUnits.count) תחנות!", "You jumped \(summary.skippedUnits.count) stops ahead!")
                : state.t("עברתם! החותמת שלכם", "Passed! The stamp is yours")
        }
        if summary.stampUnit != nil { return state.t("חותמת חדשה בדרכון!", "New passport stamp!") }
        if summary.isPerfect { return state.t("מושלם! בלי אף טעות", "Perfect! No mistakes") }
        if case .mock = summary.kind { return state.t("הראיון הסתיים!", "Interview complete!") }
        if summary.accuracy >= 0.8 { return state.t("כל הכבוד!", "Great job!") }
        return state.t("סיימתם! ממשיכים להתאמן", "Done! Keep practicing")
    }

    private var sectionAccent: Accent {
        guard let unit = summary.stampUnit, let section = state.content.sectionOfUnit[unit.id] else { return Theme.blue }
        return Theme.accent(named: section.color)
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 20) {
                    Spacer(minLength: 12)
                    if let unit = summary.stampUnit {
                        StampSlam(unit: unit, accent: sectionAccent)
                            .padding(.top, 8)
                    } else {
                        Mascot(mood: mood, size: 150)
                    }

                    Text(title)
                        .font(.fun(27, .bold))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.center)
                    Text(state.t(summary.title))
                        .font(.fun(16, .semibold))
                        .foregroundStyle(Theme.textSoft)
                        .multilineTextAlignment(.center)

                    if let passed = summary.skipPassed {
                        Text(passed
                             ? state.t("השיעורים של התחנות האלה סומנו כמוכרים. תמיד אפשר לחזור ולתרגל אותם.",
                                       "The lessons of these stops now count as known. You can always go back and practice them.")
                             : state.t("כדי לדלג צריך 80% נכון. לא קרה כלום — השיעורים מחכים לכם, ואפשר לנסות שוב אחר כך.",
                                       "Skipping needs 80% correct. Nothing is lost — the lessons are waiting, and you can try again later."))
                            .font(.fun(14, .medium))
                            .foregroundStyle(Theme.textSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 10) {
                        statCard(icon: "bolt.fill", value: "+\(shownXP)", label: state.t("נקודות", "Points"), accent: Theme.gold)
                        statCard(icon: "target", value: "\(Int((summary.accuracy * 100).rounded()))%", label: state.t("דיוק", "Accuracy"), accent: Theme.green)
                        statCard(icon: "stopwatch", value: timeText, label: state.t("זמן", "Time"), accent: Theme.blue)
                    }
                    .environment(\.layoutDirection, .leftToRight)

                    HStack(spacing: 8) {
                        if summary.streak > 0 {
                            Chip(text: state.t("רצף של \(summary.streak) ימים", "\(summary.streak)-day streak"), accent: Theme.orange, icon: "flame.fill")
                        }
                        if summary.maxCombo >= 5 {
                            Chip(text: state.t("\(summary.maxCombo) נכונות ברצף", "\(summary.maxCombo) correct in a row"), accent: Theme.purple, icon: "bolt.fill")
                        }
                    }

                    if let unit = summary.stampUnit {
                        // Something to brag about in the study group's chat.
                        ShareLink(item: state.t("קיבלתי חותמת חדשה בדרכון הרומני שלי: \(unit.stamp) (\(unit.titleRo)). כבר \(state.stampsEarned.count) מתוך \(state.content.course.allUnits.count). Pașaport",
                                                "New stamp in my Romanian passport: \(unit.stamp) (\(unit.titleRo)). That is \(state.stampsEarned.count) of \(state.content.course.allUnits.count). Pașaport")) {
                            Label(state.t("לשתף עם הקבוצה", "Share with the group"), systemImage: "square.and.arrow.up")
                                .font(.fun(15, .heavy))
                                .padding(.horizontal, 18)
                                .frame(height: 44)
                        }
                        .buttonStyle(PressableStyle(accent: Theme.blue, radius: 14, ledge: 4, filled: false))
                    }

                    if summary.leveledUp {
                        Chip(text: state.t("עליתם לרמה \(state.progress.level)!", "Level \(state.progress.level) reached!"), accent: Theme.purple, icon: "arrow.up.forward.circle.fill")
                    }

                    if !summary.newAchievements.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(state.t("הישגים חדשים", "New achievements"))
                                .font(.fun(15, .heavy))
                                .foregroundStyle(Theme.textSoft)
                            ForEach(summary.newAchievements) { a in
                                HStack(spacing: 12) {
                                    GlyphTile(icon: a.icon, accent: Theme.gold, size: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(state.t(a.title)).font(.fun(16, .heavy)).foregroundStyle(Theme.text)
                                        Text(state.t(a.detail)).font(.fun(13, .medium)).foregroundStyle(Theme.textSoft)
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .card()
                    }

                    if !summary.mistakes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(state.t("שווה לחזור על", "Worth another look"))
                                .font(.fun(15, .heavy))
                                .foregroundStyle(Theme.textSoft)
                            ForEach(summary.mistakes.prefix(5)) { ex in
                                HStack(alignment: .top, spacing: 10) {
                                    IconGlyph(state.content.area(ofSkill: ex.skill).icon, size: 15).foregroundStyle(Theme.textSoft).frame(width: 22)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ex.shortLabel)
                                            .font(.fun(15, .bold))
                                            .foregroundStyle(Theme.text)
                                            .romanian()
                                        Text(state.t(state.content.skill(ex.skill).title))
                                            .font(.fun(12, .medium))
                                            .foregroundStyle(Theme.textSoft)
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .card()
                    }
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 20)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 16)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if !summary.mistakes.isEmpty {
                        BigButton(title: state.t("תרגול הטעויות", "Practice mistakes"), accent: Theme.blue, filled: false, icon: "arrow.counterclockwise") {
                            onReview(summary.mistakes)
                        }
                    }
                    BigButton(title: state.t("המשך", "Continue"), accent: Theme.green, action: onContinue)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 10)
                .background(Theme.card.ignoresSafeArea(edges: .bottom))
            }

            if !skipFailed, summary.isPerfect || summary.stampUnit != nil {
                ConfettiView(count: 50)
                    .ignoresSafeArea()
            }
        }
        .onAppear {
            if summary.stampUnit == nil {
                if summary.leveledUp { Feedback.levelUp() } else { Feedback.complete() }
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { appeared = true }
            countUp()
        }
    }

    private var timeText: String {
        let s = Int(summary.seconds.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func countUp() {
        let steps = min(summary.xp, 30)
        guard steps > 0 else { return }
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35 + Double(i) * 0.03) {
                shownXP = Int(Double(summary.xp) * Double(i) / Double(steps))
            }
        }
    }

    private func statCard(icon: String, value: String, label: String, accent: Accent) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.fun(12, .medium))
                .foregroundStyle(Theme.textSoft)
            HStack(spacing: 5) {
                IconGlyph(icon, size: 14, weight: .bold).foregroundStyle(accent.main)
                Text(value)
                    .font(.fun(22, .bold))
                    .foregroundStyle(Theme.text)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusSmall + 2, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusSmall + 2, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
    }
}
