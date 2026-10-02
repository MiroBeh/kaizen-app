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
    /// per Routine Exercise, each carrying a **copy** of its Prescription —
    /// immediately, so a cold launch mid-workout resumes where it was.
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
                prescription: row.prescription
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
        try? context.save()
        return session
    }

    // MARK: - Growing

    /// Appends an exercise to a Session. It has no Prescription: nothing
    /// prescribed it, which is what leaves its fields empty and unghosted.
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

    /// Writes a Set Entry at the end of a Session Exercise — the tick.
    @discardableResult
    static func log(
        reps: Int,
        weightKilograms: Double?,
        repsFromPrescription: Bool,
        weightFromPrescription: Bool,
        to node: SessionExercise,
        in context: ModelContext
    ) -> SetEntry {
        let entry = SetEntry(
            position: node.sets.count,
            reps: reps,
            weightKilograms: weightKilograms,
            repsFromPrescription: repsFromPrescription,
            weightFromPrescription: weightFromPrescription
        )
        context.insert(entry)
        entry.sessionExercise = node
        try? context.save()
        return entry
    }

    /// Corrects a written set in place, keeping its position in the order.
    static func update(
        _ entry: SetEntry,
        reps: Int,
        weightKilograms: Double?,
        repsFromPrescription: Bool,
        weightFromPrescription: Bool,
        in context: ModelContext
    ) {
        entry.reps = reps
        entry.weightKilograms = weightKilograms
        entry.repsFromPrescription = repsFromPrescription
        entry.weightFromPrescription = weightFromPrescription
        try? context.save()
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
        let emptiesSession = (session?.setCount ?? 0) <= 1

        context.delete(entry)
        if let node {
            renumber(node.orderedSets.filter { $0 !== entry })
        }

        if let session, session.isFinished, emptiesSession {
            delete(session, in: context)
            return
        }
        try? context.save()
    }

    /// Removes a Session Exercise and the sets logged against it, and renumbers
    /// what is left.
    ///
    /// The second path to the zero-set invariant: taking the last Session
    /// Exercise off a finished Session removes the Session.
    static func remove(_ node: SessionExercise, in context: ModelContext) {
        let session = node.session
        let emptiesSession = (session?.setCount ?? 0) <= node.sets.count

        context.delete(node)
        if let session {
            renumber(session.orderedExercises.filter { $0 !== node })

            if session.isFinished, emptiesSession {
                delete(session, in: context)
                return
            }
        }
        try? context.save()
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

    /// Discards a Session: a hard delete, cascading to its Session Exercises and
    /// Set Entries. Behind a confirmation, which is the screen's job.
    static func discard(_ session: Session, in context: ModelContext) {
        delete(session, in: context)
    }

    /// Deletes a Session and everything under it. For a finished Session the
    /// confirmation has to have said this is the only copy.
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
