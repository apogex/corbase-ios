import SwiftUI

@main
struct CorbaseSyncApp: App {
    var body: some Scene {
        WindowGroup {
            SceneRootContainer()
        }
    }
}

/// Holds the scene-scoped `@Observable` store so folding/unfolding on iPhone Duo
/// never resets the selected period, custom dates, progress, or pending archive.
private struct SceneRootContainer: View {
    @State private var store = AppStore()

    var body: some View {
        RootView(store: store)
    }
}
