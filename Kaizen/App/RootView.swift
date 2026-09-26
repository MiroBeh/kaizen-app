import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthKitService.self) private var health

    @State private var tab: AppTab = LaunchOptions.startTab ?? .stats
    @State private var didBootstrap = false

    var body: some View {
        ZStack {
            HUD.background.ignoresSafeArea()

            VStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                HUDTabBar(selection: $tab)
            }

            HUDScanlines()
        }
        .task { await bootstrap() }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .stats:
            StatsView()
        case .plan:
            PlanView()
        case .progress:
            NavigationStack {
                #if DEBUG
                if LaunchOptions.shouldOpenCompare {
                    DebugCompareRoot()
                } else {
                    CheckInsView()
                }
                #else
                CheckInsView()
                #endif
            }
        }
    }

    /// First-launch setup: seed demo content, then try to pull real weights from
    /// Apple Health. Runs once per app session.
    private func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        if LaunchOptions.shouldResetData {
            SampleData.reset(in: context)
        } else {
            SampleData.seedIfNeeded(in: context)
        }

        guard health.isAvailable else { return }
        // Only sync what's new after the first full import. This never prompts:
        // the permission sheet belongs behind an explicit tap on Sync or
        // Import, not in front of a user who has not seen the app yet.
        let latest = try? context.fetch(
            FetchDescriptor<WeightEntry>(
                predicate: #Predicate { $0.sourceRaw == "appleHealth" },
                sortBy: [SortDescriptor(\.date, order: .reverse)]
            )
        ).first
        await health.importWeights(since: latest?.date, into: context, promptIfNeeded: false)
    }
}
