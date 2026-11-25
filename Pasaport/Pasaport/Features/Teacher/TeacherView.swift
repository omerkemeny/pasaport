import SwiftUI

/// The teacher's dashboard over the imported student reports, laid out as a class register:
/// the register's header fields, a note pinned to the page with the next class's focus, the heat-map
/// ledger, what the group struggles with and masters, and one ledger line per student.
struct TeacherView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let reports = state.reports.sorted { ($0.readiness, $0.name) > ($1.readiness, $1.name) }
        let group = GroupInsights.compute(reports: reports, content: state.content)
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 26) {
                if reports.isEmpty {
                    TeacherImportCard()
                    TeacherEmptyState()
                } else {
                    RegisterHeader(reports: reports, group: group)
                    FocusNote(suggestions: TeacherText.focusSuggestions(group: group, reports: reports, state: state))
                    GroupHeatMap(reports: reports)
                    GroupSkillsSection(group: group, studentCount: reports.count)
                    if !group.commonMisses.isEmpty {
                        CommonMistakesSection(group: group, studentCount: reports.count)
                    }
                    StudentLedger(reports: reports)
                    TeacherImportCard()
                        .id("import")
                    ShareLink(item: TeacherText.classSummary(group: group, reports: reports, state: state), subject: Text("Pașaport")) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                            Text(state.t("שיתוף סיכום הכיתה", "Share class summary"))
                        }
                        .font(.fun(17, .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .buttonStyle(PressableStyle(accent: Theme.burgundy))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .revealScrollArea()
        .screenBackground()
        .navigationTitle(state.t("לוח המורה", "Teacher dashboard"))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            if !reports.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo("import", anchor: .top) }
                    } label: {
                        Label(state.t("ייבוא דוח", "Import report"), systemImage: "tray.and.arrow.down")
                    }
                }
            }
        }
        }
    }
}

// MARK: - Empty state

