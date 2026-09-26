import SwiftData
import SwiftUI

@main
struct KaizenApp: App {

    /// On-device only. No CloudKit, no backend — see the README.
    private let container: ModelContainer = {
        let schema = Schema([PlanTargets.self, WeightEntry.self, CheckIn.self, ProgressPhoto.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            // A prototype should not silently start with a broken store.
            fatalError("Could not create the Kaizen model container: \(error)")
        }
    }()

    @State private var health = HealthKitService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(health)
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
