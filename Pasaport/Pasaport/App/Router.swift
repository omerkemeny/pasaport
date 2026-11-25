import SwiftUI
import Observation

enum AppTab: Hashable {
    case roadmap, practice, tutor, progress
}

/// App-wide navigation: which tab is showing and which session (lesson / practice) is being played.
/// Any screen can start a session with `router.start(plan)`; RootView presents the player full screen.
@Observable
final class Router {
    var tab: AppTab = .roadmap
    var activePlan: SessionPlan?
    /// Set to open the tutor directly in a mode (e.g. from the practice tab).
    var tutorRequest: TutorRequest?

    func start(_ plan: SessionPlan) {
        guard !plan.exercises.isEmpty else { return }
        activePlan = plan
    }

    func openTutor(_ request: TutorRequest) {
        tutorRequest = request
        tab = .tutor
    }
}

/// A conversation the tutor should start as soon as its tab opens.
enum TutorRequest: Hashable {
    case interview
    case weakSpots
    case explain(unitId: String)
}

extension View {
    /// Full-screen cover on iOS; a large sheet on macOS (used only by the preview harness).
    @ViewBuilder
    func fullScreen<Item: Identifiable, Content: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Content) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, content: content)
        #else
        sheet(item: item, content: content)
        #endif
    }
}
