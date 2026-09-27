import SwiftData
import SwiftUI

@main
struct KaizenApp: App {

    /// Opened once, up front: see `ModelStore` for why this cannot be a
    /// `fatalError` on failure.
    private let store = ModelStore.open()

    @State private var health = HealthKitService()

    var body: some Scene {
        WindowGroup {
            RootView(storeQuarantine: store.quarantine)
                .environment(health)
                .preferredColorScheme(.dark)
        }
        .modelContainer(store.container)
    }
}
