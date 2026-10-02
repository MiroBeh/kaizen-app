import SwiftData
import SwiftUI

/// The logging screen — one screen, used both for a Session in progress and for
/// editing a finished one.
///
/// Three kinds of row, and only one of them is big. Done rows collapse to a
/// dense line with a filled tick and a `−`. The open row is a block: two large
/// fields with the Ghost in them and a **full-width tick directly under them**,
/// so the commit is in the same block as the input and cannot end up behind the
/// keyboard. Planned rows below it are dim one-liners showing what the plan
/// asked for, and tapping one makes it the open row.
///
/// Exactly one row on the whole screen is open — the set you are doing — and it
/// is derived, never stored: the first row the Session still owes. Ticking hands
/// it to the next row and on into the next exercise, so a cold launch lands in
/// the right place without a field to go stale.
///
/// Nothing on the screen says you fell short. The `n / m SETS` count stays in
/// one tone whether you are ahead, level or behind.
struct SessionLoggingView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let session: Session

    /// Identifies a row without storing anything about it: a Session Exercise
    /// and a row number. Planned rows have no model identity to borrow, and
    /// inventing one would quietly make the plan into stored state.
    private struct RowKey: Hashable {
        let node: PersistentIdentifier
        let row: Int
    }

    private enum FieldKey: Hashable {
        case reps(RowKey), weight(RowKey)

        var row: RowKey {
            switch self {
            case .reps(let key), .weight(let key): key
            }
        }
    }

    @State private var drafts: [RowKey: SetDraft] = [:]
    /// The row the user tapped, which overrides the derived one until the next
    /// tick hands it back.
    @State private var opened: RowKey?
    /// Rows added with `+ SET n`. Not stored: a row that was never ticked
    /// carries nothing, so losing it costs one tap.
    @State private var extraRows: [PersistentIdentifier: Int] = [:]
    /// Last Time per exercise, read once — it reads finished Sessions only, so
    /// it cannot change while this screen is open.
    @State private var lastTimes: [PersistentIdentifier: TrainingHistory.LastTime] = [:]
    @FocusState private var focus: FieldKey?

    @State private var showingPicker = false
    @State private var confirmingDiscard = false
    @State private var confirmingEmptyFinish = false
    @State private var pendingSetDeletion: SetEntry?
    @State private var pendingExerciseRemoval: SessionExercise?
    /// Set when this Session has been finished or discarded out from under the
    /// screen, so nothing reads a model that is already gone.
    @State private var hasEnded = false

    /// Editing a finished Session is the same screen with `FINISH` replaced by
    /// `DONE` and no `DISCARD`.
    private var isEditingHistory: Bool { session.isFinished }

    var body: some View {
        Group {
            if hasEnded {
                HUD.background
            } else {
                content
            }
        }
        .background(HUD.background)
        .navigationBarHidden(true)
        .task { readLastTimes() }
        .onDisappear {
            // Leaving the edit surface prunes and renumbers exactly as
            // finishing does — the invariant is over finished Sessions, not over
            // the FINISH button.
            guard !hasEnded, session.isFinished else { return }
            SessionLifecycle.settle(session, in: context)
        }
    }

    private var content: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(spacing: 14) {
                    if session.exercises.isEmpty {
                        emptySessionNote
                    }

                    ForEach(Array(session.orderedExercises.enumerated()), id: \.element.persistentModelID) { index, node in
                        panel(index: index, node: node)
                    }

                    Button("+  ADD EXERCISE") { showingPicker = true }
                        .buttonStyle(HUDOutlineButtonStyle(height: 50))

                    Text(footerNote)
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.dim)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                .padding(HUD.screenPadding)
            }
            .scrollIndicators(.hidden)
            // The keyboard is dismissed by the scroll and by a tap, and no
            // toolbar comes back: `decimalPad` has no return key, and ticking
            // already clears focus, so the common path needs neither.
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focus) { _, new in
                guard let key = new?.row else { return }
                withAnimation(.easeOut(duration: 0.2)) { scroller.scrollTo(key, anchor: .center) }
            }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .simultaneousGesture(
                // Tap outside a field to put the keyboard away. A half-typed row
                // you decide not to log is the case this exists for.
                TapGesture().onEnded { focus = nil }
            )
            .sheet(isPresented: $showingPicker) {
                ExercisePickerView { exercise in
                    SessionLifecycle.add(exercise, to: session, in: context)
                    readLastTimes()
                }
            }
            .confirmationDialog("Discard this session?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { end { SessionLifecycle.discard(session, in: context) } }
                Button("Keep logging", role: .cancel) {}
            } message: {
                Text("Every set logged in it goes with it. This cannot be undone.")
            }
            .confirmationDialog("Nothing was logged", isPresented: $confirmingEmptyFinish, titleVisibility: .visible) {
                Button("Finish and discard", role: .destructive) { end { SessionLifecycle.finish(session, in: context) } }
                Button("Keep logging", role: .cancel) {}
            } message: {
                Text("A session with no sets in it is not kept — finishing now discards it.")
            }
            .confirmationDialog(
                "Delete this set?",
                isPresented: Binding(
                    get: { pendingSetDeletion != nil },
                    set: { if !$0 { pendingSetDeletion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete the set and the session", role: .destructive) {
                    guard let entry = pendingSetDeletion else { return }
                    pendingSetDeletion = nil
                    end { SessionLifecycle.delete(entry, in: context) }
                }
                Button("Keep it", role: .cancel) { pendingSetDeletion = nil }
            } message: {
                Text("It is the last set in this session, and a session with no sets is not kept — so this deletes the session too.")
            }
            .confirmationDialog(
                "Delete this exercise?",
                isPresented: Binding(
                    get: { pendingExerciseRemoval != nil },
                    set: { if !$0 { pendingExerciseRemoval = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button(removalConfirmsSessionDeletion ? "Delete it and the session" : "Delete it", role: .destructive) {
                    guard let node = pendingExerciseRemoval else { return }
                    pendingExerciseRemoval = nil
                    let endsSession = session.isFinished && node.sets.count >= session.setCount
                    if endsSession {
                        end { SessionLifecycle.remove(node, in: context) }
                    } else {
                        SessionLifecycle.remove(node, in: context)
                        drafts.removeAll()
                        opened = nil
                    }
                }
                Button("Keep it", role: .cancel) { pendingExerciseRemoval = nil }
            } message: {
                Text(removalMessage)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Button("‹") { dismiss() }
                    .font(.hudDisplay(18))
                    .foregroundStyle(HUD.secondary)
                    .frame(width: 24, height: HUD.tapTarget)

                VStack(alignment: .leading, spacing: 2) {
                    Text(session.routine?.name ?? "AD-HOC SESSION")
                        .font(.hudDisplay(17))
                        .foregroundStyle(HUD.accent)
                        .lineLimit(1)
                    Text("\(session.date.hudDayLabel()) · \(session.date.hudTime)")
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.secondary)
                }

                Spacer(minLength: 0)

                Button(isEditingHistory ? "[ DONE ]" : "[ FINISH ]") { finish() }
                    .font(.hudLabel(12, weight: .semibold))
                    .foregroundStyle(HUD.accent)
                    .frame(minHeight: HUD.tapTarget)

                if !isEditingHistory {
                    Menu {
                        Button("ADD EXERCISE") { showingPicker = true }
                        Divider()
                        Button("DISCARD SESSION", role: .destructive) { confirmingDiscard = true }
                    } label: {
                        Text("⋯")
                            .font(.hudDisplay(16))
                            .foregroundStyle(HUD.secondary)
                            .frame(width: 30, height: HUD.tapTarget)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    private var emptySessionNote: some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 8) {
                Text("NOTHING IN THIS SESSION YET").hudSectionLabel(HUD.primary)
                Text("ADD AN EXERCISE AND LOG THE SETS YOU DO. A SESSION WITH NO SETS IN IT IS NOT KEPT.")
                    .font(.hudLabel(10))
                    .foregroundStyle(HUD.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footerNote: String {
        isEditingHistory
            ? "EDITING A FINISHED SESSION. THE EXERCISES NOTHING IS LOGGED AGAINST ARE DROPPED WHEN YOU LEAVE."
            : "A PLAN IS NEVER A CAP. NOTHING HERE GRADES YOU."
    }

    // MARK: - One exercise

    private func panel(index: Int, node: SessionExercise) -> some View {
        let rows = displayRows(for: node)
        let openRow = currentOpenRow
        let open = openRow?.node == node.persistentModelID ? openRow?.row : nil

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(index + 1)")
                    .font(.hudLabel(10))
                    .foregroundStyle(HUD.dim)
                Text(node.exerciseName.uppercased())
                    .font(.hudDisplay(15))
                    .foregroundStyle(HUD.accent)
                    .lineLimit(2)
                Spacer(minLength: 0)
                setCount(for: node)

                Menu {
                    Button("MOVE UP") { move(node, by: -1) }
                        .disabled(index == 0)
                    Button("MOVE DOWN") { move(node, by: 1) }
                        .disabled(index == session.exercises.count - 1)
                    Divider()
                    Button("DELETE EXERCISE", role: .destructive) { pendingExerciseRemoval = node }
                } label: {
                    Text("⋯")
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.secondary)
                        .frame(width: 30, height: 30)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // An exercise the Routine never mentioned has no plan and no ghost,
            // and says so — otherwise the panel just looks empty for no reason.
            if node.prescription == nil {
                Text("NO PLAN — NOTHING PRESCRIBED THIS. TYPE WHAT YOU DID.")
                    .font(.hudLabel(8))
                    .foregroundStyle(HUD.dim)
            }

            lastTimeBlock(for: node)

            VStack(spacing: 6) {
                ForEach(1...max(rows, 1), id: \.self) { row in
                    if row == open {
                        openBlock(node: node, row: row)
                    } else {
                        collapsedRow(node: node, row: row)
                    }
                }
            }

            // A prescription is a plan, never a cap: a fourth set of three is
            // ordinary and costs one tap. An exercise with no plan already has
            // its next row open, so it needs no button.
            if node.prescription != nil {
                HUDSmallAction(label: "SET \(rows + 1)") {
                    extraRows[node.persistentModelID, default: 0] += 1
                    opened = RowKey(node: node.persistentModelID, row: rows + 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .hudSurface(brackets: false)
    }

    /// `2 / 3 SETS`, in one tone, always — no deviation marker, no arrow, no
    /// second colour.
    private func setCount(for node: SessionExercise) -> some View {
        let done = node.sets.count
        let text: String
        if let planned = node.prescription?.sets {
            text = "\(done) / \(planned) SETS"
        } else {
            text = done == 1 ? "1 SET" : "\(done) SETS"
        }
        return Text(text)
            .font(.hudLabel(9))
            .foregroundStyle(HUD.secondary)
            .monospacedDigit()
    }

    /// Last Time, verbatim, read-only, every set, above the input — the only
    /// reference block on the screen. Variable height: five rows when the
    /// Routine listed that exercise twice, one row for a single set, and nothing
    /// at all for an exercise never performed.
    @ViewBuilder
    private func lastTimeBlock(for node: SessionExercise) -> some View {
        if let exercise = node.exercise, let lastTime = lastTimes[exercise.persistentModelID] {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("LAST TIME").font(.hudLabel(8)).foregroundStyle(HUD.secondary)
                    Text(lastTime.date.hudDayLabel()).font(.hudLabel(8)).foregroundStyle(HUD.dim)
                    HUDRule()
                }
                ForEach(Array(lastTime.nodes.enumerated()), id: \.offset) { _, sets in
                    Text(sets.map(\.summary).joined(separator: "   "))
                        .font(.hudDisplay(12))
                        .foregroundStyle(HUD.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - The one row with fields in it

    @ViewBuilder
    private func openBlock(node: SessionExercise, row: Int) -> some View {
        let key = RowKey(node: node.persistentModelID, row: row)
        let written = writtenSet(node: node, row: row)
        let draft = draft(for: key, written: written)
        let prescription = node.prescription
        let ghostReps = prescription.map { String($0.reps) }
        let ghostWeight = prescription?.weightKilograms.map(\.hudSetWeight)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("SET \(row)")
                    .font(.hudLabel(10, weight: .semibold))
                    .foregroundStyle(HUD.accent)
                if written != nil {
                    Text("CORRECTING A WRITTEN SET").font(.hudLabel(8)).foregroundStyle(HUD.secondary)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                HUDNumberField(
                    kind: .reps,
                    text: binding(key, written: written, \.reps),
                    ghost: ghostReps,
                    focus: $focus,
                    equals: .reps(key)
                )
                HUDNumberField(
                    kind: .weight,
                    text: binding(key, written: written, \.weight),
                    ghost: ghostWeight,
                    overridden: draft.declaredNoLoad && ghostWeight != nil,
                    focus: $focus,
                    equals: .weight(key)
                )
                if SetDraft.offersNoLoad(for: prescription) {
                    HUDFactChip(
                        label: "BW",
                        isOn: draft.declaredNoLoad,
                        accessibilityName: "No external load"
                    ) {
                        mutate(key, written: written) { $0.toggleNoLoad() }
                    }
                }
            }

            HUDCommitRow(
                preview: draft.preview(against: prescription),
                isReady: draft.isReady(against: prescription),
                isCorrection: written != nil
            ) {
                tick(node: node, row: row, key: key, written: written)
            }

            if written != nil {
                Button("CANCEL — LEAVE SET \(row) AS IT WAS") {
                    drafts[key] = nil
                    opened = nil
                    focus = nil
                }
                .font(.hudLabel(9))
                .foregroundStyle(HUD.secondary)
                .frame(height: 26)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hudSurface(fill: HUD.chrome, stroke: HUD.border, brackets: false, radius: HUD.controlRadius)
        .id(RowKey(node: node.persistentModelID, row: row))
    }

    // MARK: - Every other row

    @ViewBuilder
    private func collapsedRow(node: SessionExercise, row: Int) -> some View {
        let key = RowKey(node: node.persistentModelID, row: row)
        let written = writtenSet(node: node, row: row)
        let prescription = node.prescription

        HStack(spacing: 8) {
            Text("\(row)")
                .font(.hudLabel(10))
                .foregroundStyle(written != nil ? HUD.secondary : HUD.dim)
                .frame(width: 14, alignment: .leading)

            if let written {
                // A filled tick means written. Tapping it un-ticks, which is a
                // real delete of a real Set Entry.
                HUDTick(mode: .done, ghosted: !written.isFullyTyped) {
                    untick(node: node, entry: written)
                }
            } else {
                // A draft row carries no tick: there is nothing to un-tick, and
                // a draft is discarded by not ticking it. Tapping it opens it.
                Spacer().frame(width: 30)
            }

            Button {
                open(node: node, row: row, written: written)
            } label: {
                HStack(spacing: 8) {
                    Text(written?.summary ?? prescription.map(\.rowGhost) ?? "—")
                        .font(.hudDisplay(15))
                        .foregroundStyle(written != nil ? HUD.primary : HUD.dim)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 34)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            // Only a written row carries a `−`, because only a written row has
            // a set to delete. Visible at all times, with no mode to enter.
            if let written {
                Button {
                    untick(node: node, entry: written)
                } label: {
                    Text("−")
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.secondary)
                        .frame(width: 30, height: 34)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete set \(row)")
            }
        }
        .id(key)
    }

    // MARK: - Writing

    private func tick(node: SessionExercise, row: Int, key: RowKey, written: SetEntry?) {
        let draft = draft(for: key, written: written)
        guard let resolved = draft.resolved(against: node.prescription) else { return }

        if let written {
            SessionLifecycle.update(
                written,
                reps: resolved.reps,
                weightKilograms: resolved.weightKilograms,
                repsFromPrescription: resolved.repsFromPrescription,
                weightFromPrescription: resolved.weightFromPrescription,
                in: context
            )
        } else {
            SessionLifecycle.log(
                reps: resolved.reps,
                weightKilograms: resolved.weightKilograms,
                repsFromPrescription: resolved.repsFromPrescription,
                weightFromPrescription: resolved.weightFromPrescription,
                to: node,
                in: context
            )
        }

        drafts[key] = nil
        // Hand the open row back to the derived one, which is now the next row
        // the Session owes — the row below, or the first row of the next
        // exercise once this one's plan is full.
        opened = nil

        guard focus != nil else { return }
        // The keyboard was already up, so stay in it and move down the plan.
        focus = currentOpenRow.map { FieldKey.reps($0) }
    }

    /// Un-ticking deletes the set, renumbers the survivors, and hands its
    /// numbers back to the open row — so a mis-tap costs a re-tick rather than a
    /// retype. For a middle row those numbers travel to the bottom of the panel,
    /// because renumbering shifts every later row up.
    private func untick(node: SessionExercise, entry: SetEntry) {
        // On a finished Session the last set takes the Session with it, and the
        // user tapped "delete this set" rather than "delete this session".
        if session.isFinished, session.setCount <= 1 {
            pendingSetDeletion = entry
            return
        }

        let returned = SetDraft(correcting: entry)
        SessionLifecycle.delete(entry, in: context)

        drafts.removeAll()
        drafts[RowKey(node: node.persistentModelID, row: node.sets.count + 1)] = returned
        opened = nil
        focus = nil
    }

    private func open(node: SessionExercise, row: Int, written: SetEntry?) {
        let key = RowKey(node: node.persistentModelID, row: row)
        if let written, drafts[key] == nil {
            // Correcting a set is tapping its values, which re-opens that row
            // holding them.
            drafts[key] = SetDraft(correcting: written)
        }
        opened = key
    }

    private func move(_ node: SessionExercise, by offset: Int) {
        let ordered = session.orderedExercises
        guard let index = ordered.firstIndex(where: { $0 === node }) else { return }
        let target = index + offset
        guard ordered.indices.contains(target) else { return }
        var reordered = ordered
        reordered.swapAt(index, target)
        renumber(reordered)
        try? context.save()
    }

    private func finish() {
        if isEditingHistory {
            SessionLifecycle.settle(session, in: context)
            end {}
            return
        }
        // Finishing prunes, shows no summary, and discards the Session outright
        // if it holds no sets — which is worth saying out loud first.
        guard session.setCount > 0 else {
            confirmingEmptyFinish = true
            return
        }
        end { SessionLifecycle.finish(session, in: context) }
    }

    /// Runs a mutation that may delete the Session, and gets off the screen
    /// without reading it again.
    private func end(_ mutation: () -> Void) {
        hasEnded = true
        focus = nil
        mutation()
        dismiss()
    }

    // MARK: - Reads

    /// How many rows a panel lays out: exactly as many as the Prescription asked
    /// for, with no spare row waiting, which is what makes "this exercise is
    /// done" readable at a glance.
    ///
    /// An exercise with no plan is the exception: it falls back to one open row
    /// at the end, since there is no plan to have finished.
    private func displayRows(for node: SessionExercise) -> Int {
        guard let prescription = node.prescription else { return node.sets.count + 1 }
        let extra = extraRows[node.persistentModelID] ?? 0
        return max(prescription.sets + extra, node.sets.count)
    }

    /// The one row on the screen that is open: the row the user tapped, or the
    /// first row the Session still owes. `nil` once every planned row of every
    /// exercise is written, which is the state a finished plan should be in.
    private var currentOpenRow: RowKey? {
        if let opened, session.orderedExercises.contains(where: { $0.persistentModelID == opened.node }) {
            return opened
        }
        for node in session.orderedExercises where node.sets.count < displayRows(for: node) {
            return RowKey(node: node.persistentModelID, row: node.sets.count + 1)
        }
        return nil
    }

    private func writtenSet(node: SessionExercise, row: Int) -> SetEntry? {
        let sets = node.orderedSets
        return row <= sets.count ? sets[row - 1] : nil
    }

    /// The draft a row is working on. For a row that holds a written set that is
    /// the set loaded back for correction — never an empty draft, which would
    /// write a second set rather than save this one.
    private func draft(for key: RowKey, written: SetEntry?) -> SetDraft {
        drafts[key] ?? written.map { SetDraft(correcting: $0) } ?? SetDraft()
    }

    private func mutate(_ key: RowKey, written: SetEntry?, _ change: (inout SetDraft) -> Void) {
        var current = draft(for: key, written: written)
        change(&current)
        drafts[key] = current
    }

    private func binding(
        _ key: RowKey,
        written: SetEntry?,
        _ path: KeyPath<SetDraft, String>
    ) -> Binding<String> {
        Binding(
            get: { draft(for: key, written: written)[keyPath: path] },
            set: { typed in
                mutate(key, written: written) { draft in
                    if path == \SetDraft.reps {
                        draft.type(reps: typed)
                    } else {
                        draft.type(weight: typed)
                    }
                }
            }
        )
    }

    private func readLastTimes() {
        let history = TrainingHistory(context: context)
        var found: [PersistentIdentifier: TrainingHistory.LastTime] = [:]
        for node in session.orderedExercises {
            guard let exercise = node.exercise, found[exercise.persistentModelID] == nil else { continue }
            if let lastTime = history.lastTime(for: exercise) {
                found[exercise.persistentModelID] = lastTime
            }
        }
        lastTimes = found
    }

    private var removalConfirmsSessionDeletion: Bool {
        guard let node = pendingExerciseRemoval, session.isFinished else { return false }
        return node.sets.count >= session.setCount
    }

    private var removalMessage: String {
        guard let node = pendingExerciseRemoval else { return "" }
        let sets = node.sets.count
        if removalConfirmsSessionDeletion {
            return "Its \(sets) logged \(sets == 1 ? "set goes" : "sets go") with it, and it is the last exercise in this session — so this deletes the session too."
        }
        guard sets > 0 else { return "Nothing is logged against it." }
        return "Its \(sets) logged \(sets == 1 ? "set goes" : "sets go") with it."
    }
}

extension Prescription {
    /// What a draft row shows: the Ghost's pair, dim, on the row it applies to.
    var rowGhost: String {
        "\(weightKilograms.map(\.hudSetWeight) ?? "BW") × \(reps)"
    }
}
