import SwiftData
import SwiftUI

/// The one way a weigh-in gets into the app. Not a fallback any more — the
/// Apple Health import it used to stand in for is gone, so this is the whole of
/// how body weight is recorded. See ADR 0006.
struct ManualWeightEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var kilograms: Double = 82.0
    @State private var date: Date = .now

    var body: some View {
        NavigationStack {
            ZStack {
                HUD.background.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    HUDPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("WEIGHT").hudSectionLabel()

                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(String(format: "%.1f", kilograms))
                                    .hudReadout(44)
                                    .monospacedDigit()
                                Text("KG").hudUnit()
                            }

                            // 0.1 kg steps: finer than a scale's own precision
                            // isn't worth the tap cost.
                            Slider(value: $kilograms, in: 30...250, step: 0.1)
                                .tint(HUD.accent)
                                .accessibilityLabel("Weight in kilograms")

                            HStack(spacing: 8) {
                                Button("−0.1") { kilograms = max(30, kilograms - 0.1) }
                                    .buttonStyle(HUDOutlineButtonStyle())
                                Button("+0.1") { kilograms = min(250, kilograms + 0.1) }
                                    .buttonStyle(HUDOutlineButtonStyle())
                            }
                        }
                    }

                    HUDPanel {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("DATE").hudSectionLabel()
                            DatePicker(
                                "Date",
                                selection: $date,
                                in: ...Date.now,
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .labelsHidden()
                            .datePickerStyle(.compact)
                            .colorScheme(.dark)
                        }
                    }

                    Spacer()

                    Button("ADD ENTRY") { addEntry() }
                        .buttonStyle(HUDFilledButtonStyle())
                }
                .padding(HUD.screenPadding)
            }
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("MANUAL ENTRY").hudSectionLabel(HUD.primary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("CANCEL") { dismiss() }
                        .font(.hudLabel(12))
                        .foregroundStyle(HUD.secondary)
                }
            }
            .toolbarBackground(HUD.chrome, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .onAppear { seedFromLatestEntry() }
    }

    /// Start from the most recent weight — the next one is almost always close.
    private func seedFromLatestEntry() {
        var descriptor = FetchDescriptor<WeightEntry>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        if let latest = try? context.fetch(descriptor).first {
            kilograms = latest.kilograms
        }
    }

    private func addEntry() {
        context.insert(
            WeightEntry(
                date: date,
                kilograms: (kilograms * 10).rounded() / 10,
                source: .manual
            )
        )
        try? context.save()
        dismiss()
    }
}
