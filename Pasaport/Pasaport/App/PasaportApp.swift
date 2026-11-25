import SwiftUI

@main
struct PasaportApp: App {
    @State private var state = AppState()
    @State private var router = Router()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .environment(router)
        }
    }
}
