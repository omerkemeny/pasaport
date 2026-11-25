import SwiftUI

/// Root of the "Progress" tab, composed like the learner's own passport: the identity page first,
/// then interview readiness on the burgundy cover, the week, strengths, skill areas, stamps,
/// achievements and the report for the teacher.
struct ProgressTabView: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            let insights = state.insights
            ScrollView {
                VStack(spacing: 26) {
                    IdentityPage(onSettings: { showSettings = true })
                    if state.profile.isTeacher {
                        TeacherEntryRow()
                    }
                    ReadinessHero(insights: insights)
                    WeekSection()
                    StrengthsSection(insights: insights)
                    AreasSection(insights: insights)
                    VStack(spacing: 12) {
                        SectionTitle(text: state.t("איך אתם עונים", "How you answer"))
                        InsightModalityBars(rows: InsightModalityBars.rows(from: insights))
                            .card()
                    }
                    if !insights.missed.isEmpty {
                        MostMissedSection(missed: Array(insights.missed.prefix(8)))
                    }
                    PassportPreview()
                    AchievementsSection()
                    ShareWithTeacherSection()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .revealScrollArea()
            .screenBackground()
            .navigationTitle(state.t("ההתקדמות שלי", "My progress"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environment(state)
                    .environment(router)
                    .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
            }
            .task { state.refreshAchievements() }
        }
    }
}

// MARK: - 1. Identity page

/// The photo page of the learner's passport: seal portrait, data fields, and the machine-readable zone.
private struct IdentityPage: View {
    @Environment(AppState.self) private var state
    @Environment(\.layoutDirection) private var direction
    var onSettings: () -> Void

    var body: some View {
        let p = state.progress
        let lp = p.levelProgress
        let hasName = !p.profile.name.isEmpty
        let name = hasName ? p.profile.name : state.t("לומד/ת חדש/ה", "New learner")
        let stamps = state.stampsEarned.count
        let total = state.content.course.allUnits.count
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Pașaport")
                            .font(.print(20, .bold))
                            .foregroundStyle(Theme.burgundy.ink)
                            .romanian()
                        Text(state.t("דף הזהות", "Identity page"))
                            .font(.fun(13, .medium))
                            .foregroundStyle(Theme.textSoft)
                    }
                    Spacer(minLength: 0)
                    Button(action: onSettings) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(PressableStyle(accent: Theme.blue, radius: 12, filled: false))
                    .accessibilityLabel(state.t("הגדרות", "Settings"))
                }

                HStack(alignment: .top, spacing: 16) {
                    portrait(name: hasName ? p.profile.name : "?", key: p.profile.avatar)
                    VStack(alignment: .leading, spacing: 12) {
                        PassportField(caption: state.t("שם", "Name"), value: name, size: 24)
                        Hairline()
                        FieldGrid(fields: [
                            FieldSpec(caption: state.t("רמה", "Level"), value: "\(p.level)"),
                            FieldSpec(caption: state.t("רצף", "Streak"), value: state.t("\(p.streak()) ימים", "\(p.streak()) days")),
                            FieldSpec(caption: state.t("זמן לימוד", "Study time"), value: InsightsKit.duration(p.totalSeconds, lang: state.lang)),
                            FieldSpec(caption: state.t("חותמות", "Stamps"), value: "\(stamps)/\(total)"),
                        ], columns: 2, size: 18)
                    }
                }

                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(state.t("עוד \(lp.need - lp.into) נקודות לרמה \(p.level + 1)", "\(lp.need - lp.into) XP to level \(p.level + 1)"))
                            .font(.fun(13, .medium))
                            .foregroundStyle(Theme.textSoft)
                        Spacer(minLength: 4)
                        Text("\(lp.into)/\(lp.need)")
                            .font(.fun(13, .semibold))
                            .foregroundStyle(Theme.text)
                            .monospacedDigit()
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    InkBar(value: Double(lp.into) / Double(max(lp.need, 1)), accent: Theme.burgundy, height: 5)
                }
            }
            .padding(16)

            // Machine-readable zone, the passport's own vernacular — built from the learner's real numbers.
            Text(InsightsKit.mrzLine(name: p.profile.name, level: p.level, xp: p.xp, stamps: stamps, width: 38))
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.text.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.cardAlt)
                .overlay(alignment: .top) { Hairline() }
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)
        }
        .background(alignment: .bottomTrailing) {
            // Security rosette printed into the page corner, half of it off the sheet.
            Rosette(petals: 18, depth: 0.26, strands: 4)
                .stroke(Theme.guilloche.opacity(0.5), lineWidth: 0.6)
                .frame(width: 240, height: 240)
                .offset(x: direction == .rightToLeft ? -110 : 110, y: 70)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .card(padding: 0)
    }

    private func portrait(name: String, key: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.cardAlt)
            Rosette(petals: 10, depth: 0.3, strands: 3)
                .stroke(Theme.guilloche, lineWidth: 0.6)
                .padding(6)
            SealAvatar(name: name, key: key, size: 66)
        }
        .frame(width: 94, height: 118)
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.lineStrong, lineWidth: 1))
    }
}

