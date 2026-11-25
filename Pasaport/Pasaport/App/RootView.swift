import SwiftUI

/// Decides between onboarding and the main tabs, and presents the lesson player.
struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if state.profile.onboarded {
                tabs
                    // The pages behind an open lesson recede a little, like a booklet lying under the open one.
                    .scaleEffect(router.activePlan == nil ? 1 : 0.94)
                    .opacity(router.activePlan == nil ? 1 : 0)
                    .accessibilityHidden(router.activePlan != nil)

                if let plan = router.activePlan {
                    LessonView(plan: plan, onClose: { close() }, onStartNext: { next in
                        // Close this session's cover first, then open the follow-up one.
                        close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { router.start(next) }
                    })
                    .id(plan.id)
                    .transition(reduceMotion ? .opacity : .bookOpen(rtl: state.lang.isRTL))
                    .zIndex(1)
                }
            } else {
                OnboardingView {
                    // `profile.onboarded` is set by the onboarding itself; nothing else to do.
                }
            }
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.86), value: router.activePlan?.id)
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        .onAppear {
            Feedback.apply(profile: state.profile)
            Reminders.sync(profile: state.profile)
            applyLaunchArguments()
        }
        .onChange(of: state.profile) { old, profile in
            Feedback.apply(profile: profile)
            // The reminder text follows the interface language.
            if profile.reminderOn, old.lang != profile.lang {
                Reminders.schedule(hour: profile.reminderHour, minute: profile.reminderMinute, lang: profile.lang)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { state.retryLoadIfNeeded() } else { Speech.shared.stop() }
        }
    }

    private func close() {
        Speech.shared.stop()
        router.activePlan = nil
    }

    // MARK: Tabs

    /// All four sections stay alive (so scroll positions and the chat survive switching);
    /// the index at the bottom chooses which page is on top.
    private var tabs: some View {
        ZStack {
            page(.roadmap) { RoadmapView() }
            page(.practice) { PracticeView() }
            page(.tutor) { TutorView() }
            page(.progress) { ProgressTabView() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PageIndexBar()
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: router.tab)
    }

    private func page<Content: View>(_ tab: AppTab, @ViewBuilder _ content: () -> Content) -> some View {
        let active = router.tab == tab
        return content()
            .opacity(active ? 1 : 0)
            .offset(y: active ? 0 : 6)
            .allowsHitTesting(active)
            .accessibilityHidden(!active)
            .zIndex(active ? 1 : 0)
    }

    /// Launch arguments for automated checks: `-tab practice|tutor|progress`, `-lesson <lessonId>|first`.
    private func applyLaunchArguments() {
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "tab") {
        case "practice": router.tab = .practice
        case "tutor": router.tab = .tutor
        case "progress": router.tab = .progress
        default: break
        }
        if let wanted = defaults.string(forKey: "lesson") {
            let lesson = wanted == "first" ? state.content.orderedLessons.first : state.content.lessonIndex[wanted]
            if let lesson {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { router.start(SessionBuilder.lesson(lesson)) }
            }
        }
    }
}

// MARK: - Page index (tab bar)

/// The app's navigation, drawn as the index along the bottom edge of a passport page:
/// four entries, the current one marked with a stitched underline that slides between them.
struct PageIndexBar: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    @Namespace private var marker

    private var items: [(tab: AppTab, symbol: String, title: String)] {
        [
            (.roadmap, "map", state.t("המסלול", "Route")),
            (.practice, "figure.strengthtraining.traditional", state.t("תרגול", "Practice")),
            (.tutor, "bubble.left.and.text.bubble.right", "Râsu"),
            (.progress, "person.text.rectangle", state.t("הדרכון שלי", "My passport")),
        ]
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.tab) { item in
                let selected = router.tab == item.tab
                Button {
                    guard !selected else { return }
                    Haptics.tap()
                    router.tab = item.tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 20, weight: selected ? .semibold : .regular))
                            .symbolVariant(selected ? .fill : .none)
                            .frame(height: 24)
                        Text(item.title)
                            .font(.fun(11, selected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        ZStack {
                            Color.clear.frame(width: 22, height: 6)
                            if selected {
                                StitchMark(color: Theme.burgundy.main)
                                    .frame(width: 22, height: 6)
                                    .matchedGeometryEffect(id: "marker", in: marker)
                            }
                        }
                    }
                    .foregroundStyle(selected ? Theme.text : Theme.textSoft)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 6)
        .background(
            Theme.card
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        )
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: router.tab)
    }
}

// MARK: - Opening a lesson

/// A lesson opens like the cover of a booklet swinging on its spine, and closes the same way.
struct BookOpen: ViewModifier {
    var progress: Double
    var rtl: Bool

    func body(content: Content) -> some View {
        // Hebrew booklets have their spine on the right.
        content
            .rotation3DEffect(.degrees((rtl ? 1 : -1) * 78 * (1 - progress)), axis: (x: 0, y: 1, z: 0),
                              anchor: rtl ? .trailing : .leading, perspective: 0.5)
            .opacity(progress < 0.15 ? progress / 0.15 : 1)
    }
}

extension AnyTransition {
    static func bookOpen(rtl: Bool) -> AnyTransition {
        .modifier(active: BookOpen(progress: 0, rtl: rtl), identity: BookOpen(progress: 1, rtl: rtl))
    }
}
