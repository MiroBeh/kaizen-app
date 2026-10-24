import SwiftData
import SwiftUI

/// The exercise picker, reached from the Routine editor and from the logging
/// screen — the same one in both places.
///
/// Seventy entries in six Muscle Group sections is about a screen per section,
/// and the sections alone made every pick start at `CHEST`. Three things make
/// one findable now, in the order a user meets them:
///
/// 1. **`USED BEFORE`** — what this store has actually trained, most recent
///    first. The catalog is seventy; a person's own catalog is about fifteen,
///    and those fifteen are the first screenful. Ranked by recency and never by
///    a count: see `TrainingHistory.recentlyTrained()`.
/// 2. **A search field**, matching on word starts, which is the only cut that
///    reaches across the six sections — `BENCH` spans chest and arms, and `ROW`
///    collects five rows filed under one group.
/// 3. **The six sections**, unchanged, underneath both.
///
/// It opens in one of two modes, because its two callers want different things.
/// The logging screen adds one exercise and expects the sheet to close
/// (`.one`); the Routine editor is building a list, so it stages several and
/// closes once (`.many`). Mid-Session a tray would be wrong — you add the one
/// movement in front of you — and at a desk the six round trips were the real
/// cost of building a Routine, not the hunt inside any one of them.
///
/// It **never filters out or greys out** an exercise already added, because the
/// same exercise may legitimately appear twice in a Routine and nothing warns.
/// In `.many` a staged row is marked and still sits in its section; what that
/// mode does not offer is staging one exercise *twice in a single visit*, which
/// would cost every user the mis-taps of a row that counts up. A second copy is
/// a second visit.
struct ExercisePickerView: View {

    /// What this picker is for, and what it hands back. The mode is the
    /// callback, so neither caller can ask for one and be handed the other.
    enum Mode {
        /// One exercise, picked and gone — the logging screen.
        case one((Exercise) -> Void)
        /// Several, staged in tap order and handed over at once — the Routine
        /// editor.
        case many(([Exercise]) -> Void)
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    let mode: Mode

    /// Hidden exercises are absent, and this toggle is the only way back to one.
    @State private var showsHidden = false
    @State private var creating = false
    @State private var editing: Exercise?
    /// What is typed in the search field. Filters a list and is never stored.
    @State private var query = ""
    /// Read once as the sheet opens: nothing can be trained while it is up, so
    /// there is nothing to keep in step with.
    @State private var recents: [TrainingHistory.Trained] = []
    /// Staged in tap order, which becomes the order they land in the Routine.
    @State private var staged: [Exercise] = []
    @State private var confirmingDiscard = false
    @FocusState private var searching: Bool

    /// The logging screen's call, unchanged: a trailing closure that takes one.
    init(onPick: @escaping (Exercise) -> Void) {
        mode = .one(onPick)
    }

    init(mode: Mode) {
        self.mode = mode
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if search.isEmpty {
                        usedBefore
                        catalogue
                    } else {
                        results
                    }
                }
                .padding(.horizontal, HUD.screenPadding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            // The keyboard is the one thing on this screen that can stand
            // between a user and the list; a drag puts it away.
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            .background(HUD.background)
            .navigationBarHidden(true)
        }
        .task { recents = TrainingHistory(context: context).recentlyTrained() }
        // A tray full of staged exercises is unsaved work, and a swipe-down is
        // the one way to lose it without having said so.
        .interactiveDismissDisabled(!staged.isEmpty)
        .confirmationDialog(
            "Discard \(staged.count == 1 ? "the staged exercise" : "\(staged.count) staged exercises")?",
            isPresented: $confirmingDiscard,
            titleVisibility: .visible
        ) {
            Button("Discard", role: .destructive) { dismiss() }
            Button("Keep picking", role: .cancel) {}
        }
        .sheet(isPresented: $creating) {
            // A search that found nothing is where a new exercise belongs, so
            // the name field opens holding what was typed.
            ExerciseEditorSheet(exercise: nil, initialName: query) { name, group in
                let fresh = Exercise(name: name, muscleGroup: group)
                context.insert(fresh)
                try? context.save()
                // Creating one is how you say you want it: take it straight
                // away rather than hunting for it in its section.
                switch mode {
                case .one(let add):
                    add(fresh)
                    dismiss()
                case .many:
                    staged.append(fresh)
                    query = ""
                }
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
                // A row hidden while staged would otherwise be added anyway.
                unstage(exercise)
            }
        }
    }