// MARK: - Teacher entry

private struct TeacherEntryRow: View {
    @Environment(AppState.self) private var state

    var body: some View {
        NavigationLink {
            TeacherView()
        } label: {
            HStack(spacing: 14) {
                GlyphTile(icon: "person.wave.2.fill", accent: Theme.blue, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.t("לוח המורה", "Teacher dashboard"))
                        .font(.fun(17, .bold))
                        .foregroundStyle(Theme.text)
                    Text(state.reports.isEmpty
                         ? state.t("ייבוא דוחות מהתלמידים", "Import your students' reports")
                         : state.t("\(state.reports.count) דוחות של תלמידים", "\(state.reports.count) student reports"))
                        .font(.fun(14, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textSoft)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card(padding: 0)
    }
}

// MARK: - 2. Interview readiness (the cover)

private struct ReadinessHero: View {
    @Environment(AppState.self) private var state
    var insights: Insights
    @State private var revealed = false

    var body: some View {
        let r = insights.readiness
        let completion = state.courseProgress
        let mastery = insights.areas.isEmpty ? 0 : insights.areas.map(\.overallMastery).reduce(0, +) / Double(insights.areas.count)
        let foil = Theme.burgundy.onMain
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 18) {
                ZStack {
                    InkRing(value: revealed ? r : 0, ink: Theme.gold.main, track: foil.opacity(0.16), lineWidth: 7)
                    Rosette(petals: 14, depth: 0.22, strands: 2)
                        .stroke(foil.opacity(0.13), lineWidth: 0.7)
                        .padding(14)
                    VStack(spacing: 0) {
                        CountingPercent(value: revealed ? r : 0)
                            .font(.fun(38, .heavy))
                            .foregroundStyle(foil)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(state.t("מוכנות", "ready"))
                            .font(.fun(13, .medium))
                            .foregroundStyle(foil.opacity(0.75))
                    }
                    .padding(.horizontal, 16)
                }
                .frame(width: 134, height: 134)

                VStack(alignment: .leading, spacing: 6) {
                    Text(state.t("מוכנות לראיון", "Interview readiness"))
                        .font(.fun(15, .semibold))
                        .foregroundStyle(foil.opacity(0.78))
                    Text(verdict(r))
                        .font(.fun(20, .bold))
                        .foregroundStyle(foil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            Hairline(color: foil.opacity(0.2))

            VStack(spacing: 16) {
                component(title: state.t("התקדמות במסלול", "Roadmap completed"),
                          detail: state.t("\(state.lessonsDone) מתוך \(state.content.totalLessons) שיעורים", "\(state.lessonsDone) of \(state.content.totalLessons) lessons"),
                          value: completion)
                component(title: state.t("שליטה בחומר", "Skill mastery"),
                          detail: state.t("ממוצע בכל תחומי המיומנות", "Average across all skill areas"),
                          value: mastery)
            }

            Text(state.t("המוכנות מורכבת חצי מהשיעורים שסיימתם וחצי מרמת השליטה שלכם.",
                         "Readiness is half lessons completed and half how well you know the material."))
                .font(.fun(13, .regular))
                .foregroundStyle(foil.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background {
            ZStack(alignment: .bottomLeading) {
                Theme.burgundy.main
                Rosette(petals: 20, depth: 0.25, strands: 4)
                    .stroke(Theme.gold.main.opacity(0.12), lineWidth: 0.7)
                    .frame(width: 300, height: 300)
                    .offset(x: -110, y: 120)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        // Gold-foil frame pressed into the cover.
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius - 4, style: .continuous)
                .strokeBorder(Theme.gold.main.opacity(0.45), lineWidth: 1)
                .padding(5)
        )
        .shadow(color: Theme.burgundy.shadow.opacity(0.35), radius: 0, x: 0, y: 3)
        .revealOnScroll($revealed, animation: .easeOut(duration: 0.8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(state.t("מוכנות לראיון", "Interview readiness")): \(InsightsKit.pct(r)). \(verdict(r))")
        .accessibilityValue("\(state.t("התקדמות במסלול", "Roadmap completed")) \(InsightsKit.pct(completion)), \(state.t("שליטה בחומר", "Skill mastery")) \(InsightsKit.pct(mastery))")
    }

    private func component(title: String, detail: String, value: Double) -> some View {
        let foil = Theme.burgundy.onMain
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.fun(16, .semibold))
                        .foregroundStyle(foil)
                    Text(detail)
                        .font(.fun(13, .regular))
                        .foregroundStyle(foil.opacity(0.72))
                }
                Spacer(minLength: 4)
                Text(InsightsKit.pct(value))
                    .font(.fun(20, .bold))
                    .monospacedDigit()
                    .foregroundStyle(foil)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(foil.opacity(0.16))
                    Capsule()
                        .fill(Theme.gold.main)
                        .frame(width: value <= 0 ? 0 : max(5, geo.size.width * min(value, 1) * (revealed ? 1 : 0)))
                }
            }
            .frame(height: 5)
        }
    }

    private func verdict(_ r: Double) -> String {
        if r < 0.25 { return state.t("רק מתחילים — כל שיעור מקרב אתכם", "Just getting started — every lesson counts") }
        if r < 0.5 { return state.t("בדרך הנכונה — הבסיס כבר נבנה", "On your way — the basics are taking shape") }
        if r < 0.75 { return state.t("התקדמות יפה, עוד קצת תרגול", "Great progress, a bit more practice") }
        return state.t("כמעט מוכנים לראיון", "Almost interview-ready")
    }
}

// MARK: - 3. This week

private struct WeekSection: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let p = state.progress
        let keys = DayKey.last(7)
        let todayKey = DayKey.key()
        let days = keys.map { XPWeekChart.Day(id: $0, label: InsightsKit.weekdayLabel($0, lang: state.lang), xp: p.days[$0]?.xp ?? 0, isToday: $0 == todayKey) }
        let seconds = keys.reduce(0.0) { $0 + (p.days[$1]?.seconds ?? 0) }
        let active = keys.filter { (p.days[$0]?.xp ?? 0) > 0 }.count
        let weekXP = days.reduce(0) { $0 + $1.xp }
        let goal = p.profile.dailyGoal
        let today = p.todayXP

        VStack(spacing: 12) {
            SectionTitle(text: state.t("השבוע", "This week"))
            VStack(alignment: .leading, spacing: 18) {
                FieldStrip(fields: [
                    FieldSpec(caption: state.t("נקודות השבוע", "XP this week"), value: "\(weekXP)"),
                    FieldSpec(caption: state.t("דקות לימוד", "Minutes"), value: "\(InsightsKit.minutes(seconds))"),
                    FieldSpec(caption: state.t("ימים פעילים", "Days active"), value: "\(active)/7"),
                ])
                XPWeekChart(days: days, goal: goal)
                HStack(spacing: 16) {
                    HStack(spacing: 6) {
                        Path { p in p.move(to: CGPoint(x: 0, y: 1)); p.addLine(to: CGPoint(x: 18, y: 1)) }
                            .stroke(Theme.gold.main, style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                            .frame(width: 18, height: 2)
                        Text(state.t("יעד יומי: \(goal) נקודות", "Daily goal: \(goal) XP"))
                    }
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.blue.main).frame(width: 8, height: 12)
                        Text(state.t("היום", "Today"))
                    }
                    Spacer(minLength: 0)
                }
                .font(.fun(12, .medium))
                .foregroundStyle(Theme.textSoft)

                Hairline()
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    IconGlyph(today >= goal ? "checkmark.circle.fill" : "flag.fill", size: 14, weight: .semibold)
                        .foregroundStyle(today >= goal ? Theme.green.ink : Theme.blue.ink)
                    Text(today >= goal
                         ? state.t("עמדתם ביעד היומי — כל הכבוד!", "Daily goal reached — well done!")
                         : state.t("עוד \(goal - today) נקודות ליעד של היום", "\(goal - today) XP to go for today's goal"))
                        .font(.fun(15, .semibold))
                        .foregroundStyle(today >= goal ? Theme.green.ink : Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .card()
        }
    }
}

// MARK: - 4. Strong points / Needs work

private struct StrengthsSection: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    var insights: Insights

    var body: some View {
        let strong = Array(insights.strongSkills.prefix(5))
        let weak = Array(insights.weakSkills.prefix(5))
        let answered = insights.areas.reduce(0) { $0 + $1.attempts }
        VStack(spacing: 12) {
            SectionTitle(text: state.t("חוזקות ומה לחזק", "Strong points & needs work"))

            VStack(alignment: .leading, spacing: 0) {
                InkListHeader(icon: "checkmark.seal.fill", title: state.t("החוזקות שלכם", "Your strong points"), accent: Theme.green)
                    .padding(.bottom, 4)
                if strong.isEmpty {
                    InsightEmptyState(
                        text: answered < 15
                            ? state.t("ענו על עוד כמה שאלות ואדע מה החוזקות שלכם.", "Answer a few more questions and I'll know your strengths.")
                            : state.t("עוד קצת תרגול ומיומנויות יתחילו להופיע כאן כחזקות.", "A little more practice and skills will start showing up here as strong."),
                        mood: .thinking)
                } else {
                    ForEach(Array(strong.enumerated()), id: \.element.id) { i, s in
                        if i > 0 { Hairline() }
                        skillLine(s, accent: Theme.green)
                            .frame(minHeight: 52)
                    }
                }

                Perforation()
                    .padding(.vertical, 14)

                InkListHeader(icon: "scope", title: state.t("כדאי לחזק", "Needs work"), accent: Theme.red)
                    .padding(.bottom, 4)
                if weak.isEmpty {
                    InsightEmptyState(
                        text: answered < 15
                            ? state.t("ענו על עוד כמה שאלות ואדע מה כדאי לחזק.", "Answer a few more questions and I'll know what to work on.")
                            : state.t("אין כרגע נקודות חלשות — מעולה!", "No weak spots right now — great work!"),
                        mood: answered < 15 ? .thinking : .cheer)
                } else {
                    ForEach(Array(weak.enumerated()), id: \.element.id) { i, s in
                        if i > 0 { Hairline() }
                        HStack(spacing: 12) {
                            // The practice button takes the trailing slot, so the accuracy moves under the title.
                            VStack(alignment: .leading, spacing: 2) {
                                Text(state.t(s.skill.title))
                                    .font(.fun(16, .semibold))
                                    .foregroundStyle(Theme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                                HStack(spacing: 8) {
                                    Text(state.t(s.skill.area.title))
                                        .foregroundStyle(Theme.textSoft)
                                    Text(state.t("דיוק \(InsightsKit.pct(s.recentAccuracy))", "\(InsightsKit.pct(s.recentAccuracy)) accuracy"))
                                        .foregroundStyle(Theme.red.ink)
                                        .monospacedDigit()
                                }
                                .font(.fun(13, .medium))
                            }
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            Button {
                                router.start(SessionBuilder.skill(s.skill, state: state))
                            } label: {
                                Text(state.t("תרגול", "Practice"))
                                    .font(.fun(15, .semibold))
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 44)
                            }
                            .buttonStyle(PressableStyle(accent: Theme.red, radius: 10, filled: false))
                            .accessibilityLabel(state.t("תרגול \(state.t(s.skill.title))", "Practice \(state.t(s.skill.title))"))
                        }
                        .frame(minHeight: 60)
                    }
                }
            }
            .card()
        }
    }

    private func skillLine(_ s: SkillInsight, accent: Accent) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.t(s.skill.title))
                    .font(.fun(16, .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(state.t(s.skill.area.title))
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
            }
            Spacer(minLength: 4)
            Text(InsightsKit.pct(s.recentAccuracy))
                .font(.fun(17, .bold))
                .foregroundStyle(accent.ink)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 5. Skill areas

private struct AreasSection: View {
    @Environment(AppState.self) private var state
    var insights: Insights
    @State private var revealed = false

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: state.t("תחומי מיומנות", "Skill areas"))
            VStack(spacing: 0) {
                if insights.areas.isEmpty {
                    InsightEmptyState(text: state.t("התחומים יופיעו כאן אחרי השיעור הראשון.", "Your skill areas appear here after the first lesson."))
                        .padding(.vertical, 10)
                } else {
                    // Column captions of the ruled table.
                    HStack {
                        Text(state.t("תחום ושליטה", "Area and mastery"))
                        Spacer()
                        Text(state.t("רמה", "Level"))
                            .padding(.trailing, 24)
                    }
                    .font(.fun(12, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    Hairline(color: Theme.lineStrong)
                }
                ForEach(Array(insights.areas.enumerated()), id: \.element.id) { i, a in
                    if i > 0 { Hairline() }
                    NavigationLink {
                        AreaDetailView(area: a.area)
                    } label: {
                        AreaRowView(area: a, revealed: revealed)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
            .card(padding: 0)
            .revealOnScroll($revealed, animation: .spring(response: 0.6, dampingFraction: 0.88))
        }
    }
}

private struct AreaRowView: View {
    @Environment(AppState.self) private var state
    var area: AreaInsight
    var revealed: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            IconGlyph(area.area.icon, size: 17, weight: .semibold)
                .foregroundStyle(Theme.blue.ink)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 8) {
                    Text(state.t(area.area.title))
                        .font(.fun(16, .semibold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    InsightLevelChip(level: area.level)
                }
                HStack(spacing: 10) {
                    InkBar(value: area.mastery, accent: Theme.blue, height: 5, revealed: revealed)
                    Text(area.attempts == 0 ? "–" : InsightsKit.pct(area.mastery))
                        .font(.fun(13, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textSoft)
                        .frame(minWidth: 36, alignment: .trailing)
                }
                Text(area.attempts == 0
                     ? state.t("עוד לא תורגל", "Not practiced yet")
                     : state.t("\(area.attempts) תשובות, תורגלו \(InsightsKit.pct(area.coverage)) מהמיומנויות",
                               "\(area.attempts) answers, \(InsightsKit.pct(area.coverage)) of skills practiced"))
                    .font(.fun(12, .regular))
                    .foregroundStyle(Theme.textSoft)
            }
            Image(systemName: "chevron.forward")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSoft)
        }
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(state.t("שליטה", "Mastery")) \(InsightsKit.pct(area.mastery))")
    }
}

// MARK: - 6. Most missed

private struct MostMissedSection: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    var missed: [MissedItem]

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: state.t("הטעויות החוזרות", "Most-missed items"))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(missed.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { Hairline() }
                    let skill = state.content.skill(m.skill)
                    InsightMissedRow(
                        label: m.label,
                        skillTitle: state.t(skill.title),
                        areaIcon: skill.area.icon,
                        chip: InsightsKit.missedChip(m.wrong, lang: state.lang))
                }
                BigButton(title: state.t("לתרגל את אלה", "Practice these"), accent: Theme.red, icon: "arrow.counterclockwise") {
                    let exercises = missed.compactMap { state.content.exercise($0.id) }
                    router.start(SessionBuilder.review(exercises))
                }
                .padding(.top, 12)
            }
            .card()
        }
    }
}

