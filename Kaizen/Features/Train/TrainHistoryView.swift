import SwiftData
import SwiftUI

/// The history list: a journal of days.
///
/// Reverse-chronological under day headers. A day header is never a row
/// identity — two Sessions on one day sit under one header and neither is
/// special, because two-a-day training is real and a one-per-day rule would be
/// enforced against a date the user can freely edit anyway.
///
/// A row shows **what you did, not how much**: there is no volume figure, no
/// total and no duration on any history surface. A journal does not add things
/// up, and a duration is unobtainable by design.
struct TrainHistoryView: View {
    @Environment(\.dismiss) private var dismiss

    /// Every Session in this list is finished — the one in progress is the
    /// resume card's job, not history's.
    @Query(
        filter: #Predicate<Session> { $0.isFinished == true },
        sort: \Session.date,
        order: .reverse
    )
    private var sessions: [Session]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if sessions.isEmpty {
                    Text("No finished sessions yet. What you log shows up here, newest first.")
                        .font(.footnote)
                        .foregroundStyle(HUD.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 20)
                }

                ForEach(days, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(group.day.hudDayLabel()).hudSectionLabel(HUD.primary)
                            HUDRule()
                        }

                        ForEach(group.sessions, id: \.persistentModelID) { session in
                            NavigationLink(value: TrainRoute.sessionDetail(session)) {
                                row(session)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(HUD.background)
        .navigationBarHidden(true)
    }

    /// Sessions grouped by calendar day, newest day first, newest first inside
    /// the day.
    private var days: [(day: Date, sessions: [Session])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: sessions) { calendar.startOfDay(for: $0.date) }
        return grouped
            .map { (day: $0.key, sessions: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Button("‹  TRAIN") { dismiss() }
                .font(.hudLabel(11))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
            Spacer(minLength: 0)
            Text("HISTORY")
                .font(.hudDisplay(22))
                .foregroundStyle(HUD.accent)
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    private func row(_ session: Session) -> some View {
        HUDPanel(brackets: false, padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(SessionCaption.title(for: session))
                        .font(.hudDisplay(16))
                        .foregroundStyle(HUD.accent)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Text(session.date.hudTime)
                        .font(.hudLabel(10))
                        .foregroundStyle(HUD.secondary)
                }

                if let note = SessionCaption.note(for: session) {
                    Text(note).font(.hudLabel(8)).foregroundStyle(HUD.tertiary)
                }

                // The exercises in the order performed, and the set count.
                Text(SessionCaption.exercises(in: session))
                    .font(.hudLabel(10))
                    .foregroundStyle(HUD.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                Text(SessionCaption.setCount(for: session))
                    .font(.hudLabel(9))
                    .foregroundStyle(HUD.tertiary)
            }
        }
    }
}

/// How a Session reads on a history surface. One place, because the list and
/// the detail have to agree about an ad-hoc Session and a deleted Routine.
enum SessionCaption {

    /// A Session with no Routine reads as an ad-hoc Session; one whose Routine
    /// was since deleted still resolves the name from the tombstone.
    static func title(for session: Session) -> String {
        guard let routine = session.routine else { return String(localized: "AD-HOC SESSION") }
        return routine.name.isEmpty ? String(localized: "UNNAMED ROUTINE") : routine.name
    }

    static func note(for session: Session) -> String? {
        session.routine?.isTombstoned == true ? String(localized: "ROUTINE DELETED") : nil
    }

    static func exercises(in session: Session) -> String {
        let names = session.orderedExercises.map(\.exerciseName)
        guard !names.isEmpty else { return String(localized: "NO EXERCISES") }
        return list(names)
    }

    /// Exercise names in the order performed, as one line.
    static func list(_ names: [String]) -> String {
        names.joined(separator: " · ").uppercased()
    }

    /// `1 SET` / `11 SETS`. A count, never a total: a journal does not add
    /// things up, and there is no volume figure anywhere to pair this with.
    static func setCount(_ count: Int) -> String {
        String(localized: "\(count) SETS")
    }

    static func setCount(for session: Session) -> String {
        setCount(session.setCount)
    }
}

/// One finished Session: every Session Exercise with its Set Entries, and the
/// two things this screen carries that nothing else does.
struct SessionDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let session: Session

    @State private var confirmingDelete = false
    @State private var editingDate = false
    @State private var date = Date.now
    @State private var hasGone = false
    /// The Personal Best per exercise standing before this Session, which a
    /// set here had to beat to carry the mark it got when it was ticked.
    @State private var personalBests: [PersistentIdentifier: SetEntry] = [:]
    /// The marked set whose card is open, after its PB mark was tapped.
    @State private var sharing: SetEntry?

    var body: some View {
        Group {
            if hasGone || isDetached {
                HUD.background
            } else {
                content
            }
        }
        .background(HUD.background)
        .navigationBarHidden(true)
        // `EDIT SESSION` can delete this Session from the screen above — its
        // last set or its last exercise — and pop back here to a model that
        // is gone.
        // Also on the way back from `EDIT SESSION`, whose sets may have changed.
        .onAppear { if isDetached { dismiss() } else { readPersonalBests() } }
        .sheet(item: $sharing) { entry in
            PersonalBestShareSheet(card: PersonalBestCard(
                exercise: entry.sessionExercise?.exerciseName ?? Exercise.missingName,
                set: entry.summary,
                date: session.date
            ))
        }
    }

    private func readPersonalBests() {
        let history = TrainingHistory(context: context)
        var bests: [PersistentIdentifier: SetEntry] = [:]
        for node in session.orderedExercises {
            guard let exercise = node.exercise, bests[exercise.persistentModelID] == nil else { continue }
            bests[exercise.persistentModelID] = history.personalBest(for: exercise, before: session.date)
        }
        personalBests = bests
    }

    /// The set here that beat the exercise's Personal Best, across every panel
    /// it appears in — the same one the logging screen marked.
    private func newBest(of node: SessionExercise) -> SetEntry? {
        guard let exercise = node.exercise else { return nil }
        let sets = session.orderedExercises.filter { $0.exercise === exercise }.flatMap(\.orderedSets)
        return TrainingHistory.newBest(in: sets, over: personalBests[exercise.persistentModelID])
    }

    private var isDetached: Bool { session.modelContext == nil }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                dateBlock

                ForEach(session.orderedExercises, id: \.persistentModelID) { node in
                    panel(node)
                }

                // `EDIT` is a requirement rather than a convenience: a finished
                // Session is editable forever, including adding an exercise you
                // forgot, and this is the only screen that path is reachable
                // from.
                NavigationLink(value: TrainRoute.session(session)) {
                    Text("EDIT SESSION")
                        .font(.hudLabel(12, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(HUD.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: HUD.tapTarget)
                        .hudSurface(fill: .clear, stroke: HUD.accent, brackets: false, radius: HUD.controlRadius)
                }
                .buttonStyle(.plain)

                Button("DELETE SESSION", role: .destructive) { confirmingDelete = true }
                    .buttonStyle(HUDOutlineButtonStyle())
                    .foregroundStyle(HUD.secondary)
            }
            .padding(HUD.screenPadding)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .confirmationDialog("Delete this session?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                hasGone = true
                SessionLifecycle.delete(session, in: context)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This is the only copy of it — nothing is synced anywhere. Every set in it goes.")
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Button("‹  HISTORY") { dismiss() }
                .font(.hudLabel(11))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
            Spacer(minLength: 0)
            Text(SessionCaption.setCount(for: session)).hudSectionLabel()
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    private var dateBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(SessionCaption.title(for: session))
                .font(.hudDisplay(22))
                .foregroundStyle(HUD.accent)
            if let note = SessionCaption.note(for: session) {
                Text(note).font(.hudLabel(9)).foregroundStyle(HUD.tertiary)
            }

            Button {
                date = session.date
                editingDate = true
            } label: {
                HStack(spacing: 8) {
                    Text(verbatim: "\(session.date.hudDate()) · \(session.date.hudTime)")
                        .font(.hudLabel(11))
                        .foregroundStyle(HUD.secondary)
                    Text("EDIT").font(.hudLabel(8)).foregroundStyle(HUD.tertiary)
                }
                .frame(minHeight: 34)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $editingDate) {
            // The editable date is unbounded: a Session can be moved anywhere,
            // which is also why a one-session-per-day rule would be unenforceable.
            NavigationStack {
                VStack(spacing: 16) {
                    DatePicker("", selection: $date)
                        .datePickerStyle(.graphical)
                        .tint(HUD.accent)
                        .padding(.horizontal, 4)

                    Button("SAVE DATE") {
                        session.date = date
                        try? context.save()
                        // A new date moves which Sessions came before this one.
                        readPersonalBests()
                        editingDate = false
                    }
                    .buttonStyle(HUDFilledButtonStyle())
                    Spacer(minLength: 0)
                }
                .padding(HUD.screenPadding)
                .background(HUD.background)
                .navigationBarHidden(true)
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func panel(_ node: SessionExercise) -> some View {
        HUDPanel(brackets: false, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                // Tapping an exercise inside a Session detail opens the
                // per-exercise history — which is reachable from nowhere else.
                if let exercise = node.exercise {
                    NavigationLink(value: TrainRoute.exerciseHistory(exercise)) {
                        exerciseHeader(node, chevron: true)
                    }
                    .buttonStyle(.plain)
                } else {
                    exerciseHeader(node, chevron: false)
                }

                ForEach(Array(node.orderedSets.enumerated()), id: \.element.persistentModelID) { index, entry in
                    HStack(spacing: 10) {
                        Text(verbatim: "\(index + 1)")
                            .font(.hudLabel(10))
                            .foregroundStyle(HUD.tertiary)
                            .frame(width: 14, alignment: .leading)
                        Text(entry.summary)
                            .font(.hudDisplay(15))
                            .foregroundStyle(HUD.primary)
                        Spacer(minLength: 0)
                        if entry === newBest(of: node) {
                            // The badge: tapping it shares this best as a card.
                            Button { sharing = entry } label: { NewBestMark() }
                                .buttonStyle(.plain)
                                // 44pt to hit without growing the 28pt row.
                                .contentShape(.rect.inset(by: -12))
                        }
                    }
                    .frame(minHeight: 28)
                }

                // Read-only here; `EDIT SESSION` is where a note is changed.
                if let note = node.note {
                    NoteLine(note: note)
                }
            }
        }
    }

    private func exerciseHeader(_ node: SessionExercise, chevron: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(node.exerciseName.uppercased())
                .font(.hudDisplay(15))
                .foregroundStyle(HUD.accent)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Text(SessionCaption.setCount(node.sets.count))
                .font(.hudLabel(9))
                .foregroundStyle(HUD.secondary)
            if chevron {
                Text(verbatim: "›").font(.hudDisplay(14)).foregroundStyle(HUD.secondary)
            }
        }
        .frame(minHeight: 34)
        .contentShape(.rect)
    }
}
