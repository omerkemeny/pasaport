import SwiftUI

/// One student's imported report in depth, for the teacher: a record page with the student's fields,
/// their activity drawn in ink, strengths and weak spots, every area, and the items they keep missing.
struct StudentDetailView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    var studentId: String
    @State private var confirmDelete = false

    var body: some View {
        let report = state.reports.first { $0.studentId == studentId }
        ScrollView {
            VStack(spacing: 26) {
                if let report {
                    StudentRecordPage(report: report)
                    StudentActivitySection(report: report)
                    StudentSkillsSection(report: report)
                    StudentAreasSection(report: report)
                    VStack(spacing: 12) {
                        SectionTitle(text: state.t("איך הוא/היא עונה", "How they answer"))
                        InsightModalityBars(rows: InsightModalityBars.rows(from: report))
                            .card()
                    }
                    if !report.missed.isEmpty {
                        StudentMissedSection(report: report)
                    }
                    if let flagged = report.flaggedNotes, !flagged.isEmpty {
                        StudentFlaggedNotesSection(flagged: flagged)
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                            Text(state.t("מחיקת התלמיד/ה מהרשימה", "Remove student from the list"))
                        }
                        .font(.fun(15, .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                    }
                    .buttonStyle(PressableStyle(accent: Theme.red, filled: false))
                } else {
                    InsightEmptyState(text: state.t("הדוח הזה כבר לא נמצא ברשימה.", "This report is no longer in the list."), mood: .sad)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .revealScrollArea()
        .screenBackground()
        .navigationTitle(report?.name ?? "")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .confirmationDialog(
            state.t("למחוק את \(report?.name ?? "")?", "Remove \(report?.name ?? "")?"),
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button(state.t("מחיקה", "Remove"), role: .destructive) {
                dismiss()
                state.deleteReport(studentId: studentId)
            }
            Button(state.t("ביטול", "Cancel"), role: .cancel) {}
        } message: {
            Text(state.t("הדוח יימחק מהמכשיר שלך. אפשר לייבא אותו שוב בכל עת.", "The report is removed from this device. You can import it again any time."))
        }
    }
}

// MARK: - Record page

private struct StudentRecordPage: View {
    @Environment(AppState.self) private var state
    var report: StudentReport

    var body: some View {
        let stale = InsightsKit.daysAgo(report.date) > 7
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                SealAvatar(name: report.name, key: report.avatar, size: 62)
                VStack(alignment: .leading, spacing: 3) {
                    Text(report.name)
                        .font(.fun(22, .bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(state.t("דוח מ\(InsightsKit.relativeDay(report.date, lang: .he))", "Report from \(InsightsKit.relativeDay(report.date, lang: .en))"))
                        .font(.fun(14, .regular))
                        .foregroundStyle(stale ? Theme.orange.ink : Theme.textSoft)
                    Text(InsightsKit.shortDate(report.date, lang: state.lang))
                        .font(.fun(13, .regular))
                        .foregroundStyle(Theme.textSoft)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(state.t("מוכנות", "Readiness"))
                        .font(.fun(12, .medium))
                        .foregroundStyle(Theme.textSoft)
                    Text(InsightsKit.pct(report.readiness))
                        .font(.fun(32, .heavy))
                        .monospacedDigit()
                        .foregroundStyle(Theme.burgundy.ink)
                }
            }
            InkBar(value: report.readiness, accent: Theme.burgundy, height: 5)
            Hairline(color: Theme.lineStrong)
            FieldGrid(fields: [
                FieldSpec(caption: state.t("רמה", "Level"), value: "\(report.level)"),
                FieldSpec(caption: state.t("נקודות", "XP"), value: "\(report.xp)"),
                FieldSpec(caption: state.t("שיעורים", "Lessons"), value: "\(report.lessonsDone)/\(report.totalLessons)"),
                FieldSpec(caption: state.t("חותמות", "Stamps"), value: "\(report.stamps)/\(report.totalStamps)"),
                FieldSpec(caption: state.t("דיוק כללי", "Accuracy"), value: report.attempts == 0 ? "–" : InsightsKit.pct(report.accuracy)),
                FieldSpec(caption: state.t("ימים ברצף", "Day streak"), value: "\(report.streak)"),
                FieldSpec(caption: state.t("סימולציות ראיון", "Mock interviews"), value: "\(report.mockInterviews)"),
                FieldSpec(caption: state.t("שיחות עם המורה הפרטי", "Tutor chats"), value: "\(report.tutorChats)"),
            ], columns: 2, size: 20)
        }
        .card()
    }
}

// MARK: - Activity

private struct StudentActivitySection: View {
    @Environment(AppState.self) private var state
    var report: StudentReport

    var body: some View {
        let xp14 = report.xp14
        let activeDays14 = xp14.filter { $0 > 0 }.count
        VStack(spacing: 12) {
            SectionTitle(text: state.t("פעילות ב-14 הימים האחרונים", "Activity, last 14 days"))
            VStack(alignment: .leading, spacing: 16) {
                FieldStrip(fields: [
                    FieldSpec(caption: state.t("דקות השבוע", "Min this week"), value: "\(InsightsKit.minutes(report.seconds7d))"),
                    FieldSpec(caption: state.t("ימים פעילים", "Active days"), value: "\(report.activeDays7)/7"),
                    FieldSpec(caption: state.t("זמן כולל", "Total time"), value: InsightsKit.duration(report.secondsTotal, lang: state.lang)),
                ])
                if xp14.count > 1 {
                    VStack(spacing: 6) {
                        XPSparkline(values: xp14, accent: Theme.blue)
                            .frame(height: 80)
                        HStack {
                            Text(state.t("לפני שבועיים", "2 weeks ago"))
                            Spacer()
                            Text(state.t("יום הדוח", "Report day"))
                        }
                        .font(.fun(12, .medium))
                        .foregroundStyle(Theme.textSoft)
                    }
                }
                Hairline()
                Text(state.t("תרגל/ה ב-\(activeDays14) מתוך 14 הימים, \(xp14.reduce(0, +)) נקודות בסך הכול.",
                             "Practiced on \(activeDays14) of 14 days, \(xp14.reduce(0, +)) XP in total."))
                    .font(.fun(14, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .card()
        }
    }
}

// MARK: - Strong / weak skills

private struct StudentSkillsSection: View {
    @Environment(AppState.self) private var state
    var report: StudentReport

    var body: some View {
        let strong = Array(report.strongSkills(content: state.content).prefix(6))
        let weak = Array(report.weakSkills(content: state.content).prefix(6))
        VStack(spacing: 12) {
            SectionTitle(text: state.t("חוזקות ומה לחזק", "Strong points & needs work"))
            VStack(alignment: .leading, spacing: 0) {
                InkListHeader(icon: "checkmark.seal.fill", title: state.t("חזק/ה ב…", "Strong at"), accent: Theme.green)
                    .padding(.bottom, 4)
                if strong.isEmpty {
                    Text(state.t("עוד אין מספיק תשובות כדי לזהות חוזקות.", "Not enough answers yet to spot strengths."))
                        .font(.fun(15, .regular)).foregroundStyle(Theme.textSoft)
                        .padding(.vertical, 10)
                }
                ForEach(Array(strong.enumerated()), id: \.element.skill.id) { i, s in
                    if i > 0 { Hairline() }
                    skillLine(s.skill, s.stat, accent: Theme.green)
                }

                Perforation().padding(.vertical, 14)

                InkListHeader(icon: "scope", title: state.t("כדאי לחזק", "Needs work"), accent: Theme.red)
                    .padding(.bottom, 4)
                if weak.isEmpty {
                    Text(state.t("אין נקודות חלשות בולטות.", "No clear weak spots."))
                        .font(.fun(15, .regular)).foregroundStyle(Theme.textSoft)
                        .padding(.vertical, 10)
                }
                ForEach(Array(weak.enumerated()), id: \.element.skill.id) { i, s in
                    if i > 0 { Hairline() }
                    skillLine(s.skill, s.stat, accent: Theme.red)
                }
            }
            .card()
        }
    }

    private func skillLine(_ skill: Skill, _ stat: StudentReport.Stat, accent: Accent) -> some View {
        HStack(spacing: 12) {
            IconGlyph(skill.area.icon, size: 15, weight: .semibold)
                .foregroundStyle(Theme.textSoft)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.t(skill.title))
                    .font(.fun(16, .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(state.t("\(stat.attempts) תשובות", "\(stat.attempts) answers"))
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
            }
            Spacer(minLength: 4)
            Text(InsightsKit.pct(stat.recentAccuracy))
                .font(.fun(17, .bold))
                .foregroundStyle(accent.ink)
                .monospacedDigit()
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Areas

private struct StudentAreasSection: View {
    @Environment(AppState.self) private var state
    var report: StudentReport
    @State private var revealed = false

    var body: some View {
        let areas = report.areaStats(content: state.content)
        VStack(spacing: 12) {
            SectionTitle(text: state.t("לפי תחומים", "By skill area"))
            VStack(spacing: 0) {
                if areas.isEmpty {
                    Text(state.t("עוד אין תשובות.", "No answers yet."))
                        .font(.fun(15, .regular)).foregroundStyle(Theme.textSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                }
                ForEach(Array(areas.enumerated()), id: \.element.area) { i, entry in
                    if i > 0 { Hairline() }
                    InsightMeterRow(
                        icon: entry.area.icon,
                        title: state.t(entry.area.title),
                        subtitle: state.t("\(state.t(entry.stat.level.title)), \(entry.stat.attempts) תשובות",
                                          "\(state.t(entry.stat.level.title)), \(entry.stat.attempts) answers"),
                        value: entry.stat.recentAccuracy,
                        valueText: InsightsKit.pct(entry.stat.recentAccuracy),
                        accent: Theme.accent(for: entry.stat.level),
                        revealed: revealed)
                }
            }
            .padding(.horizontal, 16)
            .card(padding: 0)
            .revealOnScroll($revealed, animation: .spring(response: 0.6, dampingFraction: 0.88))
        }
    }
}

// MARK: - Word notes marked as wrong

/// Word meanings the student flagged with "this meaning is wrong": the word, the note they saw, the sentence.
private struct StudentFlaggedNotesSection: View {
    @Environment(AppState.self) private var state
    var flagged: [String]

    /// "sentence key#word index" → (word, its note, the sentence).
    private var rows: [(id: String, word: String, note: String, sentence: String)] {
        flagged.compactMap { source in
            guard let cut = source.lastIndex(of: "#"), let index = Int(source[source.index(after: cut)...]) else { return nil }
            let sentence = String(source[..<cut])
            let words = state.content.glosses.words(in: sentence).filter { !$0.core.isEmpty }
            guard index < words.count else { return (source, "?", "", sentence) }
            return (source, words[index].core, words[index].note?.text(state.lang) ?? "", sentence)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: state.t("פירושים שסומנו כשגויים", "Word meanings marked as wrong"))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                    if i > 0 { Hairline() }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(row.word).font(.print(16, .bold)).foregroundStyle(Theme.text)
                            Text("=").foregroundStyle(Theme.textSoft)
                            Text(row.note).font(.fun(15, .medium)).foregroundStyle(Theme.text)
                            Spacer(minLength: 0)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        Text(row.sentence)
                            .font(.print(13, .medium))
                            .italic()
                            .foregroundStyle(Theme.textSoft)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(.vertical, 10)
                }
            }
            .padding(.horizontal, 16)
            .card(padding: 0)
        }
    }
}

// MARK: - Missed

private struct StudentMissedSection: View {
    @Environment(AppState.self) private var state
    var report: StudentReport

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: state.t("טעויות חוזרות", "Most-missed items"))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(report.missed.prefix(10).enumerated()), id: \.element.id) { i, m in
                    if i > 0 { Hairline() }
                    let skill = state.content.skill(m.skill)
                    InsightMissedRow(
                        label: m.label,
                        skillTitle: state.t(skill.title),
                        areaIcon: skill.area.icon,
                        chip: InsightsKit.missedChip(m.wrong, lang: state.lang))
                }
            }
            .padding(.horizontal, 16)
            .card(padding: 0)
        }
    }
}
