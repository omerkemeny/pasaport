import SwiftUI

/// "Before you start": what a lesson teaches, shown before its first question the first time it is opened.
/// The lesson's new words with their meanings, then the part of the unit guide that explains its rule.
/// Nothing is asked here and nothing plays by itself; each word has a speaker to tap.
struct LessonPrimer: View {
    @Environment(AppState.self) private var state
    let lesson: Lesson
    let unit: CourseUnit
    let teach: LessonTeach
    /// Starts the questions. Nil when the page is reopened from inside the lesson, for reference.
    var onStart: (() -> Void)?
    var onClose: () -> Void

    @State private var showGuide = false

    private var accent: Accent {
        state.content.sectionOfUnit[unit.id].map { Theme.accent(named: $0.color) } ?? Theme.blue
    }

    private var guideCards: [GuideCard] {
        teach.g.filter { $0 >= 0 && $0 < unit.guide.count }.map { unit.guide[$0] }
    }

    private var lessonNumber: Int { (unit.lessons.firstIndex(of: lesson) ?? 0) + 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.textSoft)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.t("סגירה", "Close"))
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    words
                    if !guideCards.isEmpty { rule }
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 20)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onStart {
                VStack(spacing: 0) {
                    Rectangle().fill(Theme.line).frame(height: 2)
                    BigButton(title: state.t("מתחילים", "Start"), accent: accent, icon: "arrow.forward", action: onStart)
                        .padding(.horizontal, 18)
                        .padding(.top, 12)
                        .padding(.bottom, 10)
                }
                .background(Theme.card.ignoresSafeArea(edges: .bottom))
            }
        }
        .background(PaperBackground().ignoresSafeArea())
        .sheet(isPresented: $showGuide) {
            GuideSheet(unit: unit).environment(state)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Rosette(petals: 14, depth: 0.22, strands: 3)
                    .stroke(accent.main.opacity(0.8), lineWidth: 0.9)
                Circle().fill(accent.soft).padding(11)
                IconGlyph(unit.icon, size: 20, weight: .semibold).foregroundStyle(accent.ink)
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.t("שיעור \(lessonNumber) מתוך \(unit.lessons.count) · לפני שמתחילים",
                             "Lesson \(lessonNumber) of \(unit.lessons.count) · before you start"))
                    .font(.fun(13, .semibold))
                    .foregroundStyle(accent.ink)
                    .monospacedDigit()
                Text(unit.titleRo)
                    .font(.print(24, .bold))
                    .foregroundStyle(Theme.text)
                    .environment(\.layoutDirection, .leftToRight)
                Text(state.t(lesson.title))
                    .font(.fun(15, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: state.t("מילים חדשות בשיעור", "New words in this lesson"))
            VStack(spacing: 0) {
                ForEach(Array(teach.w.enumerated()), id: \.element.id) { i, word in
                    HStack(alignment: .center, spacing: 12) {
                        SpeakerButton(text: word.r, size: 34, accent: accent)
                        Text(word.r)
                            .font(.print(19, .bold))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 10)
                        Text(word.meaning(state.lang))
                            .font(.fun(16, .medium))
                            .foregroundStyle(Theme.textSoft)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                            .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    // Romanian on the left, its meaning on the right, in both interface languages.
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityElement(children: .combine)
                    if i < teach.w.count - 1 {
                        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 60)
                    }
                }
            }
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            Text(state.t("בתוך השאלות: מילה חדשה מופיעה עם הפירוש מתחתיה. הקישו על כל מילה ברומנית כדי לראות מה היא אומרת.",
                         "Inside the questions: a new word comes with its meaning underneath. Tap any Romanian word to see what it means."))
                .font(.fun(13, .medium))
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rule: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: state.t("מה צריך לדעת", "What you need to know"))
            ForEach(guideCards) { card in
                GuideCardView(card: card)
            }
            if unit.guide.count > guideCards.count {
                Button { showGuide = true } label: {
                    Label(state.t("כל ההסבר של היחידה", "The unit's full guide"), systemImage: "book")
                        .font(.fun(14, .semibold))
                        .foregroundStyle(Theme.blue.ink)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 40)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.lineStrong, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