    // MARK: - What is on the list

    private var search: ExerciseSearch { ExerciseSearch(query) }

    /// Hidden rows are absent unless asked for.
    private var visible: [Exercise] {
        showsHidden ? exercises : exercises.filter { !$0.isHidden }
    }

    /// One screenful of what you have trained. A `USED BEFORE` block of forty is
    /// the long list again with a friendlier label.
    private static let recentLimit = 10

    private var recentRows: [TrainingHistory.Trained] {
        Array(
            recents
                .filter { showsHidden || !$0.exercise.isHidden }
                .prefix(Self.recentLimit)
        )
    }

    private var matches: [Exercise] {
        visible.filter { search.matches($0.name) }
    }

    private var isStaging: Bool {
        if case .many = mode { return true }
        return false
    }

    private func isStaged(_ exercise: Exercise) -> Bool {
        staged.contains { $0.persistentModelID == exercise.persistentModelID }
    }

    // MARK: - Sections

    @ViewBuilder
    private var usedBefore: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("USED BEFORE").hudSectionLabel()
                HUDRule()
                Text(recentRows.isEmpty ? "NOTHING YET" : "LAST TRAINED")
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.dim)
            }

            if recentRows.isEmpty {
                // Day one. It says what the block is for rather than apologising
                // for being empty, and the sections below are the whole picker
                // until the first Session is finished.
                Text("WHAT YOU TRAIN SHOWS UP HERE, MOST RECENT FIRST.")
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.dim)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 16)
                    .overlay {
                        RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous)
                            .strokeBorder(
                                HUD.border,
                                style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                            )
                    }
                    .padding(.top, 2)
            } else {
                ForEach(recentRows, id: \.exercise.persistentModelID) { row in
                    exerciseRow(row.exercise, caption: row.date.hudDayLabel())
                }
            }
        }
    }

    @ViewBuilder
    private var catalogue: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Text("ALL EXERCISES").hudSectionLabel()
                HUDRule()
                Text("\(visible.count)")
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.dim)
            }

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
    }

    @ViewBuilder
    private var results: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(matchLabel).hudSectionLabel(matches.isEmpty ? HUD.secondary : HUD.accent)
                HUDRule()
                Text("OF \(visible.count)")
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.dim)
            }

            if matches.isEmpty {
                // Not an error state: it is where a new exercise comes from.
                Text("NOTHING STARTS WITH THAT. +  NEW EXERCISE KEEPS WHAT YOU TYPED.")
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.dim)
                    .padding(.vertical, 16)
            } else {
                ForEach(matches) { exercise in
                    // The results are one flat list, so every row has to carry
                    // its group: DIP is chest and BENCH DIP is arms, and side by
                    // side there is otherwise nothing to tell them apart.
                    exerciseRow(exercise, caption: exercise.muscleGroup.label)
                }
            }
        }
    }

    private var matchLabel: String {
        switch matches.count {
        case 0: "NO MATCH"
        case 1: "1 MATCH"
        default: "\(matches.count) MATCHES"
        }
    }

    private func section(_ group: MuscleGroup, rows: [Exercise]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(group.label).hudSectionLabel()
                HUDRule()
            }

            ForEach(rows) { exercise in
                exerciseRow(exercise)
            }
        }
    }

    // MARK: - The row

    private func exerciseRow(_ exercise: Exercise, caption: String? = nil) -> some View {
        Button {
            pick(exercise)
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
                if let caption {
                    Text(caption).font(.hudLabel(9)).foregroundStyle(HUD.dim)
                }
                if isStaging {
                    stageMark(isStaged(exercise))
                }
            }
            .frame(minHeight: HUD.tapTarget, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // The edit sheet is behind a long press, so the common act — picking one
        // — stays a single tap on the whole row.
        .onLongPressGesture { editing = exercise }
        .overlay(alignment: .bottom) { HUDDivider() }
        .accessibilityLabel(exercise.name)
        .accessibilityAddTraits(isStaging && isStaged(exercise) ? [.isSelected] : [])
    }

    /// Staged, which is not written. The logging screen's filled tick means a
    /// Set Entry exists; this one means an exercise is in the tray and the
    /// Routine still holds nothing — which is why it is the tray, and not this
    /// mark, that carries the button saying so.
    private func stageMark(_ isOn: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isOn ? HUD.accent : .clear)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(isOn ? HUD.accent : HUD.border, lineWidth: 1)
            if isOn {
                Text("✓").font(.hudDisplay(11)).foregroundStyle(HUD.background)
            }
        }
        .frame(width: 22, height: 22)
    }

    // MARK: - Picking

    private func pick(_ exercise: Exercise) {
        switch mode {
        case .one(let add):
            add(exercise)
            dismiss()
        case .many:
            if isStaged(exercise) {
                unstage(exercise)
            } else {
                staged.append(exercise)
            }
        }
    }

    private func unstage(_ exercise: Exercise) {
        staged.removeAll { $0.persistentModelID == exercise.persistentModelID }
    }

    private func commit() {
        guard case .many(let add) = mode, !staged.isEmpty else { return }
        add(staged)
        dismiss()
    }

    private func close() {
        if staged.isEmpty {
            dismiss()
        } else {
            confirmingDiscard = true
        }
    }

    // MARK: - Chrome

    private var header: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(isStaging ? "ADD EXERCISES" : "ADD EXERCISE").hudSectionLabel(HUD.accent)
                Spacer(minLength: 0)
                Button("CLOSE", action: close)
                    .font(.hudLabel(10))
                    .foregroundStyle(HUD.secondary)
                    .frame(minHeight: HUD.tapTarget)
            }

            HUDSearchField(
                text: $query,
                placeholder: "SEARCH \(visible.count) EXERCISES",
                focus: $searching
            )
            .padding(.bottom, 10)
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if isStaging, !staged.isEmpty {
                tray
            }

            Button("+  NEW EXERCISE") { creating = true }
                .buttonStyle(HUDOutlineButtonStyle(emphasised: staged.isEmpty))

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

    /// What is staged, in the order it will land, and the one button that adds
    /// it. Numbered rather than counted: the numbers are the Routine's order,
    /// which is the thing worth seeing before you commit to it.
    private var tray: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Array(staged.enumerated()), id: \.element.persistentModelID) { index, exercise in
                        Button {
                            unstage(exercise)
                        } label: {
                            HStack(spacing: 6) {
                                Text("\(index + 1)")
                                    .font(.hudLabel(8))
                                    .foregroundStyle(HUD.dim)
                                Text(exercise.name.uppercased())
                                    .font(.hudLabel(9))
                                    .foregroundStyle(HUD.secondary)
                                    .lineLimit(1)
                                Text("✕")
                                    .font(.hudLabel(8))
                                    .foregroundStyle(HUD.dim)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .hudSurface(fill: .clear, stroke: HUD.border, brackets: false, radius: 16)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(exercise.name), number \(index + 1). Tap to take it off the list")
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(height: 32)

            Button(staged.count == 1 ? "ADD 1 EXERCISE" : "ADD \(staged.count) EXERCISES", action: commit)
                .buttonStyle(HUDFilledButtonStyle(height: 48, fontSize: 14))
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
    /// What the picker's search field held when nothing matched it. The one
    /// thing ever placed in a field in this app, and it is not a value the app
    /// came up with — it is the user's own typing, handed back.
    var initialName: String = ""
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
            name = exercise?.name ?? initialName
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
