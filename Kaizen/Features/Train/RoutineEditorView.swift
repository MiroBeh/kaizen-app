import SwiftData
import SwiftUI

/// Builds a Routine: its name, and its exercises in order with what each one
/// asks for.
///
/// Editing a Routine **cannot touch past Sessions**, and cannot change a Session
/// already in progress either — a Session Exercise holds its own copy of the
/// Prescription, taken when the exercise came up.
struct RoutineEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var routine: Routine

    @State private var showingPicker = false
    @State private var editingPrescription: RoutineExercise?

    var body: some View {
        List {
            Section {
                TextField(
                    "",
                    text: $routine.name,
                    prompt: Text("ROUTINE NAME").foregroundStyle(HUD.dim)
                )
                .textFieldStyle(.plain)
                .font(.hudDisplay(22))
                .foregroundStyle(HUD.accent)
                .tint(HUD.accent)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
                .frame(height: 52)
                .hudRow()
            }

            Section {
                ForEach(routine.orderedExercises, id: \.persistentModelID) { row in
                    Button {
                        editingPrescription = row
                    } label: {
                        exerciseRow(row)
                    }
                    .buttonStyle(.plain)
                    .hudRow()
                }
                // Removing an exercise deletes the Routine Exercise and
                // renumbers. It touches no Session.
                .onDelete { offsets in
                    for row in offsets.map({ routine.orderedExercises[$0] }) {
                        routine.remove(row, in: context)
                    }
                    try? context.save()
                }
                // Drag to reorder, which is the only thing that ever writes a
                // `position` here.
                .onMove { source, destination in
                    reposition(routine.exercises, from: source, to: destination)
                    try? context.save()
                }
            } header: {
                HStack(spacing: 8) {
                    Text("EXERCISES").hudSectionLabel()
                    HUDRule()
                }
                .padding(.bottom, 2)
            } footer: {
                if routine.exercises.isEmpty {
                    Text("A ROUTINE IS A LIST OF EXERCISES YOU BUILD ONCE AND TRAIN FROM REPEATEDLY.")
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.dim)
                        .padding(.top, 6)
                } else {
                    Text("DRAG TO REORDER · SWIPE TO REMOVE · TAP A ROW FOR ITS PLAN")
                        .font(.hudLabel(8))
                        .foregroundStyle(HUD.dim)
                        .padding(.top, 6)
                }
            }

            Section {
                Button("+  ADD EXERCISE") { showingPicker = true }
                    .buttonStyle(HUDOutlineButtonStyle(emphasised: true))
                    .hudRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(HUD.background)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .navigationBarHidden(true)
        .sheet(isPresented: $showingPicker) {
            // The picker never filters or greys out an exercise already in the
            // Routine: the same one may legitimately appear twice.
            ExercisePickerView { exercise in
                let row = routine.append(exercise, in: context)
                try? context.save()
                // Adding an exercise opens its Prescription editor immediately,
                // with the fields empty, so the Routine never holds a number
                // the user did not choose.
                editingPrescription = row
            }
        }
        .sheet(isPresented: Binding(
            get: { editingPrescription != nil },
            set: { if !$0 { editingPrescription = nil } }
        )) {
            if let row = editingPrescription {
                PrescriptionEditorView(row: row)
            }
        }
        .onDisappear(perform: discardIfAbandoned)
    }

    // MARK: - Rows

    private func exerciseRow(_ row: RoutineExercise) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text((row.exercise?.name ?? "UNKNOWN EXERCISE").uppercased())
                    .font(.hudLabel(13))
                    // A hidden exercise stays in its Routine, dimmed, and still
                    // becomes a Session Exercise: a hide can never silently
                    // change what a Routine trains.
                    .foregroundStyle(row.exercise?.isHidden == true ? HUD.dim : HUD.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if row.exercise?.isHidden == true {
                    Text("HIDDEN — STILL TRAINED").font(.hudLabel(8)).foregroundStyle(HUD.dim)
                }
            }
            Spacer(minLength: 0)
            Text(row.prescription?.summary ?? "NO PLAN")
                .font(.hudDisplay(14))
                .foregroundStyle(row.prescription == nil ? HUD.dim : HUD.accent)
        }
        .frame(minHeight: HUD.tapTarget)
        .contentShape(.rect)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Button("‹  TRAIN") { dismiss() }
                .font(.hudLabel(11))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
            Spacer(minLength: 0)
            Text("ROUTINE").hudSectionLabel()
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    /// A Routine editor backed out of without a name or a single exercise
    /// leaves nothing behind — the same instinct as a Session that finished
    /// holding no sets.
    private func discardIfAbandoned() {
        guard routine.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              routine.exercises.isEmpty
        else {
            try? context.save()
            return
        }
        context.delete(routine)
        try? context.save()
    }
}

