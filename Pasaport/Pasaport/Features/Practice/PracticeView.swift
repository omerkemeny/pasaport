import SwiftUI

/// Root of the "Practice" tab. One dominant piece — the mock interview, dressed as the passport cover —
/// then the other modes as a ruled list on a single sheet of paper, then a compact grid of topics.
struct PracticeView: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router

    @ScaledMetric(relativeTo: .body) private var scaled: CGFloat = 1

    /// Dynamic Type factor, clamped so the layout stays intact.
    private var k: CGFloat { min(max(scaled, 0.85), 1.4) }

    var body: some View {
        let pool = SessionBuilder.knownPool(state: state)
        let insights = state.insights
        let areaInsights = Dictionary(insights.areas.map { ($0.area, $0) }, uniquingKeysWith: { a, _ in a })
        let areas = SkillArea.allCases.filter { !state.content.exercises(inArea: $0).isEmpty }

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                if state.lessonsDone == 0 {
                    MascotSays(
                        text: state.t("התרגול בנוי מהשיעורים שסיימתם. עוד לא סיימתם אף שיעור? אין בעיה — בינתיים נתאמן על השיעורים הראשונים.",
                                      "Practice draws from the lessons you've finished. None yet? No problem — for now we'll practise the first lessons."),
                        mood: .wink, size: 64)
                }

                mockCover

                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: state.t("עוד דרכים לתרגל", "More ways to practise"))
                    modesSheet(pool: pool)
                }
                .padding(.top, 4)

                if !areas.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: state.t("תרגול לפי נושא", "Practice by topic"))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104 * k), spacing: 10)], spacing: 10) {
                            ForEach(areas) { area in
                                TopicTile(
                                    icon: area.icon,
                                    title: state.t(area.title),
                                    mastery: areaInsights[area]?.mastery ?? 0,
                                    levelText: areaInsights[area].map { state.t($0.level.title) } ?? state.t(StrengthLevel.new.title),
                                    accent: Theme.accent(for: area),
                                    k: k
                                ) {
                                    start(SessionBuilder.area(area, state: state))
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                }

                Spacer(minLength: 24)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .screenBackground()
    }

    // MARK: Header

    private var goalReached: Bool { state.progress.todayXP >= state.profile.dailyGoal }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.t("תרגול", "Practice"))
                    .font(.fun(28 * k, .heavy))
                    .foregroundStyle(Theme.text)
                Text(state.t("בלי הגבלה ובלי לחץ — כמה שבא לכם.", "No limits, no pressure — as much as you like."))
                    .font(.fun(15 * k, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Passport data field: caption above value.
            VStack(alignment: .leading, spacing: 2) {
                Text(goalReached ? state.t("היעד הושג", "Goal reached") : state.t("יעד יומי", "Daily goal"))
                    .font(.fun(12, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Image(systemName: goalReached ? "checkmark.seal.fill" : "bolt.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(goalReached ? Theme.green.ink : Theme.gold.ink)
                    Text("\(state.progress.todayXP)/\(state.profile.dailyGoal)")
                        .font(.fun(17, .bold))
                        .foregroundStyle(Theme.text)
                        .monospacedDigit()
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(state.t("נקודות היום: \(state.progress.todayXP) מתוך \(state.profile.dailyGoal)",
                                        "Today's XP: \(state.progress.todayXP) of \(state.profile.dailyGoal)"))
        }
    }

    // MARK: The cover: mock interview

    private var mockAvailable: Bool {
        state.content.exerciseIndex.values.contains { ex in
            ex.type == .speak || (state.content.area(ofSkill: ex.skill) == .civics && ex.type != .match)
        }
    }

    private var mockCountText: String {
        let n = state.progress.mockInterviews
        switch n {
        case 0: return state.t("עוד לא ניסיתם — הראשון הכי מרגש", "Not tried yet — the first is the most exciting")
        case 1: return state.t("סימולציה אחת מאחוריכם", "1 interview done")
        default: return state.t("\(n) סימולציות מאחוריכם", "\(n) interviews done")
        }
    }

    private var mockCover: some View {
        let enabled = mockAvailable
        let gold = enabled ? Theme.passport.onMain : Theme.lockedText
        return Button {
            guard enabled else { return }
            start(SessionBuilder.mockInterview(state: state))
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ROMÂNIA")
                            .font(.print(12, .bold))
                            .tracking(3.5)
                            .foregroundStyle(gold.opacity(0.8))
                            .environment(\.layoutDirection, .leftToRight)
                        Text(state.t("סימולציית ראיון", "Mock interview"))
                            .font(.fun(26 * k, .heavy))
                            .foregroundStyle(gold)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(enabled
                             ? state.t("שאלות אישיות ושאלות על רומניה — בדיוק כמו בראיון האמיתי.",
                                       "Personal questions plus questions about Romania — just like the real interview.")
                             : state.t("עדיין אין שאלות ראיון בתוכן הלימודי.", "There are no interview questions in the course yet."))
                            .font(.fun(15 * k, .medium))
                            .foregroundStyle(gold.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    ZStack {
                        Rosette(petals: 14, depth: 0.3, strands: 3)
                            .stroke(gold.opacity(0.9), lineWidth: 1)
                        Circle()
                            .strokeBorder(gold.opacity(0.7), lineWidth: 1)
                            .padding(17 * k)
                        Image(systemName: "mic.fill")
                            .font(.system(size: 24 * k, weight: .semibold))
                            .foregroundStyle(gold)
                    }
                    .frame(width: 92 * k, height: 92 * k)
                    .accessibilityHidden(true)
                }

                Rectangle()
                    .fill(gold.opacity(0.35))
                    .frame(height: 1)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                HStack(spacing: 10) {
                    Text(mockCountText)
                        .font(.fun(14 * k, .medium))
                        .foregroundStyle(gold.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if enabled {
                        HStack(spacing: 6) {
                            Text(state.t("להתחיל", "Start"))
                            Image(systemName: "chevron.forward")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .font(.fun(16 * k, .bold))
                        .foregroundStyle(Theme.passport.main)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.passport.onMain))
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .padding(18)
            // Gold foil frame stamped into the cover.
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(gold.opacity(0.45), lineWidth: 1)
                    .padding(7)
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(accent: Theme.passport, radius: 18, enabled: enabled))
        .disabled(!enabled)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Ruled sheet of modes

    private var reviewCount: Int {
        let now = Date()
        return state.progress.items.values.filter { $0.due <= now || ($0.wrong > 0 && $0.box < 4) }.count
    }

    private var emptyPoolReason: String {
        state.t("עדיין אין תרגילים זמינים בתוכן הלימודי.", "There are no exercises available in the course yet.")
    }

    private func modesSheet(pool: [Exercise]) -> some View {
        VStack(spacing: 0) {
            weakSpotsRow(pool: pool)
            RowRule()
            mixedRow(pool: pool)
            RowRule()
            listeningRow(pool: pool)
            RowRule()
            tutorRow
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .card(padding: 0)
    }

    private func weakSpotsRow(pool: [Exercise]) -> some View {
        let n = reviewCount
        let enabled = !pool.isEmpty
        let caption = state.t("לחזרה היום", "Due today")
        let value: String = n > 0 ? "\(min(n, 12))"
            : (state.lessonsDone == 0 ? state.t("אחרי השיעור הראשון", "After your first lesson") : state.t("הכול מעודכן", "All caught up"))
        return ModeRow(
            symbol: "scope",
            title: state.t("לחזק נקודות חלשות", "Fix my weak spots"),
            subtitle: enabled
                ? state.t("קודם הטעויות, ואחר כך מה שהגיע הזמן לחזור עליו.", "Your mistakes first, then whatever is due for review.")
                : emptyPoolReason,
            caption: caption, value: value,
            accent: Theme.orange, enabled: enabled, k: k
        ) {
            start(SessionBuilder.weakSpots(state: state))
        }
    }

    private func mixedRow(pool: [Exercise]) -> some View {
        let enabled = !pool.isEmpty
        return ModeRow(
            symbol: "shuffle",
            title: state.t("תרגול מעורב", "Mixed practice"),
            subtitle: enabled
                ? state.t("קצת מכל מה שלמדתם. סיבוב ועוד סיבוב — בלי סוף.", "A bit of everything you've learned. Round after round, no end.")
                : emptyPoolReason,
            caption: state.t("במאגר", "In the pool"),
            value: state.t("\(pool.count) תרגילים", "\(pool.count) exercises"),
            accent: Theme.blue, enabled: enabled, k: k
        ) {
            start(SessionBuilder.mixed(state: state))
        }
    }

    private func listeningRow(pool: [Exercise]) -> some View {
        let enabled = pool.contains { $0.type == .listen || SessionBuilder.listenVersion(of: $0) != nil }
        let caption: String
        let value: String
        var warn = false
        if !Speech.shared.hasRomanianVoice {
            caption = state.t("קול רומני", "Romanian voice")
            value = state.t("חסר — ראו בהגדרות", "Missing — see Settings")
            warn = true
        } else if let s = state.progress.modalities[Modality.listen.rawValue], s.attempts > 0 {
            let pct = Int((Insights.recentAccuracy(s) * 100).rounded())
            caption = state.t("דיוק לאחרונה", "Recent accuracy")
            value = "\(pct)%"
        } else {
            caption = state.t("דיוק", "Accuracy")
            value = state.t("עוד לא תורגל", "Not practised yet")
        }
        return ModeRow(
            symbol: "ear.fill",
            title: state.t("הבנת הנשמע", "Listening"),
            subtitle: enabled
                ? state.t("שומעים רומנית אמיתית ותופסים כל מילה.", "Hear real Romanian and catch every word.")
                : state.t("סיימו שיעור עם משפטים — ואז יהיה מה לשמוע.", "Finish a lesson with full sentences first — then there's something to listen to."),
            caption: caption, value: value, valueWarn: warn,
            accent: Theme.teal, enabled: enabled, k: k
        ) {
            start(SessionBuilder.listening(state: state))
        }
    }

    private var tutorRow: some View {
        let chats = state.progress.tutorChats
        return ModeRow(
            symbol: "bubble.left.and.bubble.right.fill",
            title: state.t("לדבר עם Râsu", "Talk to Râsu"),
            subtitle: state.t("משוחחים ברומנית ומתאמנים על שאלות הראיון, בקצב שלכם.", "Chat in Romanian and rehearse the interview questions at your own pace."),
            caption: state.t("שיחות", "Chats"),
            value: chats == 0 ? state.t("השיחה הראשונה מחכה", "Your first chat awaits") : "\(chats)",
            accent: Theme.purple, enabled: true, k: k
        ) {
            Feedback.tap()
            router.openTutor(.interview)
        }
    }

    // MARK: Actions

    private func start(_ plan: SessionPlan) {
        // A session without exercises must never open.
        guard !plan.exercises.isEmpty else { return }
        Feedback.tap()
        router.start(plan)
    }
}

// MARK: - Pieces

/// Pressed state of a row on a sheet: the paper darkens slightly under the finger.
private struct SheetRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Theme.cardAlt.opacity(configuration.isPressed ? 1 : 0))
    }
}

/// Hairline between rows, starting where the text starts.
private struct RowRule: View {
    var body: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .padding(.leading, 16 + 44 + 14)
            .accessibilityHidden(true)
    }
}

/// One practice mode as a ruled row: pictogram, title, one-line description, a small fact, chevron.
private struct ModeRow: View {
    var symbol: String
    var title: String
    var subtitle: String
    var caption: String
    var value: String
    var valueWarn: Bool = false
    var accent: Accent
    var enabled: Bool
    var k: CGFloat
    var action: () -> Void

    var body: some View {
        Button {
            guard enabled else { return }
            action()
        } label: {
            HStack(alignment: .top, spacing: 14) {
                GlyphTile(icon: symbol, accent: enabled ? accent : Theme.gray, size: 44)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.fun(17 * k, .bold))
                        .foregroundStyle(enabled ? Theme.text : Theme.lockedText)
                    Text(subtitle)
                        .font(.fun(14 * k, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(caption)
                            .font(.fun(12 * k, .medium))
                            .foregroundStyle(Theme.textSoft)
                        Text(value)
                            .font(.fun(14 * k, .bold))
                            .foregroundStyle(valueWarn ? Theme.orange.ink : (enabled ? accent.ink : Theme.lockedText))
                            .monospacedDigit()
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: enabled ? "chevron.forward" : "lock.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(enabled ? Theme.textSoft : Theme.lockedText)
                    .frame(height: 44)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(SheetRowStyle())
        .disabled(!enabled)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// One topic in the "Practice by topic" grid: an ink tile with the area pictogram inside a thin mastery ring.
private struct TopicTile: View {
    var icon: String
    var title: String
    var mastery: Double
    var levelText: String
    var accent: Accent
    var k: CGFloat
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ProgressRing(value: mastery, accent: accent, lineWidth: 3) {
                    IconGlyph(icon, size: 19 * k, weight: .semibold)
                        .foregroundStyle(accent.ink)
                }
                .frame(width: 50 * k, height: 50 * k)

                Text(title)
                    .font(.fun(14 * k, .bold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Text("\(Int((mastery * 100).rounded()))%")
                        .font(.fun(13 * k, .bold))
                        .foregroundStyle(accent.ink)
                        .monospacedDigit()
                        .environment(\.layoutDirection, .leftToRight)
                    Text(levelText)
                        .font(.fun(12 * k, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 14)
            .padding(.bottom, 10)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 132 * k)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(accent: accent, radius: 12, filled: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