// MARK: - 7. Passport preview

private struct PassportPreview: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let earned = state.stampsEarned
        let total = state.content.course.allUnits.count
        VStack(spacing: 12) {
            SectionTitle(text: state.t("הדרכון", "Passport"))
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 16) {
                    MiniPassport()
                    VStack(alignment: .leading, spacing: 6) {
                        PassportField(caption: state.t("חותמות שנאספו", "Stamps collected"), value: "\(earned.count)/\(total)", size: 24)
                        Text(state.t("כל יחידה שמסיימים מוסיפה חותמת לדרכון.", "Every unit you finish stamps your passport."))
                            .font(.fun(14, .regular))
                            .foregroundStyle(Theme.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(16)

                Hairline()

                if earned.isEmpty {
                    HStack(spacing: 14) {
                        if let first = state.content.course.allUnits.first {
                            StampView(unit: first, accent: Theme.blue, earned: false, size: 80)
                        }
                        Text(state.t("סיימו יחידה שלמה כדי לקבל את החותמת הראשונה.", "Finish a whole unit to earn your first stamp."))
                            .font(.fun(15, .medium))
                            .foregroundStyle(Theme.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(16)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(Array(earned.reversed().prefix(10))) { unit in
                                StampView(unit: unit, accent: InsightsKit.accent(forUnit: unit, content: state.content), size: 88)
                            }
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 16)
                    }
                }

                NavigationLink {
                    PassportView()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "book.closed")
                        Text(state.t("לפתוח את הדרכון", "Open passport"))
                    }
                    .font(.fun(17, .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                }
                .buttonStyle(PressableStyle(accent: Theme.burgundy))
                .padding([.horizontal, .bottom], 16)
                .padding(.top, earned.isEmpty ? 0 : 2)
            }
            .card(padding: 0)
        }
    }
}

