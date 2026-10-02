import SwiftData
import SwiftUI

struct RootView: View {
    /// Set when the store on disk could not be read and was set aside; see
    /// `ModelStore`. Surfaced as a banner rather than swallowed, because the
    /// data is recoverable only if the user knows to go and get it.
    var storeQuarantine: ModelStore.Quarantine?

    @Environment(\.modelContext) private var context
    @Environment(HealthKitService.self) private var health

    @State private var tab: AppTab = LaunchOptions.startTab ?? .stats
    @State private var didBootstrap = false
    @State private var showStoreNotice = true

    var body: some View {
        ZStack {
            HUD.background.ignoresSafeArea()

            VStack(spacing: 0) {
                if let storeQuarantine, showStoreNotice {
                    StoreNoticeBanner(quarantine: storeQuarantine) {
                        showStoreNotice = false
                    }
                }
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
        case .train:
            TrainView()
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

    /// First-launch setup: make sure there are plan targets, seed demo content if
    /// this build is meant to have it, then try to pull real weights from Apple
    /// Health. Runs once per app session.
    private func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        // The exercise catalog is the app's own content rather than demo
        // content, so it seeds on a real device too — and before anything that
        // might want an `Exercise` to point at. Idempotent, and keyed on a
        // version held in the store, so a later release's entries arrive and a
        // relaunch cannot double-seed.
        ExerciseCatalog.seedIfNeeded(in: context)

        if LaunchOptions.shouldResetData {
            SampleData.reset(in: context)
        } else if LaunchOptions.shouldSeedSampleData {
            SampleData.seedIfNeeded(in: context)
        } else {
            // No demo content on a real device — but the Plan screen still needs
            // something to edit, so the defaults are written on first launch.
            _ = PlanTargets.current(in: context)
            try? context.save()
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

/// Tells the user the store was replaced, and where the old one went.
///
/// Deliberately not a sheet or an alert: it must not block the app, and it must
/// not be dismissible by accident before it has been read.
private struct StoreNoticeBanner: View {
    let quarantine: ModelStore.Quarantine
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("STORE UNREADABLE · STARTED EMPTY").hudRowLabel(11, color: HUD.primary)
                Text(location).hudRowLabel(10, color: HUD.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Button(action: dismiss) {
                Text("DISMISS").hudRowLabel(10, color: HUD.secondary)
            }
            .frame(minHeight: HUD.tapTarget)
            .accessibilityLabel("Dismiss store notice")
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.vertical, 10)
        .background(HUD.panelRaised)
        .overlay(alignment: .bottom) { HUDDivider() }
        .accessibilityElement(children: .combine)
    }

    /// The path, relative to the app container, so it is short enough to read on
    /// a phone and still enough to find the file with.
    private var location: String {
        "PREVIOUS DATA KEPT AT \(quarantine.directory.lastPathComponent) · RUN scripts/device.sh backup"
    }
}
