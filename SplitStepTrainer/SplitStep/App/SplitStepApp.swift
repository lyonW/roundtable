import SwiftUI

@main
struct SplitStepApp: App {
    @State private var settingsStore = SettingsStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: settingsStore)
                .preferredColorScheme(.dark)
        }
    }
}