/// A closed passport booklet in miniature: burgundy cover, gold rosette and the outline of Romania.
private struct MiniPassport: View {
    var body: some View {
        let foil = Theme.gold.main
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.passport.main)
            VStack(spacing: 6) {
                ZStack {
                    Rosette(petals: 14, depth: 0.2, strands: 2)
                        .stroke(foil.opacity(0.85), lineWidth: 0.6)
                    RomaniaShape()
                        .fill(foil)
                        .frame(width: 22, height: 22 / RomaniaGeo.aspect)
                }
                .frame(width: 38, height: 38)
                Capsule().fill(foil.opacity(0.8)).frame(width: 30, height: 2)
                Capsule().fill(foil.opacity(0.5)).frame(width: 20, height: 2)
            }
        }
        .frame(width: 62, height: 84)
        .overlay(alignment: .leading) {
            // Spine.
            Rectangle().fill(Color.black.opacity(0.18)).frame(width: 4)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: Theme.text.opacity(0.18), radius: 0, x: 2, y: 2)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: - 8. Achievements

private struct AchievementsSection: View {
    @Environment(AppState.self) private var state
    @State private var revealed = false

    var body: some View {
        let got = state.progress.achievements
        let all = Achievement.all
        let earnedCount = all.filter { got[$0.id] != nil }.count
        let rows = stride(from: 0, to: all.count, by: 3).map { Array(all[$0..<min($0 + 3, all.count)]) }
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                SectionTitle(text: state.t("הישגים", "Achievements"))
                Text(state.t("\(earnedCount) מתוך \(all.count)", "\(earnedCount) of \(all.count)"))
                    .font(.fun(14, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize()
            }
            VStack(spacing: 18) {
                ForEach(Array(rows.enumerated()), id: \.offset) { r, row in
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(Array(row.enumerated()), id: \.element.id) { c, a in
                            AchievementCell(achievement: a, date: got[a.id], revealed: revealed, order: r * 3 + c)
                        }
                        ForEach(0..<(3 - row.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    }
                }
            }
            .padding(.vertical, 6)
            .card()
            .revealOnScroll($revealed, animation: .linear(duration: 0.01))
        }
    }
}

private struct AchievementCell: View {
    @Environment(AppState.self) private var state
    var achievement: Achievement
    var date: Date?
    var revealed: Bool
    var order: Int

