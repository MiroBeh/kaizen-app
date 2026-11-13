import Foundation
import SwiftData

/// The reads the training surfaces need — all of them per-`Exercise` except
/// the last, which is the picker asking what has been trained at all.
///
/// `WeightTrend` is the nearest neighbour but not the shape to copy: it is a
/// `Sendable` struct handed a pre-fetched array and never touches a
/// `ModelContext`. These queries have to fetch, so this is a context-taking
/// service with `WeightTrend`'s *discipline* instead — no view state, no
/// caching, every figure derived on demand.
///
/// Two rules run through all of them:
///
/// - **Finished Sessions only.** The Session in progress is excluded, or
///   mid-Session "last time" would be the set you just did, and a Personal Best
///   could appear and then vanish when a Session is discarded.
/// - **An exercise can appear twice in one Session.** A Routine may list bench
///   at the start and a back-off set at the end, so no query may assume one node
///   per exercise per Session or treat the first hit as the whole story.
///
/// The fetch is always of `SessionExercise`, never of `Session` — one fetch
/// rather than a walk over every Session the user has ever trained. Two of the
/// three predicate it by exercise; `recentlyTrained()` drops the predicate
/// because its question is about all of them, and keeps the shape.
@MainActor
struct TrainingHistory {
    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    /// The most recent finished Session containing an Exercise, and every set
    /// performed against it there.
    struct LastTime {
        let date: Date
        /// One group per Session Exercise, in the order performed — two of them
        /// when the Routine listed the exercise twice.
        let nodes: [[SetEntry]]

        var setCount: Int { nodes.reduce(0) { $0 + $1.count } }

        private var sets: [SetEntry] { nodes.flatMap { $0 } }

        /// The set in the same place last time — row 2 gets what set 2 was —
        /// or `nil` when last time never got that far.
        private func set(at row: Int) -> SetEntry? {
            sets.indices.contains(row - 1) ? sets[row - 1] : nil
        }

        /// The set a row lines up with, else the final set, for a row past the
        /// end of last time.
        func set(lining row: Int) -> SetEntry? { set(at: row) ?? sets.last }

        /// Where an unwritten row starts: the set it lines up with last time,
        /// else the set just done here, else last time's final set.
        static func start(row: Int, lastTime: LastTime?, done: [SetEntry]) -> SetEntry? {
            lastTime?.set(at: row) ?? done.last ?? lastTime?.sets.last
        }
    }

    /// One Session's top set, for the sparkline.
    struct TopSet {
        let date: Date
        let entry: SetEntry
    }

    // MARK: - Last Time

    /// Read within the Routine first: preacher curls on arm day are not the
    /// preacher curls you did on pull day. An exercise this Routine has never
    /// performed — or a Session with no Routine — falls back to the last time
    /// it was done anywhere.
    ///
    /// `nil` for an exercise never performed, rather than an empty reading that
    /// would render as a row of dashes.
    ///
    /// `before` is for editing a finished Session: last time is then the one
    /// before it, never the Session itself or one trained after it.
    func lastTime(for exercise: Exercise, in routine: Routine? = nil, before: Date? = nil) -> LastTime? {
        let nodes = performedNodes(of: exercise).filter { node in
            before.map { (node.session?.date ?? .distantFuture) < $0 } ?? true
        }
        let sessions = Array(Dictionary(grouping: nodes) { $0.session?.persistentModelID }.values)
        let sameRoutine = routine.map { routine in
            sessions.filter { $0.first?.session?.routine?.persistentModelID == routine.persistentModelID }
        } ?? []
        guard
            let latest = (sameRoutine.isEmpty ? sessions : sameRoutine).max(by: { lhs, rhs in
                (lhs.first?.session?.date ?? .distantPast) < (rhs.first?.session?.date ?? .distantPast)
            }),
            let date = latest.first?.session?.date
        else { return nil }

        return LastTime(
            date: date,
            nodes: latest.inPositionOrder.map(\.orderedSets).filter { !$0.isEmpty }
        )
    }

    // MARK: - The per-exercise history screen

    /// Everything the per-exercise history screen shows, read off one fetch.
    struct Record {
        /// Every finished Session containing the Exercise, newest first, each
        /// with the Session Exercises it was performed under.
        let sessions: [(session: Session, nodes: [SessionExercise])]
        /// The top set of each of those Sessions, oldest first — one point per
        /// Session, never one per set. The sparkline's series.
        let topSets: [TopSet]

        /// The heaviest Set Entry ever recorded against the Exercise, ties
        /// broken by reps.
        ///
        /// A set carrying no external load sorts below every loaded one, so an
        /// exercise trained only at bodyweight reports its best *rep* count —
        /// which is the only honest reading of "heaviest" there.
        var personalBest: SetEntry? { topSets.map(\.entry).max(by: TrainingHistory.isLighter) }
    }

