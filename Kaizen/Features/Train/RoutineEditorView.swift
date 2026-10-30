import SwiftData
import SwiftUI

/// Builds a Routine: its name, and its exercises in order with how many sets
/// each one asks for.
///
/// Editing a Routine **cannot touch past Sessions**, and cannot change a Session
/// already in progress either — a Session Exercise holds its own copy of the set
/// count, taken when the exercise came up.
struct RoutineEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var routine: Routine

    @State private var showingPicker = false
    @State private var editingSets: RoutineExercise?

    var body: some View {
        List {
            Section {
                TextField(
                    "",
                    text: $routine.name,
                    prompt: Text("ROUTINE NAME").foregroundStyle(HUD.tertiary)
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
                        editingSets = row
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
                    Text("A routine is a list of exercises you build once and train from repeatedly.")
                        .font(.footnote)
                        .foregroundStyle(HUD.tertiary)
                        .padding(.top, 6)
                } else {
                    Text("Drag to reorder, swipe to remove, tap a row for its sets.")
                        .font(.footnote)
                        .foregroundStyle(HUD.tertiary)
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
            // Building a Routine is picking several, so the picker stages them
            // and hands the whole list over at once — one visit instead of one
            // per exercise. It never filters or greys out an exercise already in
            // the Routine: the same one may legitimately appear twice.
            ExercisePickerView(mode: .many { picked in
                let added = picked.map { routine.append($0, in: context) }
                try? context.save()
                // One exercise still opens its set-count editor immediately,
                // with the field empty, so the Routine never holds a number the
                // user did not choose. Several do not: six sheets in a row is
                // not a flow, and they land reading NO SETS — a state the row
                // already has, and a tap each to fill in.
                if added.count == 1 { editingSets = added.first }
            })
        }
        .sheet(isPresented: Binding(
            get: { editingSets != nil },
            set: { if !$0 { editingSets = nil } }
        )) {
            if let row = editingSets {
                PrescribedSetsEditorView(row: row)
            }
        }
        .onDisappear(perform: discardIfAbandoned)
    }

    // MARK: - Rows

    private func exerciseRow(_ row: RoutineExercise) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(row.exerciseName.uppercased())
                    .font(.hudLabel(13))
                    // A hidden exercise stays in its Routine, dimmed, and still
                    // becomes a Session Exercise: a hide can never silently
                    // change what a Routine trains.
                    .foregroundStyle(row.exercise?.isHidden == true ? HUD.tertiary : HUD.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if row.exercise?.isHidden == true {
                    Text("HIDDEN — STILL TRAINED").font(.hudLabel(8)).foregroundStyle(HUD.tertiary)
                }
            }
            Spacer(minLength: 0)
            Text(row.prescriptionSummary ?? String(localized: "NO SETS"))
                .font(.hudDisplay(14))
                .foregroundStyle(row.prescribedSets == nil ? HUD.tertiary : HUD.accent)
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
            Text("ROUTINE")
                .font(.hudDisplay(22))
                .foregroundStyle(HUD.accent)
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    /// A Routine editor backed out of without a name or a single exercise
    /// leaves the list — the same instinct as a Session that finished holding
    /// no sets. This may be an old Routine emptied to be rebuilt, whose past
    /// Sessions still need its name, so `discard` tombstones unless nothing
    /// was ever trained under it.
    private func discardIfAbandoned() {
        guard routine.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              routine.exercises.isEmpty
        else {
            try? context.save()
            return
        }
        routine.discard(in: context)
    }
}

/// The set-count editor: how many sets this exercise asks for, and nothing
/// else.
///
/// There is no weight field and no rep field, because neither is a thing a
/// Routine can say. `3 × 80 × 10` is a plan that is wrong by the second set —
/// the weight and the reps are chosen set by set, against what the bar actually
/// feels like, and the logging screen is where they get typed. What the Routine
/// settles at a desk is how many times you are going to do it.
///
/// Nothing is defaulted: the field opens empty.
struct PrescribedSetsEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let row: RoutineExercise

    private enum Field: Hashable { case sets }

    @State private var sets = ""
    @FocusState private var focus: Field?

    private var setCount: Int? { SetRepsInput(sets).value }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(row.exerciseName.uppercased())
                        .font(.hudDisplay(20))
                        .foregroundStyle(HUD.accent)

                    HUDNumberField(
                        kind: .reps,
                        text: $sets,
                        label: "SETS",
                        size: 24,
                        focus: $focus,
                        equals: .sets
                    )

                    Text(preview)
                        .font(.hudDisplay(16))
                        .foregroundStyle(setCount == nil ? HUD.tertiary : HUD.primary)

                    Text("A plan, never a cap — a fourth set of three costs one tap. The weight and the reps are typed set by set, while you train.")
                        .font(.footnote)
                        .foregroundStyle(HUD.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(HUD.screenPadding)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("SAVE SETS", action: save)
                    .buttonStyle(HUDFilledButtonStyle())
                    .disabled(setCount == nil)
                    .opacity(setCount == nil ? 0.4 : 1)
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
            // An existing count comes back as it was; a new one opens empty.
            guard let prescribedSets = row.prescribedSets else { return }
            sets = String(prescribedSets)
        }
    }

    private var preview: String {
        guard let setCount else { return String(localized: "SETS") }
        return SessionCaption.setCount(setCount)
    }

    private func save() {
        guard let setCount else { return }
        row.prescribedSets = setCount
        try? context.save()
        dismiss()
    }
}