private struct TeacherEmptyState: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InsightEmptyState(text: state.t("עוד אין דוחות. ככה זה עובד:", "No reports yet. Here's how it works:"), mood: .wink)
                .padding(.bottom, 8)
            step(1, icon: "iphone", title: state.t("התלמיד/ה", "The student"),
                 text: state.t("פותח/ת את לשונית ״התקדמות״ ולוחץ/ת על ״שיתוף עם המורה״.", "Opens the Progress tab and taps “Share with teacher”."))
            Hairline()
            step(2, icon: "bubble.left.and.bubble.right", title: state.t("שליחה", "Send"),
                 text: state.t("שולח/ת לך את ההודעה בוואטסאפ (או מציג/ה קוד QR).", "Sends you the message on WhatsApp (or shows a QR code)."))
            Hairline()
            step(3, icon: "tray.and.arrow.down", title: state.t("את/ה", "You"),
                 text: state.t("מעתיק/ה את ההודעה ומדביק/ה כאן למעלה — וזהו.", "Copy the message and paste it above — that's it."))
        }
        .card()
    }

    private func step(_ n: Int, icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(n)")
                .font(.print(20, .bold))
                .foregroundStyle(Theme.blue.ink)
                .frame(width: 34, height: 34)
                .overlay(Circle().strokeBorder(Theme.blue.ink.opacity(0.6), lineWidth: 1.2))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    IconGlyph(icon, size: 14, weight: .semibold)
                        .foregroundStyle(Theme.blue.ink)
                    Text(title)
                        .font(.fun(16, .bold))
                        .foregroundStyle(Theme.text)
                }
                Text(text)
                    .font(.fun(15, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Register header

private struct RegisterHeader: View {
    @Environment(AppState.self) private var state
    var reports: [StudentReport]
    var group: GroupInsights

    var body: some View {
        let activeCount = reports.count - group.inactive.count
        let avgLessons = reports.isEmpty ? 0 : reports.map(\.lessonsDone).reduce(0, +) / reports.count
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.t("יומן הכיתה", "Class register"))
                        .font(.fun(22, .bold))
                        .foregroundStyle(Theme.text)
                    Text(state.t("תמונת מצב של הקבוצה", "Group overview"))
                        .font(.fun(14, .regular))
                        .foregroundStyle(Theme.textSoft)
                }
                Spacer(minLength: 8)
                Text(InsightsKit.shortDate(Date(), lang: state.lang))
                    .font(.fun(14, .medium))
                    .foregroundStyle(Theme.textSoft)
            }
            Hairline(color: Theme.lineStrong)
            FieldGrid(fields: [
                FieldSpec(caption: state.t("תלמידים", "Students"), value: "\(reports.count)"),
                FieldSpec(caption: state.t("מוכנות ממוצעת", "Avg readiness"), value: InsightsKit.pct(group.averageReadiness), color: Theme.burgundy.ink),
                FieldSpec(caption: state.t("פעילים השבוע", "Active this week"), value: "\(activeCount)/\(reports.count)"),
                FieldSpec(caption: state.t("שיעורים בממוצע", "Avg lessons done"), value: "\(avgLessons)"),
            ], columns: 2, size: 24)
            Hairline()
            if group.inactive.isEmpty {
                HStack(spacing: 8) {
                    IconGlyph("checkmark.circle.fill", size: 15, weight: .semibold)
                    Text(state.t("כולם תרגלו השבוע", "Everyone practiced this week"))
                        .font(.fun(15, .semibold))
                }
                .foregroundStyle(Theme.green.ink)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        IconGlyph("moon.zzz", size: 14, weight: .semibold)
                        Text(state.t("לא תרגלו השבוע", "Didn't practice this week"))
                            .font(.fun(15, .semibold))
                    }
                    .foregroundStyle(Theme.orange.ink)
                    FlowLayout(spacing: 14, lineSpacing: 8, alignment: .leading) {
                        ForEach(group.inactive) { r in
                            HStack(spacing: 6) {
                                SealAvatar(name: r.name, key: r.avatar, size: 26)
                                Text(r.name)
                                    .font(.fun(15, .medium))
                                    .foregroundStyle(Theme.text)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .card()
    }
}

// MARK: - Suggested focus (a note pinned to the page)

private struct FocusNote: View {
    @Environment(AppState.self) private var state
    var suggestions: [TeacherText.Suggestion]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(state.t("מיקוד מומלץ לשיעור הבא", "Suggested focus for the next class"))
                .font(.fun(17, .bold))
                .foregroundStyle(Theme.gold.ink)
                .padding(.bottom, 6)
            ForEach(Array(suggestions.enumerated()), id: \.offset) { i, s in
                if i > 0 { Hairline(color: Theme.gold.main.opacity(0.35)) }
                HStack(alignment: .top, spacing: 12) {
                    Text("\(i + 1)")
                        .font(.print(19, .bold))
                        .foregroundStyle(Theme.gold.ink)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(s.text)
                            .font(.fun(15, .medium))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(s.romanian, id: \.self) { label in
                            InsightRomanianText(text: label, font: .print(16, .semibold))
                                .padding(.leading, 10)
                                .overlay(alignment: .leading) {
                                    Rectangle().fill(Theme.gold.main).frame(width: 2)
                                }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 11)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 22)
        .padding(.bottom, 10)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Theme.gold.soft)
                .shadow(color: Theme.text.opacity(0.14), radius: 6, x: 0, y: 4)
        )
        .overlay(alignment: .top) {
            // The pin holding the note to the page.
            ZStack {
                Circle().fill(Theme.burgundy.main).frame(width: 16, height: 16)
                Circle().fill(Color.white.opacity(0.45)).frame(width: 5, height: 5).offset(x: -3, y: -3)
            }
            .shadow(color: Theme.text.opacity(0.3), radius: 1, x: 1, y: 2)
            .offset(y: 4)
            .accessibilityHidden(true)
        }
        .rotationEffect(.degrees(-0.8))
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Struggles / strengths

private struct GroupSkillsSection: View {
    @Environment(AppState.self) private var state
    var group: GroupInsights
    var studentCount: Int
    @State private var revealed = false

    var body: some View {
        let hard = Array(TeacherText.reliable(group.hardestSkills, studentCount: studentCount).filter { $0.accuracy < 0.8 }.prefix(6))
        let strong = TeacherText.reliable(group.strongestSkills, studentCount: studentCount).filter { $0.accuracy >= 0.8 }
        VStack(spacing: 12) {
            SectionTitle(text: state.t("מה הקבוצה יודעת", "What the group knows"))
            VStack(alignment: .leading, spacing: 0) {
                InkListHeader(icon: "scope", title: state.t("הקבוצה מתקשה ב…", "The group struggles with"), accent: Theme.red)
                Text(state.t("דיוק ממוצע בתשובות האחרונות", "Average accuracy on recent answers"))
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .padding(.top, 2)
                if hard.isEmpty {
                    Text(state.t("אין כרגע נושא שהקבוצה מתקשה בו במיוחד.", "No topic is a real struggle right now."))
                        .font(.fun(15, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .padding(.vertical, 12)
                }
                ForEach(Array(hard.enumerated()), id: \.element.id) { i, row in
                    if i > 0 { Hairline() }
                    InsightMeterRow(
                        icon: row.skill.area.icon,
                        title: state.t(row.skill.title),
                        subtitle: subtitle(row),
                        value: row.accuracy,
                        valueText: InsightsKit.pct(row.accuracy),
                        accent: InsightsKit.accuracyAccent(row.accuracy),
                        revealed: revealed)
                }

                Perforation().padding(.vertical, 14)

                InkListHeader(icon: "checkmark.seal.fill", title: state.t("הקבוצה חזקה ב…", "The group is strong at"), accent: Theme.green)
                if strong.isEmpty {
                    Text(state.t("עוד מוקדם לדעת — החוזקות יופיעו אחרי עוד קצת תרגול.", "Too early to tell — strengths appear after a bit more practice."))
                        .font(.fun(15, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 12)
                }
                ForEach(Array(strong.enumerated()), id: \.element.id) { i, row in
                    if i > 0 { Hairline() }
                    InsightMeterRow(
                        icon: row.skill.area.icon,
                        title: state.t(row.skill.title),
                        subtitle: state.t("תרגלו: \(row.students)", "\(row.students) practiced"),
                        value: row.accuracy,
                        valueText: InsightsKit.pct(row.accuracy),
                        accent: Theme.green,
                        revealed: revealed)
                }
            }
            .card()
            .revealOnScroll($revealed, animation: .spring(response: 0.6, dampingFraction: 0.88))
        }
    }

    private func subtitle(_ row: GroupInsights.SkillRow) -> String {
        let practiced = state.t("תרגלו: \(row.students)", "\(row.students) practiced")
        guard !row.weakStudents.isEmpty else { return practiced }
        let names = InsightsKit.names(row.weakStudents, lang: state.lang)
        return practiced + "\n" + state.t("צריכים עזרה: \(names)", "Need help: \(names)")
    }
}

private struct CommonMistakesSection: View {
    @Environment(AppState.self) private var state
    var group: GroupInsights
    var studentCount: Int

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: state.t("הטעויות הנפוצות", "Most common mistakes"))
            VStack(alignment: .leading, spacing: 0) {
                Text(state.t("כמה תלמידים טעו באותו פריט", "How many students missed the same item"))
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .padding(.bottom, 2)
                ForEach(Array(group.commonMisses.prefix(8).enumerated()), id: \.element.item.id) { i, entry in
                    if i > 0 { Hairline() }
                    let skill = state.content.skill(entry.item.skill)
                    InsightMissedRow(
                        label: entry.item.label,
                        skillTitle: state.t(skill.title),
                        areaIcon: skill.area.icon,
                        chip: entry.students == 1
                            ? state.t("תלמיד/ה 1", "1 student")
                            : state.t("\(entry.students) תלמידים", "\(entry.students) students"),
                        chipAccent: entry.students >= max(2, (studentCount + 1) / 2) ? Theme.red : Theme.orange)
                }
            }
            .card()
        }
    }
}

// MARK: - Students

private struct StudentLedger: View {
    @Environment(AppState.self) private var state
    var reports: [StudentReport]

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: state.t("התלמידים", "Students"))
            VStack(spacing: 0) {
                ForEach(Array(reports.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { Hairline() }
                    NavigationLink {
                        StudentDetailView(studentId: r.studentId)
                    } label: {
                        StudentRow(report: r)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .card(padding: 0)
        }
    }
}

private struct StudentRow: View {
    @Environment(AppState.self) private var state
    var report: StudentReport

    var body: some View {
        let strong = report.strongSkills(content: state.content).prefix(2).map { state.t($0.skill.title) }
        let weak = report.weakSkills(content: state.content).prefix(2).map { state.t($0.skill.title) }
        let stale = InsightsKit.daysAgo(report.date) > 7
        HStack(alignment: .top, spacing: 12) {
            SealAvatar(name: report.name, key: report.avatar, size: 46)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(report.name)
                            .font(.fun(18, .bold))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                        Text(state.t("דוח מ\(InsightsKit.relativeDay(report.date, lang: .he))", "Report from \(InsightsKit.relativeDay(report.date, lang: .en))"))
                            .font(.fun(13, .regular))
                            .foregroundStyle(stale ? Theme.orange.ink : Theme.textSoft)
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(state.t("מוכנות", "Readiness"))
                            .font(.fun(12, .medium))
                            .foregroundStyle(Theme.textSoft)
                        Text(InsightsKit.pct(report.readiness))
                            .font(.fun(22, .bold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.burgundy.ink)
                    }
                }
                HStack(spacing: 16) {
                    figure(state.t("שיעורים", "Lessons"), "\(report.lessonsDone)/\(report.totalLessons)")
                    figure(state.t("רצף", "Streak"), "\(report.streak)")
                    figure(state.t("השבוע", "This week"), state.t("\(InsightsKit.minutes(report.seconds7d)) דק׳", "\(InsightsKit.minutes(report.seconds7d)) min"))
                }
                if !strong.isEmpty || !weak.isEmpty {
                    FlowLayout(spacing: 6, lineSpacing: 6, alignment: .leading) {
                        ForEach(strong, id: \.self) { Chip(text: $0, accent: Theme.green, icon: "arrow.up") }
                        ForEach(weak, id: \.self) { Chip(text: $0, accent: Theme.red, icon: "arrow.down") }
                    }
                }
            }
            Image(systemName: "chevron.forward")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSoft)
                .padding(.top, 14)
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityHint(state.t("פתיחת הדוח המלא", "Opens the full report"))
    }

    private func figure(_ caption: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(caption)
                .font(.fun(12, .medium))
                .foregroundStyle(Theme.textSoft)
            Text(value)
                .font(.fun(15, .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
        }
    }
}

// MARK: - Generated text

enum TeacherText {
    /// Prefers skills practiced by at least two students (one student's result is not a group trend).
    static func reliable(_ rows: [GroupInsights.SkillRow], studentCount: Int) -> [GroupInsights.SkillRow] {
        guard studentCount >= 2 else { return rows }
        let multi = rows.filter { $0.students >= 2 }
        return multi.isEmpty ? rows : multi
    }

    /// 2–4 plain sentences on what to do in the next class.
    /// One focus sentence, optionally followed by Romanian examples shown on their own LTR lines.
    struct Suggestion {
        var text: String
        var romanian: [String] = []
    }

    static func focusSuggestions(group: GroupInsights, reports: [StudentReport], state: AppState) -> [Suggestion] {
        let lang = state.lang
        var out: [Suggestion] = []

        let hard = reliable(group.hardestSkills, studentCount: reports.count).filter { $0.accuracy < 0.7 }
        if let first = hard.first {
            let titles = hard.prefix(2).map { "״\(state.t($0.skill.title))״" }
            let titlesEn = hard.prefix(2).map { "“\(state.t($0.skill.title))”" }
            let joined = InsightsKit.names(lang == .he ? titles : titlesEn, lang: lang)
            let pct = InsightsKit.pct(first.accuracy)
            var s = state.t("כדאי לפתוח בחזרה על \(joined) — שם הקבוצה הכי מתקשה (דיוק ממוצע \(pct)).",
                            "Start with a review of \(joined) — that's where the group struggles most (average accuracy \(pct)).")
            if !first.weakStudents.isEmpty {
                let names = InsightsKit.names(first.weakStudents, lang: lang)
                s += state.t(" שימו לב במיוחד ל\(names).", " Keep an eye on \(names).")
            }
            out.append(Suggestion(text: s))
        }

        let shared = group.commonMisses.filter { $0.students >= 2 }
        if !shared.isEmpty {
            let n = shared[0].students
            out.append(Suggestion(
                text: state.t("עברו יחד בכיתה על הטעויות האלה — \(n) תלמידים טעו בהן:",
                              "Go over these together in class — \(n) students got them wrong:"),
                romanian: shared.prefix(3).map(\.item.label)))
        } else if let area = group.areas.min(by: { $0.accuracy < $1.accuracy }), area.accuracy < 0.75 {
            out.append(Suggestion(text: state.t("התחום החלש ביותר של הקבוצה הוא \(state.t(area.area.title)) (\(InsightsKit.pct(area.accuracy))). כדאי להקדיש לו תרגיל קצר בפתיחת השיעור.",
                               "The group's weakest area is \(state.t(area.area.title)) (\(InsightsKit.pct(area.accuracy))). Plan a short warm-up on it.")))
        }

        if !group.inactive.isEmpty {
            let names = InsightsKit.names(group.inactive.map(\.name), lang: lang)
            out.append(Suggestion(text: state.t("שלחו תזכורת עדינה ל\(names) — לא היה תרגול השבוע.",
                               "Send a gentle nudge to \(names) — no practice this week.")))
        }

        let interviewRow = group.areas.first { $0.area == .interview }
        let noMock = reports.filter { $0.mockInterviews == 0 }.count
        if out.count < 4 {
            if interviewRow == nil || noMock * 2 >= reports.count {
                out.append(Suggestion(text: state.t("מעט תלמידים תרגלו סימולציית ראיון — נסו ראיון לדוגמה בזוגות בכיתה.",
                                   "Few students have tried a mock interview — run practice interviews in pairs in class.")))
            } else if let row = interviewRow, row.accuracy < 0.75 {
                out.append(Suggestion(text: state.t("שאלות הראיון עוד לא יושבות טוב (\(InsightsKit.pct(row.accuracy))) — תרגלו תשובות קצרות ומלאות בעל פה.",
                                   "Interview answers aren't solid yet (\(InsightsKit.pct(row.accuracy))) — practice short, complete spoken answers.")))
            }
        }

        if out.count < 2 {
            if group.averageReadiness >= 0.6 {
                out.append(Suggestion(text: state.t("הקבוצה בכושר טוב — אפשר להתקדם ליחידה הבאה ולשלב סימולציית ראיון מלאה.",
                                   "The group is in good shape — move on to the next unit and add a full mock interview.")))
            } else {
                out.append(Suggestion(text: state.t("עודדו הרגל של 10 דקות תרגול ביום — רצף קבוע עוזר יותר מתרגול ארוך פעם בשבוע.",
                                   "Encourage a 10-minute daily habit — a steady streak beats one long weekly session.")))
            }
        }
        if out.count < 2 {
            out.append(Suggestion(text: state.t("בקשו מכולם לשלוח דוח מעודכן לפני השיעור הבא, כדי לראות את ההתקדמות.",
                               "Ask everyone to send a fresh report before the next class to track progress.")))
        }
        return Array(out.prefix(4))
    }

    /// Plain-text class summary to share with a co-teacher or keep in notes (no emoji: it is read as text).
    static func classSummary(group: GroupInsights, reports: [StudentReport], state: AppState) -> String {
        let lang = state.lang
        let he = lang == .he
        var lines: [String] = []
        let date = InsightsKit.shortDate(Date(), lang: lang)
        lines.append(he ? "Pașaport – סיכום כיתה (\(date))" : "Pașaport – class summary (\(date))")
        lines.append(he ? "תלמידים: \(reports.count)" : "Students: \(reports.count)")
        lines.append(he ? "מוכנות ממוצעת: \(InsightsKit.pct(group.averageReadiness))" : "Average readiness: \(InsightsKit.pct(group.averageReadiness))")
        lines.append(he ? "פעילים השבוע: \(reports.count - group.inactive.count)/\(reports.count)" : "Active this week: \(reports.count - group.inactive.count)/\(reports.count)")
        if !group.inactive.isEmpty {
            lines.append((he ? "לא תרגלו השבוע: " : "No practice this week: ") + group.inactive.map(\.name).joined(separator: ", "))
        }

        let hard = reliable(group.hardestSkills, studentCount: reports.count).filter { $0.accuracy < 0.8 }.prefix(5)
        if !hard.isEmpty {
            lines.append("")
            lines.append(he ? "הקבוצה מתקשה ב:" : "The group struggles with:")
            for row in hard {
                var l = "• \(state.t(row.skill.title)) – \(InsightsKit.pct(row.accuracy))"
                if !row.weakStudents.isEmpty { l += " (\(row.weakStudents.joined(separator: ", ")))" }
                lines.append(l)
            }
        }
        let strong = reliable(group.strongestSkills, studentCount: reports.count).filter { $0.accuracy >= 0.8 }
        if !strong.isEmpty {
            lines.append("")
            lines.append(he ? "הקבוצה חזקה ב:" : "The group is strong at:")
            for row in strong { lines.append("• \(state.t(row.skill.title)) – \(InsightsKit.pct(row.accuracy))") }
        }
        if !group.commonMisses.isEmpty {
            lines.append("")
            lines.append(he ? "טעויות נפוצות:" : "Common mistakes:")
            for m in group.commonMisses.prefix(6) {
                lines.append(he ? "• \(InsightsKit.ltr(m.item.label)) – \(m.students) תלמידים" : "• \(m.item.label) – \(m.students) students")
            }
        }
        let focus = focusSuggestions(group: group, reports: reports, state: state)
        lines.append("")
        lines.append(he ? "מיקוד לשיעור הבא:" : "Focus for the next class:")
        for (i, s) in focus.enumerated() {
            lines.append("\(i + 1). \(s.text)")
            for label in s.romanian { lines.append("   – \(InsightsKit.ltr(label))") }
        }

        lines.append("")
        lines.append(he ? "תלמידים:" : "Students:")
        for r in reports {
            let min7 = InsightsKit.minutes(r.seconds7d)
            lines.append(he
                         ? "• \(r.name): מוכנות \(InsightsKit.pct(r.readiness)), שיעורים \(r.lessonsDone)/\(r.totalLessons), רצף \(r.streak), \(min7) דק׳ השבוע"
                         : "• \(r.name): readiness \(InsightsKit.pct(r.readiness)), lessons \(r.lessonsDone)/\(r.totalLessons), streak \(r.streak), \(min7) min this week")
        }
        return lines.joined(separator: "\n")
    }
}
