import SwiftData
import SwiftUI

/// Tab 2 — the Routines you train from, and the way into everything else on
/// this tab.
struct TrainView: View {
    @Environment(\.modelContext) private var context

    /// Deleted Routines are tombstones: invisible everywhere, with no unhide and
    /// no `SHOW HIDDEN`. The predicate is the only place that is enforced.
    @Query(
        filter: #Predicate<Routine> { $0.deletedAt == nil },
        sort: \Routine.position
    )
    private var routines: [Routine]

    @Query(filter: #Predicate<Session> { $0.isFinished == false })
    private var inProgress: [Session]

    /// Only for the count in the eyebrow. History itself is a pushed screen
    /// with its own query, so this reads no further than `count`.
    @Query(filter: #Predicate<Session> { $0.isFinished == true })
    private var finished: [Session]

    @State private var path: [TrainRoute] = []
    @State private var confirmingDiscard = false
    @State private var deletingRoutine: Routine?

    private var resumable: Session? { inProgress.first }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let resumable {
                    Section { resumeCard(resumable).hudRow().padding(.top, 14) }
                }

                Section {
                    ForEach(routines, id: \.persistentModelID) { routine in
                        routineRow(routine).hudRow()
                    }
                    .onMove { source, destination in
                        reposition(routines, from: source, to: destination)
                        try? context.save()
                    }
                } header: {
                    if !routines.isEmpty {
                        HStack(spacing: 8) {
                            Text("ROUTINES").hudSectionLabel()
                            HUDRule()
                        }
                    }
                } footer: {
                    Group {
                        if routines.isEmpty {
                            emptyState
                        } else if resumable == nil {
                            Text("Tap to start, drag to reorder.")
                                .font(.footnote)
                                .foregroundStyle(HUD.tertiary)
                                .padding(.top, 6)
                        }
                    }
                    // A plain List draws a section footer on its own backdrop
                    // rather than the List's, which reads as a pure-black band
                    // across a screen whose background is #0C0C0D.
                    .listRowBackground(Color.clear)
                    .background(HUD.background)
                }

                Section { actions.hudRow() }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(HUD.background)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .navigationBarHidden(true)
            .navigationDestination(for: TrainRoute.self) { route in
                switch route {
                case .routine(let routine):
                    RoutineEditorView(routine: routine)
                case .session(let session):
                    // The same screen for both, which is what makes editing a
                    // finished Session the same act as logging a live one.
                    SessionLoggingView(session: session)
                case .history:
                    TrainHistoryView()
                case .sessionDetail(let session):
                    SessionDetailView(session: session)
                case .exerciseHistory(let exercise):
                    ExerciseHistoryView(exercise: exercise)
                case .newRoutine:
                    NewRoutineView(path: $path)
                case .readyMade(let group):
                    ReadyMadeGroupView(group: group, path: $path)
                }
            }
            // Ends the lock-screen activity however a Session ends — finished or
            // discarded, from here or from the logging screen above.
            .onChange(of: resumable == nil) { Task { await WorkoutActivity.sync(in: context) } }
            .confirmationDialog(
                "Discard this session?",
                isPresented: $confirmingDiscard,
                titleVisibility: .visible
            ) {
                Button("Discard", role: .destructive) {
                    if let resumable { SessionLifecycle.delete(resumable, in: context) }
                }
                Button("Keep it", role: .cancel) {}
            } message: {
                Text("Every set logged in it goes with it. This cannot be undone.")
            }
            .confirmationDialog(
                "Delete this routine?",
                isPresented: Binding(
                    get: { deletingRoutine != nil },
                    set: { if !$0 { deletingRoutine = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    deletingRoutine?.tombstone(in: context)
                    deletingRoutine = nil
                }
                Button("Cancel", role: .cancel) { deletingRoutine = nil }
            } message: {
                Text("Past sessions keep its name. The routine itself cannot be brought back.")
            }
        }
    }

    // MARK: - Chrome

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(inventory).hudEyebrow()
                Text("TRAIN").hudTitle()
            }
            Spacer(minLength: 0)
            Button {
                path.append(.history)
            } label: {
                HistoryGlyph().frame(width: 20, height: 20)
            }
            .buttonStyle(HUDIconButtonStyle())
            .accessibilityLabel("Training history")
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    /// `4 ROUTINES · 38 SESSIONS`, which is the whole of what this tab holds.
    private var inventory: String {
        let routineCount = routines.count
        let sessionCount = finished.count
        return String(localized: "\(routineCount) ROUTINES") + " · " + String(localized: "\(sessionCount) SESSIONS")
    }

    /// What a real device shows on first launch. `START AD-HOC SESSION` stays
    /// live: a Session needs no Routine, so the tab's primary action works at
    /// zero Routines.
    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NO ROUTINES YET").hudSectionLabel(HUD.primary)
            Text("A routine is a list of exercises you build once and train from repeatedly — \"Push Day\". It prescribes what to do; what you actually lift is a session.")
                .font(.footnote)
                .foregroundStyle(HUD.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 14)
    }

