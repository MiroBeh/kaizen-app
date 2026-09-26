import SwiftData
import SwiftUI

/// Tab 2 — edit the planned values.
///
/// Edits are held locally and written on Save, so a half-finished macro split
/// never lands on the Stats screen. `Revert` is available while dirty.
struct PlanView: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthKitService.self) private var health

    @Query private var plans: [PlanTargets]

    @State private var draft = PlanDraft()
    @State private var loadedDraft = false
    @State private var showManualEntry = false
    @State private var confirmation: String?

    private var plan: PlanTargets { plans.first ?? PlanTargets.current(in: context) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                nutritionPanel
                activityPanel
                weightDataPanel

                Button("SAVE TARGETS") { save() }
                    .buttonStyle(HUDFilledButtonStyle())
                    .disabled(!isDirty)
                    .opacity(isDirty ? 1 : 0.4)

                if isDirty {
                    Button("REVERT CHANGES") { draft = PlanDraft(plan) }
                        .buttonStyle(HUDOutlineButtonStyle())
                }

                if let confirmation {
                    HStack(spacing: 8) {
                        HUDStatusDot()
                        Text(confirmation).hudRowLabel(11, color: HUD.secondary)
                    }
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(HUD.background)
        .animation(.easeOut(duration: 0.2), value: isDirty)
        .sheet(isPresented: $showManualEntry) {
            ManualWeightEntryView()
        }
        .onAppear {
            // Only seed the draft once, so returning to the tab keeps edits.
            guard !loadedDraft else { return }
            draft = PlanDraft(plan)
            loadedDraft = true
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("WEEKLY TARGETS").hudEyebrow()
            Text("PLAN").hudTitle()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(HUD.background)
    }

    // MARK: - Panels

    private var nutritionPanel: some View {
        HUDPanel(padding: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("DAILY NUTRITION").hudSectionLabel()
                    .padding(.bottom, 4)

                HUDStepperRow(
                    label: "KCAL",
                    value: $draft.calories,
                    step: 50,
                    range: 1000...6000,
                    format: { $0.hudGrouped }
                )
                HUDStepperRow(label: "PROTEIN · G", value: $draft.proteinGrams, step: 5, range: 0...400)
                HUDStepperRow(label: "FAT · G", value: $draft.fatGrams, step: 5, range: 0...250)
                HUDStepperRow(label: "CARBS · G", value: $draft.carbsGrams, step: 5, range: 0...700)

                HStack(spacing: 8) {
                    HUDStatusDot(active: draft.macrosMatchCalories)
                    Text(macroConsistencyText)
                        .hudRowLabel(11, color: HUD.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var activityPanel: some View {
        HUDPanel(padding: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ACTIVITY").hudSectionLabel()
                    .padding(.bottom, 4)

                HUDStepperRow(
                    label: "STEPS / DAY",
                    value: $draft.stepsPerDay,
                    step: 500,
                    range: 0...40_000,
                    format: { $0.hudGrouped }
                )
                HUDStepperRow(
                    label: "CARDIO / WEEK",
                    value: $draft.cardioSessionsPerWeek,
                    step: 1,
                    range: 0...14
                )
                HUDStepperRow(
                    label: "MIN / SESSION",
                    value: $draft.cardioMinutesPerSession,
                    step: 5,
                    range: 0...180
                )

                HStack(spacing: 8) {
                    HUDStatusDot(active: draft.totalCardioMinutes > 0)
                    Text("\(draft.totalCardioMinutes) MIN CARDIO PER WEEK")
                        .hudRowLabel(11, color: HUD.secondary)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var weightDataPanel: some View {
        HUDPanel(padding: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("WEIGHT DATA").hudSectionLabel()
                    Spacer()
                    Text("APPLE HEALTH · \(health.isAvailable ? health.status.label : "UNAVAILABLE")")
                        .hudSectionLabel()
                }

                HStack(spacing: 8) {
                    Button(health.isSyncing ? "IMPORTING…" : "IMPORT NOW") {
                        Task { await importFromHealth() }
                    }
                    .buttonStyle(HUDOutlineButtonStyle(emphasised: true))
                    .disabled(health.isSyncing || !health.isAvailable)
                    .opacity(health.isAvailable ? 1 : 0.4)

                    Button("+ MANUAL ENTRY") { showManualEntry = true }
                        .buttonStyle(HUDOutlineButtonStyle())
                }

                if let error = health.lastError {
                    Text(error.uppercased())
                        .font(.hudLabel(10))
                        .foregroundStyle(HUD.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Derived

    private var isDirty: Bool { loadedDraft && draft != PlanDraft(plan) }

    private var macroConsistencyText: String {
        let macroCalories = draft.caloriesFromMacros.hudGrouped
        if draft.macrosMatchCalories {
            return "MACROS = \(macroCalories) KCAL · MATCHES TARGET"
        }
        let delta = draft.macroCalorieDelta
        let sign = delta > 0 ? "+" : "−"
        return "MACROS = \(macroCalories) KCAL · \(sign)\(abs(delta)) VS TARGET"
    }

    // MARK: - Actions

    private func save() {
        draft.apply(to: plan)
        plan.updatedAt = .now
        try? context.save()

        confirmation = "TARGETS SAVED \(Date.now.formatted(.dateTime.hour().minute()))"
        Task {
            try? await Task.sleep(for: .seconds(3))
            confirmation = nil
        }
    }

    private func importFromHealth() async {
        if health.status != .authorised {
            await health.requestAuthorization()
        }
        let inserted = await health.importWeights(since: nil, into: context)
        confirmation = inserted > 0
            ? "IMPORTED \(inserted) WEIGHT \(inserted == 1 ? "ENTRY" : "ENTRIES")"
            : "NO NEW WEIGHT DATA"
    }
}

/// Editable copy of `PlanTargets`, so the live model is only touched on save.
private struct PlanDraft: Equatable {
    var calories = 2450
    var proteinGrams = 180
    var fatGrams = 70
    var carbsGrams = 275
    var stepsPerDay = 10_000
    var cardioSessionsPerWeek = 3
    var cardioMinutesPerSession = 30

    init() {}

    init(_ plan: PlanTargets) {
        calories = plan.calories
        proteinGrams = plan.proteinGrams
        fatGrams = plan.fatGrams
        carbsGrams = plan.carbsGrams
        stepsPerDay = plan.stepsPerDay
        cardioSessionsPerWeek = plan.cardioSessionsPerWeek
        cardioMinutesPerSession = plan.cardioMinutesPerSession
    }

    func apply(to plan: PlanTargets) {
        plan.calories = calories
        plan.proteinGrams = proteinGrams
        plan.fatGrams = fatGrams
        plan.carbsGrams = carbsGrams
        plan.stepsPerDay = stepsPerDay
        plan.cardioSessionsPerWeek = cardioSessionsPerWeek
        plan.cardioMinutesPerSession = cardioMinutesPerSession
    }

    var caloriesFromMacros: Int { proteinGrams * 4 + fatGrams * 9 + carbsGrams * 4 }
    var macroCalorieDelta: Int { caloriesFromMacros - calories }
    var macrosMatchCalories: Bool { abs(macroCalorieDelta) <= 25 }
    var totalCardioMinutes: Int { cardioSessionsPerWeek * cardioMinutesPerSession }
}