/// The Prescription editor: a set count, a rep target, and a weight.
///
/// Sets and reps are required. The weight goes through `SetWeightInput`, so a
/// blank *or* a `0` both mean no prescribed load — which is right for a pull-up.
/// Nothing is defaulted: the fields open empty.
struct PrescriptionEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let row: RoutineExercise

    private enum Field: Hashable { case sets, reps, weight }

    @State private var sets = ""
    @State private var reps = ""
    @State private var weight = ""
    @FocusState private var focus: Field?

    private var setCount: Int? { SetRepsInput(sets).value }
    private var repCount: Int? { SetRepsInput(reps).value }
    private var isComplete: Bool { setCount != nil && repCount != nil && SetWeightInput(weight) != .rejected }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text((row.exercise?.name ?? "UNKNOWN EXERCISE").uppercased())
                        .font(.hudDisplay(20))
                        .foregroundStyle(HUD.accent)

                    HStack(spacing: 8) {
                        HUDNumberField(kind: .reps, text: $sets, label: "SETS", size: 24, focus: $focus, equals: .sets)
                        HUDNumberField(kind: .weight, text: $weight, size: 24, focus: $focus, equals: .weight)
                        HUDNumberField(kind: .reps, text: $reps, size: 24, focus: $focus, equals: .reps)
                    }

                    Text(preview)
                        .font(.hudDisplay(16))
                        .foregroundStyle(isComplete ? HUD.primary : HUD.dim)

                    Text("A PLAN, NEVER A CAP. LEAVE THE WEIGHT EMPTY FOR NO LOAD — A PULL-UP ASKS FOR NONE.")
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(HUD.screenPadding)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("SAVE PLAN", action: save)
                    .buttonStyle(HUDFilledButtonStyle())
                    .disabled(!isComplete)
                    .opacity(isComplete ? 1 : 0.4)
                    .padding(HUD.screenPadding)
                    .background(HUD.chrome)
                    .overlay(alignment: .top) { HUDDivider() }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack {
                    Text("THE PLAN").hudSectionLabel(HUD.accent)
                    Spacer(minLength: 0)
                    Button("CANCEL") { dismiss() }
                        .font(.hudLabel(10))
                        .foregroundStyle(HUD.secondary)
                        .frame(minHeight: HUD.tapTarget)
                }
                .padding(.horizontal, HUD.screenPadding)
                .background(HUD.background)
                .overlay(alignment: .bottom) { HUDDivider() }
            }
            .background(HUD.background)
            .navigationBarHidden(true)
        }
        .onAppear {
            // An existing plan comes back as it was; a new one opens empty.
            guard let prescription = row.prescription else { return }
            sets = String(prescription.sets)
            reps = String(prescription.reps)
            weight = prescription.weightKilograms.map(\.hudSetWeight) ?? ""
        }
    }

    private var preview: String {
        guard let setCount, let repCount else { return "SETS × KG × REPS" }
        return Prescription(sets: setCount, reps: repCount, weightKilograms: prescribedWeight).summary
    }

    /// A blank field and a typed `0` are the same claim: no prescribed load.
    private var prescribedWeight: Double? {
        switch SetWeightInput(weight) {
        case .kilograms(let kilograms): kilograms
        case .noWeight, .rejected: nil
        }
    }

    private func save() {
        guard let setCount, let repCount else { return }
        row.prescription = Prescription(sets: setCount, reps: repCount, weightKilograms: prescribedWeight)
        try? context.save()
        dismiss()
    }
}

extension View {
    /// A `List` row that keeps the HUD's own surfaces: no system background, no
    /// separator, no inset.
    func hudRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 2, leading: HUD.screenPadding, bottom: 2, trailing: HUD.screenPadding))
    }
}
