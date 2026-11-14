import Foundation
import SwiftData

/// Every write that starts, grows, prunes or ends a `Session`.
///
/// It lives here rather than in the screens because the rules are invariants
/// over the store and not behaviour of a button: a finished Session is editable
/// forever, so *leaving an edit surface* has to prune exactly as `FINISH` does,
/// and deleting the last Set Entry of a finished Session has to remove the
/// Session whichever screen the tap came from.
///
/// Reads live in `TrainingHistory`; this type only writes.
@MainActor
enum SessionLifecycle {

    // MARK: - Starting

    /// The Session in progress, if there is one. At most one ever is.
    static func inProgress(in context: ModelContext) -> Session? {
        let descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.isFinished == false },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try? context.fetch(descriptor).first
    }

    /// Starts a Session from a Routine, writing it — and one Session Exercise
    /// per Routine Exercise, each carrying a **copy** of its prescribed set
    /// count — immediately, so a cold launch mid-workout resumes where it was.
    ///
    /// A hidden exercise still becomes a Session Exercise: a hide can never
    /// silently change what a Routine trains.
    ///
    /// Returns `nil` when a Session is already in progress, which the screens
    /// prevent by replacing both start affordances with resume rather than by
    /// asking.
    @discardableResult
    static func start(from routine: Routine, in context: ModelContext) -> Session? {
        guard let session = startAdHoc(in: context) else { return nil }
        session.routine = routine

        for (index, row) in routine.orderedExercises.enumerated() {
            let node = SessionExercise(
                position: index,
                exercise: row.exercise,
                prescribedSets: row.prescribedSets
            )
            context.insert(node)
            node.session = session
        }
        try? context.save()
        return session
    }

    /// Starts a Session with no Routine. A real entry point: a Session needs no
    /// Routine, so this works at zero Routines.
    @discardableResult
    static func startAdHoc(in context: ModelContext) -> Session? {
        // The precondition, and the reason it can be this quiet: while a Session
        // is in progress the screens replace both start affordances with
        // resume, so the illegal action is never presented in the first place.
        guard inProgress(in: context) == nil else { return nil }
        let session = Session(date: .now)
        context.insert(session)
        RestClock.shared.reset()
        try? context.save()
        return session
    }

    // MARK: - Growing

    /// Appends an exercise to a Session. It has no set count: nothing prescribed
    /// it, so it opens with one row rather than a plan's worth.
    @discardableResult
    static func add(
        _ exercise: Exercise,
        to session: Session,
        in context: ModelContext
    ) -> SessionExercise {
        let node = SessionExercise(position: session.exercises.count, exercise: exercise)
        context.insert(node)
        node.session = session
        try? context.save()
        return node
    }

    /// Puts a different exercise in a Session Exercise's place — the machine is
    /// taken, or today calls for something else. Keeps its position and its
    /// Prescription, so the plan carries on with the new movement.
    ///
    /// Only for a Session Exercise nothing is logged against: relabelling a
    /// set would rewrite what was lifted.
    static func switchExercise(
        of node: SessionExercise,
        to exercise: Exercise,
        in context: ModelContext
    ) {
        precondition(node.sets.isEmpty, "Switching would relabel logged sets")
        node.exercise = exercise
        try? context.save()
    }

    /// Writes a Set Entry at the end of a Session Exercise — the tick.
    @discardableResult
    static func log(
        _ values: SetValues,
        to node: SessionExercise,
        in context: ModelContext
    ) -> SetEntry {
        let entry = SetEntry(
            position: node.sets.count,
            reps: values.reps,
            weightKilograms: values.weightKilograms
        )
        context.insert(entry)
        entry.sessionExercise = node
        // Editing a finished Session is not resting.
        if node.session?.isFinished == false { RestClock.shared.ticked() }
        try? context.save()
        return entry
    }

    /// Writes a Session Exercise's note: one line, trimmed, capped, and no note
    /// at all when nothing is left.
    static func setNote(_ text: String, on node: SessionExercise, in context: ModelContext) {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        // Trimmed again after the cap, which can land just after a space.
        let note = line.prefix(SessionExercise.noteLimit).trimmingCharacters(in: .whitespaces)
        node.note = note.isEmpty ? nil : note
        try? context.save()
    }

    /// Corrects a written set in place, keeping its position in the order.
    static func update(_ entry: SetEntry, to values: SetValues, in context: ModelContext) {
        entry.reps = values.reps
        entry.weightKilograms = values.weightKilograms
        try? context.save()
    }

    /// One planned set fewer, for this Session only — a set you are not going
    /// to do, which would otherwise stay the first row owed and keep pulling
    /// the open row back to it. Lowers the Session's *copy* of the plan, so the
    /// Routine still says the old number next time, and a cold launch lands past
    /// it. Nothing records that a set was skipped.
    ///
    /// Never below the sets already written: those rows have their own `−`.
    /// Returns whether there was a planned row to drop.
    @discardableResult
    static func dropPlannedSet(of node: SessionExercise, in context: ModelContext) -> Bool {
        guard let planned = node.prescribedSets, planned > node.sets.count else { return false }
        node.prescribedSets = planned - 1
        try? context.save()
        return true
    }

    // MARK: - Deleting part of a Session

    /// Deletes a Set Entry and renumbers the survivors contiguously.
    ///
    /// On a *finished* Session this is one of the two paths to the zero-set
    /// invariant: deleting the last set removes the Session, because a finished
    /// Session holding no sets answers "what did I lift" with silence. The
    /// confirmation that said so is the screen's job, and it has to say it
    /// before this is called.
    static func delete(_ entry: SetEntry, in context: ModelContext) {
        let node = entry.sessionExercise
        let session = node?.session
        let endsSession = deleteEndsSession(entry)

        context.delete(entry)
        if session?.isFinished == false { RestClock.shared.reset() }
        if let node {
            renumber(node.orderedSets.filter { $0 !== entry })
        }

        if let session, endsSession {
            delete(session, in: context)
            return
        }
        try? context.save()
    }

    /// Whether deleting this set also deletes its Session: it is the last set
    /// of a finished one. The screen asks this before it confirms, so the
    /// dialog and the delete cannot disagree.
    static func deleteEndsSession(_ entry: SetEntry) -> Bool {
        guard let session = entry.sessionExercise?.session, session.isFinished else { return false }
        return session.setCount <= 1
    }

    /// Removes a Session Exercise and the sets logged against it, and renumbers
    /// what is left.
    ///
    /// The second path to the zero-set invariant: taking the last Session
    /// Exercise off a finished Session removes the Session.
    static func remove(_ node: SessionExercise, in context: ModelContext) {
        let session = node.session
        let endsSession = removeEndsSession(node)

        context.delete(node)
        if let session {
            renumber(session.orderedExercises.filter { $0 !== node })

            if endsSession {
                delete(session, in: context)
                return
            }
        }
        try? context.save()
    }

    /// Whether removing this Session Exercise also deletes its Session: it
    /// holds every set of a finished one.
    static func removeEndsSession(_ node: SessionExercise) -> Bool {
        guard let session = node.session, session.isFinished else { return false }
        return session.setCount <= node.sets.count
    }

    // MARK: - Ending

    /// Finishes a Session: prunes, renumbers, and writes nothing else. No
    /// summary — the numbers a summary would show are volume and duration, and
    /// neither exists.
    ///
    /// A Session holding no Set Entries is discarded outright rather than kept
    /// as a row that says nothing.
    static func finish(_ session: Session, in context: ModelContext) {
        guard !prune(session, in: context) else { return }
        session.isFinished = true
        try? context.save()
    }

    /// Prunes a finished Session on the way out of an edit surface. Leaving the
    /// edit surface prunes and renumbers exactly as finishing does, because the
    /// invariant is over finished Sessions and not over the `FINISH` button.
    static func settle(_ session: Session, in context: ModelContext) {
        _ = prune(session, in: context)
    }

    /// Deletes a Session and everything under it — discarding one in progress
    /// or deleting a finished one. Behind a confirmation, which is the screen's
    /// job; for a finished Session it has to have said this is the only copy.
    static func delete(_ session: Session, in context: ModelContext) {
        context.delete(session)
        try? context.save()
    }

    // MARK: - The invariant

    /// Drops every Session Exercise holding no sets, renumbers the survivors,
    /// and removes the Session itself when nothing was logged at all.
    ///
    /// - Returns: `true` when the Session was removed, so a caller does not go
    ///   on to write to it.
    @discardableResult
    private static func prune(_ session: Session, in context: ModelContext) -> Bool {
        let empty = session.exercises.filter { $0.sets.isEmpty }
        for node in empty {
            context.delete(node)
        }
        let survivors = session.orderedExercises.filter { node in !empty.contains { $0 === node } }
        renumber(survivors)

        guard survivors.isEmpty else {
            try? context.save()
            return false
        }
        delete(session, in: context)
        return true
    }
}