    /// While a Session is in progress, **both** start affordances are replaced
    /// by resume: the illegal action is never presented, because a prompt would
    /// have the app finish a Session the user cannot see.
    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 10) {
            if let resumable {
                Button("RESUME SESSION") { path.append(.session(resumable)) }
                    .buttonStyle(HUDFilledButtonStyle())
            } else {
                Button("+  NEW ROUTINE") { path.append(.newRoutine) }
                .buttonStyle(HUDOutlineButtonStyle(emphasised: true))

                Button("START AD-HOC SESSION") {
                    guard let session = SessionLifecycle.startAdHoc(in: context) else { return }
                    path.append(.session(session))
                }
                .buttonStyle(HUDOutlineButtonStyle())
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Rows

    /// Not a takeover and not auto-navigation: with no expiry, a three-week-old
    /// forgotten Session would otherwise capture every launch forever, and a
    /// takeover would hide history and the Routines exactly when you may want
    /// them mid-Session.
    private func resumeCard(_ session: Session) -> some View {
        HUDPanel(fill: HUD.panelRaised, brackets: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HUDStatusDot()
                    Text("SESSION IN PROGRESS").hudSectionLabel(HUD.accent)
                    Spacer(minLength: 0)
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
                    .padding(.vertical, -7)
                    .accessibilityLabel("Session options")
                }

                // The Routine's name always, and the date whenever it is not
                // today — a Session you forgot about last week should say so.
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(SessionCaption.title(for: session))
                        .font(.hudDisplay(18))
                        .foregroundStyle(HUD.accent)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    if !Calendar.current.isDateInToday(session.date) {
                        Text(session.date.hudDayLabel())
                            .font(.hudLabel(10))
                            .foregroundStyle(HUD.secondary)
                    }
                }
            }
        }
    }

    private func routineRow(_ routine: Routine) -> some View {
        HStack(spacing: 8) {
            Button {
                // Tapping a row starts a Session from that Routine — and while
                // one is in progress, nothing here starts anything.
                guard resumable == nil else { return }
                guard let session = SessionLifecycle.start(from: routine, in: context) else { return }
                path.append(.session(session))
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(routine.name.isEmpty ? String(localized: "UNNAMED ROUTINE") : routine.name)
                            .font(.hudDisplay(17))
                            .foregroundStyle(resumable == nil ? HUD.accent : HUD.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(summary(of: routine))
                            .font(.hudLabel(9))
                            .foregroundStyle(HUD.secondary)
                            .lineLimit(3)
                    }
                    Spacer(minLength: 0)
                    Text(verbatim: "›")
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.tertiary)
                }
                .frame(maxWidth: .infinity, minHeight: HUD.tapTarget, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Menu {
                Button("Edit Routine", systemImage: "pencil") { path.append(.routine(routine)) }
                Divider()
                Button("Delete Routine", systemImage: "trash", role: .destructive) { deletingRoutine = routine }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.hudDisplay(16))
                    .foregroundStyle(HUD.secondary)
                    .frame(width: HUD.tapTarget, height: HUD.tapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Routine options")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .hudSurface(brackets: false, radius: 14)
    }

    /// `5 EXERCISES · 18 SETS` — what the Routine is, in the two numbers that
    /// decide whether you have time for it. The list of names this used to show
    /// was unreadable on one line at five exercises, and the names are on the
    /// screen the row pushes to anyway.
    private func summary(of routine: Routine) -> String {
        let exercises = routine.orderedExercises
        guard !exercises.isEmpty else { return String(localized: "NO EXERCISES YET") }
        let sets = exercises.reduce(0) { $0 + ($1.prescribedSets ?? 0) }
        let exerciseText = String(localized: "\(exercises.count) EXERCISES")
        guard sets > 0 else { return exerciseText }
        return exerciseText + " · " + SessionCaption.setCount(sets)
    }
}

/// Everything this tab can push. The Session case covers both kinds: the one in
/// progress opens the logging screen, a finished one opens its detail, and the
/// detail's `EDIT` is what reopens the logging screen over it.
enum TrainRoute: Hashable {
    case routine(Routine)
    case session(Session)
    case sessionDetail(Session)
    case exerciseHistory(Exercise)
    case history
    case newRoutine
    case readyMade(ReadyMadeRoutines.Group)
}

/// The clock glyph on the history button, in the same 24-unit `Canvas` idiom as
/// the tab bar's.
private struct HistoryGlyph: View {
    var body: some View {
        Canvas { context, size in
            let unit = size.width / 24
            let white = GraphicsContext.Shading.color(.white)
            let dial = CGRect(x: 3.5 * unit, y: 3.5 * unit, width: 17 * unit, height: 17 * unit)
            context.stroke(Path(ellipseIn: dial), with: white, lineWidth: 1.8 * unit)

            var hands = Path()
            hands.move(to: CGPoint(x: 12 * unit, y: 7 * unit))
            hands.addLine(to: CGPoint(x: 12 * unit, y: 12 * unit))
            hands.addLine(to: CGPoint(x: 15.5 * unit, y: 14 * unit))
            context.stroke(
                hands,
                with: white,
                style: StrokeStyle(lineWidth: 1.8 * unit, lineJoin: .round)
            )
        }
    }
}
