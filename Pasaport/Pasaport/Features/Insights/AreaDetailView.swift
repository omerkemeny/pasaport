import SwiftUI

/// One skill area in depth: a header page with the area's fields, then a ruled table of every skill
/// with its bar, numbers, level and a practice button.
struct AreaDetailView: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    var area: SkillArea
    @State private var revealed = false

    var body: some View {
        let insight = state.insights.areas.first { $0.area == area }
        let accent = Theme.accent(for: area)
        ScrollView {
            VStack(spacing: 24) {
                if let insight {
                    header(insight, accent: accent)
                    VStack(spacing: 12) {
                        SectionTitle(text: state.t("המיומנויות בתחום", "Skills in this area"))
                        VStack(spacing: 0) {
                            ForEach(Array(insight.skills.enumerated()), id: \.element.id) { i, s in
                                if i > 0 { Hairline() }
                                skillRow(s, accent: accent)
                            }
                        }
                        .padding(.horizontal, 16)
                        .card(padding: 0)
                        .revealOnScroll($revealed, animation: .spring(response: 0.6, dampingFraction: 0.88))
                    }
                } else {
                    InsightEmptyState(text: state.t("אין עדיין תרגילים בתחום הזה.", "There are no exercises in this area yet."))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .revealScrollArea()
        .safeAreaInset(edge: .bottom) {
            BigButton(title: state.t("לתרגל את התחום", "Practice this area"), accent: Theme.blue, icon: "play.fill") {
                router.start(SessionBuilder.area(area, state: state))
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(Theme.bg.opacity(0.96).overlay(alignment: .top) { Hairline() })
        }
        .screenBackground()
        .navigationTitle(state.t(area.title))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func header(_ a: AreaInsight, accent: Accent) -> some View {
        let practiced = a.skills.filter { $0.attempts > 0 }.count
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                GlyphTile(icon: a.area.icon, accent: accent, size: 56)
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.t(a.area.title))
                        .font(.fun(22, .bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    InsightLevelChip(level: a.level)
                }
                Spacer(minLength: 0)
            }
            Hairline()
            FieldStrip(fields: [
                FieldSpec(caption: state.t("שליטה", "Mastery"), value: InsightsKit.pct(a.mastery)),
                FieldSpec(caption: state.t("דיוק אחרון", "Recent accuracy"), value: a.attempts == 0 ? "–" : InsightsKit.pct(a.recentAccuracy)),
                FieldSpec(caption: state.t("תשובות", "Answers"), value: "\(a.attempts)"),
            ], size: 22)
            VStack(alignment: .leading, spacing: 6) {
                InkBar(value: Double(practiced) / Double(max(a.skills.count, 1)), accent: accent, height: 5)
                Text(state.t("תרגלתם \(practiced) מתוך \(a.skills.count) מיומנויות בתחום.", "You practiced \(practiced) of \(a.skills.count) skills in this area."))
                    .font(.fun(13, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private func skillRow(_ s: SkillInsight, accent: Accent) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 8) {
                    Text(state.t(s.skill.title))
                        .font(.fun(16, .semibold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    InsightLevelChip(level: s.level)
                }
                InkBar(value: s.mastery, accent: accent, height: 5, revealed: revealed)
                if s.attempts == 0 {
                    Text(state.t("עוד לא תורגל", "Not practiced yet"))
                        .font(.fun(13, .regular))
                        .foregroundStyle(Theme.textSoft)
                } else {
                    HStack(spacing: 14) {
                        figure(state.t("דיוק", "Accuracy"), InsightsKit.pct(s.accuracy))
                        figure(state.t("תשובות", "Answers"), "\(s.attempts)")
                        figure(state.t("שליטה", "Mastery"), InsightsKit.pct(s.mastery))
                    }
                }
            }
            Button {
                router.start(SessionBuilder.skill(s.skill, state: state))
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PressableStyle(accent: Theme.blue, radius: 12, filled: false))
            .accessibilityLabel(state.t("תרגול \(state.t(s.skill.title))", "Practice \(state.t(s.skill.title))"))
        }
        .padding(.vertical, 14)
    }

    /// Caption and number side by side, small: "Accuracy 72%".
    private func figure(_ caption: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(caption)
                .foregroundStyle(Theme.textSoft)
            Text(value)
                .foregroundStyle(Theme.text)
                .monospacedDigit()
        }
        .font(.fun(13, .medium))
    }
}
