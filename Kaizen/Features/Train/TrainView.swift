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
                    Section { resumeCard(resumable).hudRow() }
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
                            Text("TAP TO START · DRAG TO REORDER")
                                .font(.hudLabel(8))
                                .foregroundStyle(HUD.dim)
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
                }
            }
            .confirmationDialog(
                "Discard this session?",
                isPresented: $confirmingDiscard,
                titleVisibility: .visible
            ) {
                Button("Discard", role: .destructive) {
                    if let resumable { SessionLifecycle.discard(resumable, in: context) }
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
                    guard let deletingRoutine else { return }
                    // A tombstone, not a delete: invisible and permanent, and
                    // kept only so past Sessions still resolve the name.
                    deletingRoutine.deletedAt = .now
                    renumber(routines.filter { $0 !== deletingRoutine })
                    try? context.save()
                    self.deletingRoutine = nil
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
        let routineText = routineCount == 1 ? "1 ROUTINE" : "\(routineCount) ROUTINES"
        let sessionText = sessionCount == 1 ? "1 SESSION" : "\(sessionCount) SESSIONS"
        return "\(routineText) · \(sessionText)"
    }

    /// What a real device shows on first launch. `START AD-HOC SESSION` stays
    /// live: a Session needs no Routine, so the tab's primary action works at
    /// zero Routines.
    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NO ROUTINES YET").hudSectionLabel(HUD.primary)
            Text("A ROUTINE IS A LIST OF EXERCISES YOU BUILD ONCE AND TRAIN FROM REPEATEDLY — \"PUSH DAY\". IT PRESCRIBES WHAT TO DO; WHAT YOU ACTUALLY LIFT IS A SESSION.")
                .font(.hudLabel(10))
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
                Button("+  NEW ROUTINE") {
                    let fresh = Routine(name: "", position: routines.count)
                    context.insert(fresh)
                    try? context.save()
                    path.append(.routine(fresh))
                }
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
        HUDPanel(fill: HUD.panelRaised) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HUDStatusDot()
                    Text("SESSION IN PROGRESS").hudSectionLabel(HUD.accent)
                    Spacer(minLength: 0)
                    Menu {
                        Button("DISCARD SESSION", role: .destructive) { confirmingDiscard = true }
                    } label: {
                        Text("⋯")
                            .font(.hudDisplay(16))
                            .foregroundStyle(HUD.secondary)
                            .frame(width: 30, height: 30)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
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
                        Text(routine.name.isEmpty ? "UNNAMED ROUTINE" : routine.name)
                            .font(.hudDisplay(17))
                            .foregroundStyle(resumable == nil ? HUD.accent : HUD.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(summary(of: routine))
                            .font(.hudLabel(9))
                            .foregroundStyle(HUD.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("›")
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.dim)
                }
                .frame(maxWidth: .infinity, minHeight: HUD.tapTarget, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Menu {
                Button("EDIT") { path.append(.routine(routine)) }
                Divider()
                Button("DELETE", role: .destructive) { deletingRoutine = routine }
            } label: {
                Text("⋯")
                    .font(.hudDisplay(16))
                    .foregroundStyle(HUD.secondary)
                    .frame(width: 34, height: 40)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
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
        guard !exercises.isEmpty else { return "NO EXERCISES YET" }
        let sets = exercises.reduce(0) { $0 + ($1.prescribedSets ?? 0) }
        let exerciseText = exercises.count == 1 ? "1 EXERCISE" : "\(exercises.count) EXERCISES"
        guard sets > 0 else { return exerciseText }
        return "\(exerciseText) · \(sets) SETS"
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