    var body: some View {
        let earned = date != nil
        VStack(spacing: 8) {
            ZStack {
                if !earned {
                    AchievementStamp(achievement: achievement, earned: false)
                } else if revealed {
                    // Inserted when the section scrolls into view, so the stamp lands once, in sight.
                    AchievementStamp(achievement: achievement, earned: true)
                        .stampIn(delay: Double(order % 9) * 0.03)
                }
            }
            .frame(width: 66, height: 66)
            Text(state.t(achievement.title))
                .font(.fun(13, .semibold))
                .foregroundStyle(earned ? Theme.text : Theme.lockedText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(date.map { InsightsKit.shortDate($0, lang: state.lang) } ?? state.t(achievement.detail))
                .font(.fun(12, .regular))
                .foregroundStyle(earned ? Theme.blue.ink : Theme.lockedText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityValue(earned ? state.t("הושג", "Earned") : state.t("עוד לא הושג", "Not earned yet"))
    }
}

/// A small round rubber stamp for an achievement: inked when earned, a blind emboss in the paper when not.
private struct AchievementStamp: View {
    var achievement: Achievement
    var earned: Bool
    var size: CGFloat = 66

    private var tilt: Double {
        let h = achievement.id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Double(h % 13) - 6
    }

    var body: some View {
        let ink = earned ? Theme.blue.ink : Theme.lineStrong
        ZStack {
            if earned {
                Circle().fill(Theme.blue.soft.opacity(0.7))
                Rosette(petals: 12, depth: 0.18, strands: 2)
                    .stroke(ink.opacity(0.18), lineWidth: 0.6)
                    .padding(size * 0.16)
            } else {
                // Emboss: a highlight just below the pressed ring.
                Circle().strokeBorder(Theme.card.opacity(0.9), lineWidth: 2).offset(y: 1)
            }
            Circle().strokeBorder(ink, lineWidth: earned ? 2.2 : 1.6)
            Circle()
                .strokeBorder(ink.opacity(0.75), style: StrokeStyle(lineWidth: 0.9, dash: earned ? [] : [2.5, 2.5]))
                .padding(size * 0.1)
            IconGlyph(achievement.icon, size: size * 0.32, weight: .semibold)
                .foregroundStyle(ink)
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(earned ? tilt : 0))
        .accessibilityHidden(true)
    }
}

// MARK: - 9. Share with teacher

private struct ShareWithTeacherSection: View {
    @Environment(AppState.self) private var state
    @State private var copied = false
    @State private var showQR = false

    var body: some View {
        let report = StudentReport.make(from: state)
        let message = InsightsKit.plain(report.summaryText(content: state.content, lang: state.lang))
        let code = report.encode()
        VStack(spacing: 12) {
            SectionTitle(text: state.t("שיתוף עם המורה", "Share with teacher"))
            VStack(alignment: .leading, spacing: 0) {
                Perforation(color: Theme.burgundy.main.opacity(0.45))
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                VStack(alignment: .leading, spacing: 16) {
                    InsightCardHeader(
                        icon: "paperplane.fill",
                        title: state.t("שלחו למורה את הדוח שלכם", "Send your report to your teacher"),
                        subtitle: state.t("שולחים בוואטסאפ, המורה מדביק/ה באפליקציה ורואה מה כדאי לחזק.",
                                          "Send it on WhatsApp. Your teacher pastes it into the app and sees what to work on."),
                        accent: Theme.burgundy)

                    if state.profile.name.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            IconGlyph("lightbulb", size: 14, weight: .semibold)
                                .padding(.top, 1)
                            Text(state.t("כדאי להוסיף את השם שלכם בהגדרות, כדי שהמורה ידע/תדע ממי הדוח.",
                                         "Add your name in Settings so your teacher knows who the report is from."))
                                .font(.fun(14, .medium))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.orange.ink)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).fill(Theme.orange.soft))
                    }

                    ShareLink(item: message, subject: Text("Pașaport")) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                            Text(state.t("שליחת הדוח", "Send report"))
                        }
                        .font(.fun(17, .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .buttonStyle(PressableStyle(accent: Theme.burgundy))

                    HStack(spacing: 10) {
                        Button {
                            InsightsKit.copyToClipboard(code)
                            Feedback.tap()
                            withAnimation(.spring(response: 0.3)) { copied = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                withAnimation { copied = false }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                    .contentTransition(.symbolEffect(.replace))
                                Text(copied ? state.t("הועתק", "Copied") : state.t("העתקת קוד", "Copy code"))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .font(.fun(15, .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                        }
                        .buttonStyle(PressableStyle(accent: copied ? Theme.green : Theme.burgundy, filled: false))

                        Button {
                            showQR = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "qrcode")
                                Text(state.t("הצגת QR", "Show QR"))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .font(.fun(15, .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                        }
                        .buttonStyle(PressableStyle(accent: Theme.burgundy, filled: false))
                    }
                }
                .padding(16)
            }
            .card(padding: 0)
        }
        .sheet(isPresented: $showQR) {
            ReportQRSheet(code: code)
                .environment(state)
                .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        }
    }
}

/// Full-size QR of the report code, for the teacher to scan from the student's screen.
private struct ReportQRSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    var code: String

    var body: some View {
        let fits = InsightsKit.qrImage(for: code, scale: 1) != nil
        ScrollView {
            VStack(spacing: 18) {
                Text(state.t("הקוד שלכם למורה", "Your code for the teacher"))
                    .font(.fun(22, .bold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
                    .padding(.top, 24)
                QRCodeImage(text: code)
                    .frame(maxWidth: 320)
                    .aspectRatio(1, contentMode: .fit)
                Text(fits
                     ? state.t("המורה פותח/ת: התקדמות ← לוח המורה ← סריקת QR, ומכוון/ת את המצלמה למסך.",
                               "Teacher: open Progress → Teacher dashboard → Scan QR and point the camera at this screen.")
                     : state.t("הדוח ארוך מדי לקוד QR — השתמשו בכפתור ״שליחת הדוח״ במקום.",
                               "The report is too long for a QR code — use “Send report” instead."))
                    .font(.fun(15, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                BigButton(title: state.t("סגירה", "Done"), accent: Theme.burgundy) { dismiss() }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .screenBackground()
    }
}