    func record(for exercise: Exercise) -> Record {
        let sessions = Dictionary(grouping: performedNodes(of: exercise)) { $0.session?.persistentModelID }
            .values
            .compactMap { nodes -> (session: Session, nodes: [SessionExercise])? in
                guard let session = nodes.first?.session else { return nil }
                return (session, nodes.inPositionOrder)
            }
            .sorted { $0.session.date > $1.session.date }
        let topSets = sessions.reversed().compactMap { row in
            row.nodes.flatMap(\.sets).max(by: Self.isLighter).map { TopSet(date: row.session.date, entry: $0) }
        }
        return Record(sessions: sessions, topSets: topSets)
    }

    // MARK: - A new Personal Best, as it is ticked

    /// The Personal Best across finished Sessions — the figure a set in the
    /// Session in progress has to beat. Read once when the logging screen opens.
    ///
    /// `before` is for a finished Session's detail: the best it had to beat is
    /// the one standing before it, never its own or a later one.
    func personalBest(for exercise: Exercise, before: Date? = nil) -> SetEntry? {
        performedNodes(of: exercise)
            .filter { node in before.map { (node.session?.date ?? .distantFuture) < $0 } ?? true }
            .flatMap(\.sets)
            .max(by: Self.isLighter)
    }

    /// The one set in `sets` — an exercise's sets in this Session, in order —
    /// that beat the Personal Best and every set before it here: the last one to
    /// do so, so a later best takes the mark from an earlier one.
    ///
    /// `nil` with no Personal Best to beat: the first time on an exercise every
    /// set would otherwise be one. Matching a Personal Best is not beating it.
    static func newBest(in sets: [SetEntry], over best: SetEntry?) -> SetEntry? {
        guard var standing = best else { return nil }
        var marked: SetEntry?
        for set in sets where isLighter(standing, set) {
            standing = set
            marked = set
        }
        return marked
    }

    // MARK: - What has actually been trained

    /// One Exercise, and when it was last performed.
    struct Trained {
        let exercise: Exercise
        /// The date of the most recent finished Session it appeared in.
        let date: Date
    }

    /// Every Exercise this store has actually trained, most recent first.
    ///
    /// What the picker's `USED BEFORE` block reads. The catalog is 70 entries
    /// and a person's own catalog is about fifteen; those fifteen are what the
    /// first screenful should be.
    ///
    /// **Recency, and never frequency.** How often you have done something is a
    /// tally, and nothing in this app is added up — ranking by one would turn
    /// the picker into a scoreboard of your own training. When it last happened
    /// is a fact a row can state; how many times is a verdict.
    ///
    /// The one read here that is not per-exercise, and so the one that cannot go
    /// through `performedNodes(of:)`: it fetches every Session Exercise once and
    /// groups, rather than asking the same question seventy times. Nothing is
    /// capped — the list is bounded by what the user has ever trained, and how
    /// many of those fit on a screen is the picker's business, not this one's.
    func recentlyTrained() -> [Trained] {
        var descriptor = FetchDescriptor<SessionExercise>()
        // Every node reads its Session and its sets below; fetched one fault at
        // a time, that is two trips per node ever logged.
        descriptor.relationshipKeyPathsForPrefetching = [\.session, \.sets]
        let nodes = (try? context.fetch(descriptor)) ?? []
        var latest: [PersistentIdentifier: Trained] = [:]

        for node in nodes {
            guard
                let session = node.session, session.isFinished, !node.sets.isEmpty,
                let exercise = node.exercise
            else { continue }

            // An exercise performed twice in one Session is one entry at that
            // Session's date — the same rule every other read here holds to.
            let id = exercise.persistentModelID
            if let seen = latest[id], seen.date >= session.date { continue }
            latest[id] = Trained(exercise: exercise, date: session.date)
        }

        // Everything in one Session shares its date, so a tie is broken by name:
        // the block has to come back in the same order it went out, or it
        // reshuffles itself between two openings of the same sheet.
        return latest.values.sorted {
            $0.date == $1.date ? $0.exercise.name < $1.exercise.name : $0.date > $1.date
        }
    }

    // MARK: - The one fetch

    /// Every Session Exercise against this exercise that belongs to a finished
    /// Session and holds at least one set.
    ///
    /// The predicate matches on the stored relationship, so this is one fetch
    /// over `SessionExercise` rather than a traversal of every `Session`. The
    /// finished check is applied after the fetch rather than inside it: it would
    /// mean reaching through an optional relationship in a `#Predicate`, and the
    /// rows this filters are only ever the ones for a single exercise.
    private func performedNodes(of exercise: Exercise) -> [SessionExercise] {
        let id = exercise.persistentModelID
        let descriptor = FetchDescriptor<SessionExercise>(
            predicate: #Predicate { $0.exercise?.persistentModelID == id }
        )
        let nodes = (try? context.fetch(descriptor)) ?? []
        return nodes.filter { $0.session?.isFinished == true && !$0.sets.isEmpty }
    }

    /// Heaviest wins, and reps break a tie. A set with no external load is
    /// lighter than any loaded set.
    private nonisolated static func isLighter(_ lhs: SetEntry, _ rhs: SetEntry) -> Bool {
        let left = lhs.weightKilograms ?? -1
        let right = rhs.weightKilograms ?? -1
        if left != right { return left < right }
        return lhs.reps < rhs.reps
    }
}
