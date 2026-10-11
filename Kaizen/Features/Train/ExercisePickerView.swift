import SwiftData
import SwiftUI

/// The exercise picker, reached from the Routine editor and from the logging
/// screen — the same one in both places.
///
/// Its only structure is six Muscle Group sections, which at 60–85 entries is
/// about a screen per section. There is no search field: the sections are what
/// make a movement findable, and search is the first thing to add if the catalog
/// ever grows past that bound.
///
/// It **never filters out or greys out** an exercise already added, because the
/// same exercise may legitimately appear twice in a Routine and nothing warns.
struct ExercisePickerView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    /// Hidden exercises are absent, and this toggle is the only way back to one.
    @State private var showsHidden = false
    @State private var creating = false
    @State private var editing: Exercise?

    let onPick: (Exercise) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(MuscleGroup.allCases) { group in
                        let rows = visible.filter { $0.muscleGroup == group }
                        if !rows.isEmpty {
                            section(group, rows: rows)
                        }
                    }

                    if visible.isEmpty {
                        Text("NO EXERCISES. THE CATALOG SEEDS ITSELF AT LAUNCH — ADD ONE OF YOUR OWN BELOW.")
                            .font(.hudLabel(10))
                            .foregroundStyle(HUD.secondary)
                            .padding(.vertical, 20)
                    }
                }
                .padding(.horizontal, HUD.screenPadding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            .background(HUD.background)
            .navigationBarHidden(true)
        }
        .sheet(isPresented: $creating) {
            ExerciseEditorSheet(exercise: nil) { name, group in
                let fresh = Exercise(name: name, muscleGroup: group)
                context.insert(fresh)
                try? context.save()
                // Creating one is how you say you want it: pick it straight
                // away rather than hunting for it in its section.
                onPick(fresh)
                dismiss()
            }
        }
        .sheet(item: $editing) { exercise in
            ExerciseEditorSheet(exercise: exercise) { name, group in
                exercise.name = name
                exercise.muscleGroup = group
                try? context.save()
            } onHide: {
                // Removal is always a soft hide, one path for catalog and custom
                // alike: a pure flag flip that edits no Routine and no Session,
                // and leaves the row as its own tombstone so a catalog bump
                // cannot resurrect it.
                exercise.hiddenAt = exercise.isHidden ? nil : .now
                try? context.save()
            }
        }
    }

    /// Hidden rows are absent unless asked for.
    private var visible: [Exercise] {
        showsHidden ? exercises : exercises.filter { !$0.isHidden }
    }

    // MARK: - Chrome

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("ADD EXERCISE").hudSectionLabel(HUD.accent)
            Spacer(minLength: 0)
            Button("CLOSE") { dismiss() }
                .font(.hudLabel(10))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.bottom, 8)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button("+  NEW EXERCISE") { creating = true }
                .buttonStyle(HUDOutlineButtonStyle(emphasised: true))

            Button {
                showsHidden.toggle()
            } label: {
                Text(showsHidden ? "HIDE HIDDEN EXERCISES" : "SHOW HIDDEN")
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.secondary)
            }
            .frame(minHeight: 32)
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(HUD.chrome)
        .overlay(alignment: .top) { HUDDivider() }
    }

    private func section(_ group: MuscleGroup, rows: [Exercise]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(group.label).hudSectionLabel()
                HUDRule()
            }

            ForEach(rows) { exercise in
                Button {
                    onPick(exercise)
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Text(exercise.name.uppercased())
                            .font(.hudLabel(13))
                            .foregroundStyle(exercise.isHidden ? HUD.dim : HUD.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if exercise.isHidden {
                            Text("HIDDEN").font(.hudLabel(8)).foregroundStyle(HUD.dim)
                        }
                    }
                    .frame(minHeight: HUD.tapTarget, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                // The edit sheet is behind a long press, so the common act —
                // picking one — stays a single tap on the whole row.
                .onLongPressGesture { editing = exercise }
                .overlay(alignment: .bottom) { HUDDivider() }
            }
        }
    }
}

/// Create or edit an exercise: a name and a muscle group, and that is all.
///
/// **Name collisions are not the app's business.** Nothing is detected and
/// nothing is warned: there is no uniqueness on `name`, and a later catalog bump
/// lets two rows with one name coexist without reconciling anything.
struct ExerciseEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    /// `nil` when creating.
    let exercise: Exercise?
    let onSave: (String, MuscleGroup) -> Void
    var onHide: (() -> Void)?

    @State private var name = ""
    @State private var group = MuscleGroup.chest

    private var isEditing: Bool { exercise != nil }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NAME").hudSectionLabel()
                        TextField("", text: $name, prompt: Text("BARBELL BENCH PRESS").foregroundStyle(HUD.dim))
                            .textFieldStyle(.plain)
                            .font(.hudDisplay(18))
                            .foregroundStyle(HUD.accent)
                            .tint(HUD.accent)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .frame(height: 52)
                            .hudSurface(fill: HUD.panelRaised, brackets: false, radius: HUD.controlRadius)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("MUSCLE GROUP").hudSectionLabel()
                        // Six fixed groups, which exist to give the picker its
                        // sections and are read by nothing else.
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(MuscleGroup.allCases) { candidate in
                                HUDFactChip(label: candidate.label, isOn: candidate == group) {
                                    group = candidate
                                }
                            }
                        }
                    }

                    if let exercise {
                        VStack(alignment: .leading, spacing: 8) {
                            Button(exercise.isHidden ? "UNHIDE" : "HIDE") {
                                onHide?()
                                dismiss()
                            }
                            .buttonStyle(HUDOutlineButtonStyle())

                            Text(hideNote(for: exercise))
                                .font(.hudLabel(9))
                                .foregroundStyle(HUD.dim)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(HUD.screenPadding)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button(isEditing ? "SAVE" : "CREATE") {
                    onSave(trimmedName, group)
                    dismiss()
                }
                .buttonStyle(HUDFilledButtonStyle())
                .disabled(trimmedName.isEmpty)
                .opacity(trimmedName.isEmpty ? 0.4 : 1)
                .padding(HUD.screenPadding)
                .background(HUD.chrome)
                .overlay(alignment: .top) { HUDDivider() }
            }
            .background(HUD.background)
            .navigationBarHidden(true)
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack {
                    Text(isEditing ? "EDIT EXERCISE" : "NEW EXERCISE").hudSectionLabel(HUD.accent)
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
        }
        .onAppear {
            name = exercise?.name ?? ""
            group = exercise?.muscleGroup ?? .chest
        }
    }

    /// Renaming is allowed on any exercise, catalog or custom, and history shows
    /// the new name — nothing is snapshotted, the name is read live.
    private func hideNote(for exercise: Exercise) -> String {
        exercise.isHidden
            ? "IT COMES BACK TO THE PICKER. NOTHING ELSE CHANGES."
            : "IT LEAVES THE PICKER. ROUTINES AND HISTORY KEEP IT, AND A RENAME SHOWS EVERYWHERE."
    }
}

extension View {
    /// `sheet(item:)` over any `@Model`, which is `Identifiable` but not
    /// `Identifiable & Sendable` enough for the stock initialiser's taste.
    fileprivate func sheet<Model: AnyObject & Identifiable, Content: View>(
        item: Binding<Model?>,
        @ViewBuilder content: @escaping (Model) -> Content
    ) -> some View {
        sheet(isPresented: Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )) {
            if let model = item.wrappedValue {
                content(model)
            }
        }
    }
}
