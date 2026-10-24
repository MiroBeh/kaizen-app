import SwiftData
import SwiftUI

/// The one way a weigh-in gets into the app. Not a fallback any more — the
/// Apple Health import it used to stand in for is gone, so this is the whole of
/// how body weight is recorded. See ADR 0001.
struct ManualWeightEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var weights: [WeightEntry]

    @State private var typed = ""
    @State private var date: Date = .now
    @FocusState private var focus: Bool?

    /// 30–250 kg, so a slipped decimal (`8.24`) can't be saved as a weigh-in.
    private var kilograms: Double? {
        guard case .kilograms(let kg) = SetWeightInput(typed), (30...250).contains(kg) else { return nil }
        return kg
    }

    /// One weigh-in per day, so a second one can't double-weight a day in the
    /// trend's averages. Correcting a day means deleting its row first.
    private var dayIsLogged: Bool { weights.hasEntry(on: date) }

    var body: some View {
        NavigationStack {
            ZStack {
                HUD.background.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    HUDPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("WEIGHT").hudSectionLabel()

                            HUDNumberField(kind: .weight, text: $typed, size: 44, focus: $focus, equals: true)
                        }
                    }

                    HUDPanel {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("DATE").hudSectionLabel()
                            DatePicker(
                                "Date",
                                selection: $date,
                                in: ...Date.now,
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .datePickerStyle(.compact)
                            .colorScheme(.dark)

                            if dayIsLogged {
                                Text("ALREADY LOGGED · DELETE IT TO CHANGE IT")
                                    .font(.hudLabel(9))
                                    .foregroundStyle(HUD.dim)
                            }
                        }
                    }

                    Spacer()

                    Button("ADD ENTRY") { addEntry() }
                        .buttonStyle(HUDFilledButtonStyle())
                        .disabled(kilograms == nil || dayIsLogged)
                        .opacity(kilograms == nil || dayIsLogged ? 0.4 : 1)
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
        // Keyboard up on open: the weigh-in is read off the scale and typed, nothing else.
        .onAppear { focus = true }
    }

    private func addEntry() {
        guard let kilograms, !dayIsLogged else { return }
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
