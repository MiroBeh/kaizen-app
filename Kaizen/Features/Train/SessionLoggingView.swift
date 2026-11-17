import SwiftData
import SwiftUI

/// The logging screen — one screen, used both for a Session in progress and for
/// editing a finished one.
///
/// Three kinds of row, and only one of them is big. Done rows collapse to a
/// dense line with a filled tick and a `−`. The open row is a block: two fields
/// holding the set it lines up with last time and a **full-width tick directly
/// under them**, so the commit is in the
/// same block as the input and cannot end up behind the keyboard. Planned rows
/// below it are dim one-liners holding no numbers — a Routine prescribes how
/// many sets and nothing else — and tapping one makes it the open row. A set
/// you are not going to do is dropped with the last planned row's dim `−` or
/// the `SKIP` beside the open row's tick, which lowers this Session's plan so the open row stops
/// coming back to it.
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

    private struct DroppedRow: Identifiable {
        let id = UUID()
        let node: SessionExercise
        /// A `+ SET` row lives in `extraRows`; a planned one in the stored plan.
        let wasExtra: Bool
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
    /// Last Time per exercise, within this Session's Routine first, read once —
    /// it reads finished Sessions other than this one, so it cannot change
    /// while this screen is open.
    @State private var lastTimes: [PersistentIdentifier: TrainingHistory.LastTime] = [:]
    /// The Personal Best per exercise a set here has to beat, read with Last
    /// Time and for the same reason. Empty while editing a finished Session: a
    /// correction is fixing a typo, not lifting.
    @State private var personalBests: [PersistentIdentifier: SetEntry] = [:]
    /// The set count a tick that set a new Personal Best left behind, so the
    /// tick's haptic plays `.success` in its place.
    @State private var newBestAtCount: Int?
    @FocusState private var focus: FieldKey?
    /// The Session Exercise whose note field is open, and what is typed in it.
    /// Written when the field loses focus, never per keystroke.
    @State private var exerciseEditingNote: SessionExercise?
    @State private var noteDraft = ""
    @FocusState private var noteFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var showingPicker = false
    @State private var showingReorder = false
    /// The Session Exercise whose picker is up to switch it for another.
    @State private var switching: SessionExercise?
    @State private var confirmingDiscard = false
    @State private var pendingSetDeletion: SetEntry?
    @State private var pendingExerciseRemoval: SessionExercise?
    /// The row just dropped with `−` or `SKIP`, while its undo is on screen.
    @State private var dropped: DroppedRow?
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
        .task {
            readHistory()
            await WorkoutActivity.sync(in: context)
        }
        .onDisappear {
            // Back leaves without the field losing focus first.
            if !hasEnded { saveNote() }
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
                        .font(.footnote)
                        .foregroundStyle(HUD.tertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                .padding(HUD.screenPadding)
            }
            .scrollIndicators(.hidden)
            // Felt rather than seen: between sets the phone is rarely looked at.
            .sensoryFeedback(trigger: session.setCount) { _, new in
                new == newBestAtCount ? .success : .impact(weight: .medium)
            }
            .sensoryFeedback(.selection, trigger: dropped?.id) { _, new in new != nil }
            // Keeps the lock screen on the Open Row as sets and exercises change
            // here. On `content` rather than `body`, so they stop reading the
            // Session once `hasEnded` says it is gone.
            .onChange(of: session.setCount) { Task { await WorkoutActivity.sync(in: context) } }
            .onChange(of: session.orderedExercises.map(\.persistentModelID)) { Task { await WorkoutActivity.sync(in: context, keepingUndo: false) } }
            .onChange(of: session.orderedExercises.map(\.prescribedSets)) { Task { await WorkoutActivity.sync(in: context) } }
            // The keyboard is dismissed by the scroll and by a tap, and no
            // toolbar comes back: `decimalPad` has no return key, and ticking
            // already clears focus, so the common path needs neither.
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focus) { _, new in
                guard let key = new?.row else { return }
                withAnimation(.easeOut(duration: 0.2)) { scroller.scrollTo(key, anchor: .center) }
            }
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .overlay(alignment: .bottom) {
                if dropped != nil { undoBar }
            }
            .task(id: dropped?.id) {
                guard dropped != nil else { return }
                try? await Task.sleep(for: .seconds(4))
                if !Task.isCancelled { dropped = nil }
            }
            .simultaneousGesture(
                // Tap outside a field to put the keyboard away. A half-typed row
                // you decide not to log is the case this exists for.
                // Not the note field: this fires on a tap inside it too, and a
                // note that loses focus is saved and closed. Scrolling, Return
                // and tapping a set field all still close it.
                TapGesture().onEnded { focus = nil }
            )
            .onChange(of: noteFocused) { _, focused in
                if !focused { saveNote() }
            }
            .sheet(isPresented: $showingPicker) {
                ExercisePickerView { exercise in
                    SessionLifecycle.add(exercise, to: session, in: context)
                    readHistory()
                }
            }
            .sheet(isPresented: $showingReorder) { reorderSheet }
            .sheet(item: $switching) { node in
                ExercisePickerView { exercise in
                    SessionLifecycle.switchExercise(of: node, to: exercise, in: context)
                    drafts = drafts.filter { $0.key.node != node.persistentModelID }
                    readHistory()
                    // Neither set count nor order changed, so the onChange syncs miss it.
                    Task { await WorkoutActivity.sync(in: context) }
                }
            }
            .confirmationDialog("Discard this session?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { end { SessionLifecycle.delete(session, in: context) } }
                Button("Keep logging", role: .cancel) {}
            } message: {
                Text("Every set logged in it goes with it. This cannot be undone.")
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
                    if SessionLifecycle.removeEndsSession(node) {
                        end { SessionLifecycle.remove(node, in: context) }
                    } else {
                        // Before the delete, so no open note field is left
                        // pointing at it.
                        saveNote()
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
                Button { dismiss() } label: {
                    Image(systemName: "chevron.backward")
                        .font(.hudDisplay(17, weight: .semibold))
                        .frame(width: HUD.tapTarget, height: HUD.tapTarget)
                        .contentShape(.rect)
                }
                .foregroundStyle(HUD.secondary)
                .padding(.leading, -12)
                .accessibilityLabel("Back")

                Text(SessionCaption.title(for: session))
                    .font(.hudDisplay(22))
                    .foregroundStyle(HUD.accent)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Button(isEditingHistory ? "[ DONE ]" : "[ FINISH ]") { finish() }
                    .font(.hudLabel(12, weight: .semibold))
                    .foregroundStyle(HUD.accent)
                    .frame(minHeight: HUD.tapTarget)

                if !isEditingHistory {
                    Menu {
                        Button("Discard Session", systemImage: "trash", role: .destructive) { confirmingDiscard = true }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.hudDisplay(16))
                            .foregroundStyle(HUD.secondary)
                            .frame(width: HUD.tapTarget, height: HUD.tapTarget)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Session options")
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
                Text("Add an exercise and log the sets you do. A session with no sets in it is not kept.")
                    .font(.footnote)
                    .foregroundStyle(HUD.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footerNote: LocalizedStringKey {
        isEditingHistory
            ? "Editing a finished session. The exercises nothing is logged against are dropped when you leave."
            : "A plan is never a cap. Nothing here grades you."
    }

    // MARK: - One exercise

    private func panel(index: Int, node: SessionExercise) -> some View {
        let rows = displayRows(for: node)
        let openRow = currentOpenRow
        let open = openRow?.node == node.persistentModelID ? openRow?.row : nil

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(index + 1)")
                    .font(.hudLabel(10))
                    .foregroundStyle(HUD.tertiary)
                Text(node.exerciseName.uppercased())
                    .font(.hudDisplay(15))
                    .foregroundStyle(HUD.accent)
                    .lineLimit(2)
                Spacer(minLength: 0)
                setCount(for: node)

                Menu {
                    Button("Reorder Exercises", systemImage: "arrow.up.arrow.down") { showingReorder = true }
                        .disabled(session.exercises.count < 2)
                    // Only before the first set: logged sets belong to the
                    // exercise they were lifted on.
                    Button("Switch Exercise", systemImage: "arrow.triangle.2.circlepath") { switching = node }
                        .disabled(!node.sets.isEmpty)
                    Button(node.note == nil ? "Add Note" : "Edit Note", systemImage: "square.and.pencil") { editNote(of: node) }
                    Divider()
                    Button("Delete Exercise", systemImage: "trash", role: .destructive) { pendingExerciseRemoval = node }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.secondary)
                        .frame(width: HUD.tapTarget, height: HUD.tapTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.vertical, -7)
                .accessibilityLabel("Exercise options")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            noteBlock(for: node)

            // An exercise the Routine never mentioned has no plan at all, so it
            // opens with a single row and says why — otherwise the panel just
            // looks empty for no reason.
            if node.prescribedSets == nil {
                Text("No plan — nothing prescribed this. Add sets as you do them.")
                    .font(.footnote)
                    .foregroundStyle(HUD.tertiary)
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

            // A prescribed set count is a plan, never a cap: a fourth set of
            // three is ordinary and costs one tap. Adding a row also opens it — you
            // tapped `+ SET` because that is the set you are about to do.
            HUDSmallAction(label: "SET \(rows + 1)") {
                extraRows[node.persistentModelID, default: 0] += 1
                opened = RowKey(node: node.persistentModelID, row: rows + 1)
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
        if let planned = node.prescribedSets {
            text = "\(done) / " + SessionCaption.setCount(planned)
        } else {
            text = SessionCaption.setCount(done)
        }
        return Text(text)
            .font(.hudLabel(9))
            .foregroundStyle(HUD.secondary)
            .monospacedDigit()
    }

    /// Today's note: the field while it is open, else a quiet line that reopens
    /// it, else nothing — an exercise without a note looks as it always did.
    @ViewBuilder
    private func noteBlock(for node: SessionExercise) -> some View {
        if exerciseEditingNote === node {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    // The field itself is labelled "Note"; this would be read twice.
                    Text("NOTE").font(.hudLabel(8)).foregroundStyle(HUD.tertiary).accessibilityHidden(true)
                    Spacer(minLength: 0)
                    // Only in the last 20 characters, where it starts to matter.
                    if noteDraft.count > SessionExercise.noteLimit - 20 {
                        Text(verbatim: "\(noteDraft.count) / \(SessionExercise.noteLimit)")
                            .font(.hudLabel(8))
                            .foregroundStyle(HUD.tertiary)
                            .monospacedDigit()
                            .accessibilityLabel(Text("\(noteDraft.count) of \(SessionExercise.noteLimit) characters"))
                    }
                }
                TextField(
                    "Note",
                    text: $noteDraft,
                    prompt: Text("Seat height, grip, how it felt").foregroundStyle(HUD.tertiary),
                    axis: .vertical
                )
                .textFieldStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(HUD.primary)
                .tint(HUD.accent)
                .lineLimit(1...4)
                .submitLabel(.done)
                .focused($noteFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(minHeight: HUD.tapTarget)
                .hudSurface(fill: HUD.panelRaised, stroke: HUD.accent, brackets: false, radius: HUD.controlRadius)
                .onAppear { noteFocused = true }
                // A vertical field takes Return as a line break; a note has none,
                // so Return is Done. The cap holds while typing, not just on save.
                // `setNote` turns a pasted line break into a space.
                .onChange(of: noteDraft) { _, text in
                    if text.contains(where: \.isNewline) {
                        noteFocused = false
                    } else if text.count > SessionExercise.noteLimit {
                        noteDraft = String(text.prefix(SessionExercise.noteLimit))
                    }
                }
            }
        } else if let note = node.note {
            Button { editNote(of: node) } label: {
                NoteLine(note: note)
                    .frame(maxWidth: .infinity, minHeight: HUD.tapTarget, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.vertical, -8)
            .accessibilityHint("Edits the note")
        }
    }

    private func editNote(of node: SessionExercise) {
        // Another panel's open field saves before its draft is replaced.
        saveNote()
        noteDraft = node.note ?? ""
        exerciseEditingNote = node
    }

    private func saveNote() {
        guard let node = exerciseEditingNote else { return }
        SessionLifecycle.setNote(noteDraft, on: node, in: context)
        exerciseEditingNote = nil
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
                    Text(lastTime.date.hudDayLabel()).font(.hudLabel(8)).foregroundStyle(HUD.tertiary)
                    HUDRule()
                }
                ForEach(Array(lastTime.nodes.enumerated()), id: \.offset) { _, sets in
                    Text(sets.map(\.summary).joined(separator: "   "))
                        .font(.hudDisplay(12))
                        .foregroundStyle(HUD.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    // Under the sets it belongs to: this is where "seat height
                    // 4" is read, before the first set.
                    if let note = sets.first?.sessionExercise?.note {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(HUD.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel(Text("Last time's note: \(note)"))
                    }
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

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("SET \(row)")
                    .font(.hudLabel(10, weight: .semibold))
                    .foregroundStyle(HUD.accent)
                if written != nil {
                    Text("CORRECTING A WRITTEN SET").font(.hudLabel(8)).foregroundStyle(HUD.secondary)
                }
                Spacer(minLength: 0)
                // Information, not a prompt: as quiet as Last Time's date, and
                // the same tone at 0:40 as at 9:00.
                if written == nil, !isEditingHistory, let since = RestClock.shared.since {
                    HStack(spacing: 4) {
                        Text("REST").foregroundStyle(HUD.tertiary)
                        Text(since, style: .timer).foregroundStyle(HUD.secondary).monospacedDigit()
                    }
                    .font(.hudLabel(8))
                }
            }

            controlStack {
                // Weight left, reps right, as on the Live Activity. No `BW`
                // control beside it: an empty field already says no external load.
                HUDNumberField(
                    kind: .weight,
                    text: binding(key, written: written, \.weight),
                    focus: $focus,
                    equals: .weight(key)
                )
                HUDNumberField(
                    kind: .reps,
                    text: binding(key, written: written, \.reps),
                    focus: $focus,
                    equals: .reps(key)
                )
            }

            controlStack {
                // Beside the tick, because the set you are standing on is where
                // you decide not to do it — on the left, away from the thumb.
                // Sized to its word, so the tick stays the big target. Stacked,
                // it goes under the tick for the same reason.
                if !typeSize.isAccessibilitySize, written == nil, canDropRow(of: node) {
                    skipButton(node: node, row: row)
                }

                HUDCommitRow(
                    preview: draft.preview,
                    isReady: draft.isReady,
                    isCorrection: written != nil
                ) {
                    tick(node: node, row: row, key: key, written: written)
                }

                if typeSize.isAccessibilitySize, written == nil, canDropRow(of: node) {
                    skipButton(node: node, row: row)
                }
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
        .hudSurface(fill: HUD.chrome, stroke: HUD.border, brackets: true, radius: HUD.controlRadius)
        .id(RowKey(node: node.persistentModelID, row: row))
    }

    /// Side by side, until the text is too big for two across: then one above
    /// the other, as Apple suggests for accessibility sizes.
    private var controlStack: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    private func skipButton(node: SessionExercise, row: Int) -> some View {
        Button { dropRow(of: node) } label: {
            Text("SKIP").padding(.horizontal, 14)
        }
        .buttonStyle(HUDOutlineButtonStyle(height: 50, fontSize: 10))
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
        .accessibilityLabel("Skip set \(row), one fewer today")
    }

    // MARK: - Every other row

    @ViewBuilder
    private func collapsedRow(node: SessionExercise, row: Int) -> some View {
        let key = RowKey(node: node.persistentModelID, row: row)
        let written = writtenSet(node: node, row: row)

        HStack(spacing: 4) {
            Text(verbatim: "\(row)")
                .font(.hudLabel(10))
                .foregroundStyle(written != nil ? HUD.secondary : HUD.tertiary)
                .frame(width: 14, alignment: .leading)

            if let written {
                HUDTick { untick(node: node, entry: written) }
            } else {
                // A draft row carries no tick: there is nothing to un-tick, and
                // a draft is discarded by not ticking it. Tapping it opens it.
                Spacer().frame(width: HUD.tapTarget)
            }

            Button {
                open(node: node, row: row, written: written)
            } label: {
                HStack(spacing: 8) {
                    // An unwritten row shows no numbers, because the plan holds
                    // none: it is a set you owe, not a set already half-filled.
                    Text(written?.summary ?? "—")
                        .font(.hudDisplay(15))
                        .foregroundStyle(written != nil ? HUD.primary : HUD.tertiary)
                    Spacer(minLength: 0)
                    if let written, written === newBest(of: node) {
                        NewBestMark()
                    }
                }
                .frame(minHeight: HUD.tapTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            // A planned row's `−` drops one planned set, and only on the last
            // row: planned rows are interchangeable, so dropping one is dropping
            // the last. A written row has none — its tick already un-writes it,
            // and two targets for one act is one more to miss.
            if written == nil, row == displayRows(for: node), canDropRow(of: node) {
                Button {
                    dropRow(of: node)
                } label: {
                    Text(verbatim: "−")
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.tertiary)
                        .frame(width: HUD.tapTarget, height: HUD.tapTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip set \(row), one fewer today")
            }
        }
        .id(key)
    }

    // MARK: - Writing

    private func tick(node: SessionExercise, row: Int, key: RowKey, written: SetEntry?) {
        let draft = draft(for: key, written: written)
        guard let resolved = draft.resolved() else { return }

        if let written {
            SessionLifecycle.update(written, to: resolved, in: context)
        } else {
            let entry = SessionLifecycle.log(resolved, to: node, in: context)
            let isNewBest = entry === newBest(of: node)
            newBestAtCount = isNewBest ? session.setCount : nil
            if isNewBest {
                AccessibilityNotification.Announcement(
                    String(localized: "New personal best, \(entry.summary)")
                ).post()
            }
        }

        drafts[key] = nil
        // Hand the open row back to the derived one, which is now the next row
        // the Session owes — the row below, or the first row of the next
        // exercise once this one's plan is full.
        opened = nil

        guard focus != nil else { return }
        // The keyboard was already up, so stay in it and move down the plan.
        focus = currentOpenRow.map { FieldKey.weight($0) }
    }

    /// Un-ticking deletes the set, renumbers the survivors, and hands its
    /// numbers back to the open row — so a mis-tap costs a re-tick rather than a
    /// retype. For a middle row those numbers travel to the bottom of the panel,
    /// because renumbering shifts every later row up.
    private func untick(node: SessionExercise, entry: SetEntry) {
        // On a finished Session the last set takes the Session with it, and the
        // user tapped "delete this set" rather than "delete this session".
        if SessionLifecycle.deleteEndsSession(entry) {
            pendingSetDeletion = entry
            return
        }

        let returned = SetDraft(correcting: entry)
        SessionLifecycle.delete(entry, in: context)
        newBestAtCount = nil

        drafts.removeAll()
        drafts[RowKey(node: node.persistentModelID, row: node.sets.count + 1)] = returned
        opened = nil
        focus = nil
    }

    /// Whether the panel has an unwritten row to drop: a `+ SET` row, or a
    /// planned set beyond the ones written. An unplanned exercise's first row is
    /// neither — DELETE EXERCISE is the way out of that.
    private func canDropRow(of node: SessionExercise) -> Bool {
        (extraRows[node.persistentModelID] ?? 0) > 0 || (node.prescribedSets ?? 0) > node.sets.count
    }

    /// One row fewer in this panel, `+ SET` rows first because they are the
    /// last ones. The open row is derived again, so it moves past the dropped row
    /// instead of coming back to it after every tick.
    private func dropRow(of node: SessionExercise) {
        let id = node.persistentModelID
        let wasExtra = (extraRows[id] ?? 0) > 0
        if wasExtra {
            extraRows[id, default: 0] -= 1
        } else {
            guard SessionLifecycle.dropPlannedSet(of: node, in: context) else { return }
        }
        let rows = displayRows(for: node)
        drafts = drafts.filter { $0.key.node != id || $0.key.row <= rows }
        opened = nil
        dropped = DroppedRow(node: node, wasExtra: wasExtra)

        guard focus != nil else { return }
        // Skipping from the keyboard moves on down the plan, as a tick does.
        focus = currentOpenRow.map { FieldKey.weight($0) }
    }

    private var undoBar: some View {
        HStack(spacing: 10) {
            Text("ONE SET FEWER TODAY")
                .font(.hudLabel(10))
                .foregroundStyle(HUD.primary)
            Spacer(minLength: 0)
            Button("UNDO") {
                guard let dropped, !dropped.node.isDeleted else { self.dropped = nil; return }
                if dropped.wasExtra {
                    extraRows[dropped.node.persistentModelID, default: 0] += 1
                } else {
                    dropped.node.prescribedSets = (dropped.node.prescribedSets ?? 0) + 1
                    try? context.save()
                }
                self.dropped = nil
            }
            .font(.hudLabel(11, weight: .semibold))
            .foregroundStyle(HUD.accent)
            .frame(minHeight: HUD.tapTarget)
        }
        .padding(.horizontal, 14)
        .hudSurface(fill: HUD.chrome, stroke: HUD.border, brackets: false, radius: HUD.controlRadius)
        .padding(HUD.screenPadding)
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

    /// The panels are tall and full of fields, so they do not drag in place:
    /// the order is changed here, on a list of names, in one gesture. Only
    /// `position` is written — drafts are keyed by Session Exercise, so
    /// half-typed numbers ride along, and the Open Row is derived again, so it
    /// follows.
    private var reorderSheet: some View {
        NavigationStack {
            List {
                ForEach(session.orderedExercises, id: \.persistentModelID) { node in
                    HStack(spacing: 8) {
                        Text(node.exerciseName.uppercased())
                            .font(.hudDisplay(15))
                            .foregroundStyle(HUD.accent)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        setCount(for: node)
                    }
                    .frame(minHeight: HUD.tapTarget)
                    .listRowBackground(HUD.background)
                }
                .onMove { source, destination in
                    reposition(session.exercises, from: source, to: destination)
                    try? context.save()
                    // A tapped row would hold the Open Row in its old place.
                    opened = nil
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // Always in edit mode, so the drag handles show and VoiceOver
            // offers the standard move actions.
            .environment(\.editMode, .constant(.active))
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("REORDER EXERCISES").hudSectionLabel(HUD.accent)
                    Spacer(minLength: 0)
                    Button("DONE") { showingReorder = false }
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
        .tint(HUD.accent)
    }

    private func finish() {
        if isEditingHistory {
            // Inside `end`, so a note still being typed is saved before
            // settling prunes the exercise it is on.
            end { SessionLifecycle.settle(session, in: context) }
            return
        }
        // Finishing prunes, shows no summary, and discards the Session outright
        // if it holds no sets rather than writing a row that answers "what did I
        // lift" with silence.
        end { SessionLifecycle.finish(session, in: context) }
    }

    /// Runs a mutation that may delete the Session, and gets off the screen
    /// without reading it again.
    private func end(_ mutation: () -> Void) {
        // Before the mutation: FINISH prunes, and a note still being typed
        // belongs to the panel it was typed on.
        saveNote()
        hasEnded = true
        focus = nil
        mutation()
        dismiss()
    }

    // MARK: - Reads

    /// How many rows a panel lays out, including the `+ SET`s tapped here.
    private func displayRows(for node: SessionExercise) -> Int {
        SessionRows.count(for: node, extra: extraRows[node.persistentModelID] ?? 0)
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
    /// write a second set rather than save this one. An unwritten row starts
    /// from a set already lifted, as the lock screen does.
    private func draft(for key: RowKey, written: SetEntry?) -> SetDraft {
        drafts[key] ?? (written ?? startingSet(for: key)).map { SetDraft(correcting: $0) } ?? SetDraft()
    }

    /// The same start `WorkoutActivity` gives the lock screen.
    private func startingSet(for key: RowKey) -> SetEntry? {
        guard let node = session.orderedExercises.first(where: { $0.persistentModelID == key.node }) else { return nil }
        let lastTime = node.exercise.flatMap { lastTimes[$0.persistentModelID] }
        return TrainingHistory.LastTime.start(row: key.row, lastTime: lastTime, done: node.orderedSets)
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

    private func readHistory() {
        let history = TrainingHistory(context: context)
        var found: [PersistentIdentifier: TrainingHistory.LastTime] = [:]
        var bests: [PersistentIdentifier: SetEntry] = [:]
        for node in session.orderedExercises {
            guard let exercise = node.exercise, found[exercise.persistentModelID] == nil else { continue }
            // A finished Session being edited is itself finished: without the
            // cut-off it would read as its own Last Time.
            let before = isEditingHistory ? session.date : nil
            if let lastTime = history.lastTime(for: exercise, in: session.routine, before: before) {
                found[exercise.persistentModelID] = lastTime
            }
            if !isEditingHistory, let best = history.personalBest(for: exercise) {
                bests[exercise.persistentModelID] = best
            }
        }
        lastTimes = found
        personalBests = bests
    }

    /// The set in this Session that beat the exercise's Personal Best, across
    /// every panel it appears in, so there is one mark per exercise.
    private func newBest(of node: SessionExercise) -> SetEntry? {
        guard let exercise = node.exercise else { return nil }
        let sets = session.orderedExercises.filter { $0.exercise === exercise }.flatMap(\.orderedSets)
        return TrainingHistory.newBest(in: sets, over: personalBests[exercise.persistentModelID])
    }

    private var removalConfirmsSessionDeletion: Bool {
        pendingExerciseRemoval.map(SessionLifecycle.removeEndsSession) ?? false
    }

    private var removalMessage: LocalizedStringKey {
        guard let node = pendingExerciseRemoval else { return "" }
        let sets = node.sets.count
        if removalConfirmsSessionDeletion {
            return "Its \(sets) logged sets go with it, and it is the last exercise in this session — so this deletes the session too."
        }
        guard sets > 0 else { return "Nothing is logged against it." }
        return "Its \(sets) logged sets go with it."
    }
}

/// A fact about the set beside it, shown after the set and never before
/// one: the chevrons and words, no second colour. The same emblem as the card
/// it is shared as (`PersonalBestCard`).
struct NewBestMark: View {
    @ScaledMetric(relativeTo: .caption2) private var chevrons: CGFloat = 12

    var body: some View {
        HStack(spacing: 4) {
            Chevrons()
                .stroke(HUD.accent, style: StrokeStyle(lineWidth: 1.8, lineCap: .square))
                .frame(width: chevrons, height: chevrons)
            Text(verbatim: "PB")
                .font(.hudLabel(9, weight: .semibold))
                .tracking(1.2)
        }
        .foregroundStyle(HUD.accent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Personal best")
    }
}

/// A Session Exercise's note where it is only read: Session detail and the
/// exercise's history. Words, so the system face rather than the HUD's mono.
struct NoteLine: View {
    let note: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("NOTE").font(.hudLabel(8)).foregroundStyle(HUD.tertiary)
            Text(note)
                .font(.footnote)
                .foregroundStyle(HUD.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Note: \(note)"))
    }
}
