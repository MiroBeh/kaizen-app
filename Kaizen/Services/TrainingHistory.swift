import Foundation
import SwiftData

/// The four reads the training surfaces need, all of them per-`Exercise`.
///
/// `WeightTrend` is the nearest neighbour but not the shape to copy: it is a
/// `Sendable` struct handed a pre-fetched array and never touches a
/// `ModelContext`. These queries have to fetch, so this is a context-taking
/// service with `WeightTrend`'s *discipline* instead — no view state, no
/// caching, every figure derived on demand.
///
/// Two rules run through all four:
///
/// - **Finished Sessions only.** The Session in progress is excluded, or
///   mid-Session "last time" would be the set you just did, and a Personal Best
///   could appear and then vanish when a Session is discarded.
/// - **An exercise can appear twice in one Session.** A Routine may list bench
///   at the start and a back-off set at the end, so no query may assume one node
///   per exercise per Session or treat the first hit as the whole story.
///
/// The fetch is always of `SessionExercise` filtered by `exercise`, never of
/// `Session` — one predicated fetch rather than a walk over every Session the
/// user has ever trained.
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
    }

    /// One Session's top set, for the sparkline.
    struct TopSet {
        let date: Date
        let entry: SetEntry
    }

    // MARK: - Last Time

    /// Read across Routines: the last time you benched is the last time you
    /// benched, whatever Routine that Session came from — which is also the only
    /// reading that still answers inside an ad-hoc Session. No Routine join.
    ///
    /// `nil` for an exercise never performed, rather than an empty reading that
    /// would render as a row of dashes.
    func lastTime(for exercise: Exercise) -> LastTime? {
        let bySession = Dictionary(grouping: performedNodes(of: exercise)) { $0.session?.persistentModelID }
        guard
            let latest = bySession.values.max(by: { lhs, rhs in
                (lhs.first?.session?.date ?? .distantPast) < (rhs.first?.session?.date ?? .distantPast)
            }),
            let date = latest.first?.session?.date
        else { return nil }

        return LastTime(
            date: date,
            nodes: latest.inPositionOrder.map(\.orderedSets).filter { !$0.isEmpty }
        )
    }

    // MARK: - Personal Best

    /// The heaviest Set Entry ever recorded against an Exercise, ties broken by
    /// reps.
    ///
    /// A set carrying no external load sorts below every loaded one, so an
    /// exercise trained only at bodyweight reports its best *rep* count — which
    /// is the only honest reading of "heaviest" there.
    func personalBest(for exercise: Exercise) -> SetEntry? {
        performedNodes(of: exercise)
            .flatMap(\.sets)
            .max(by: isLighter)
    }

    // MARK: - The sparkline series

    /// The top set of each finished Session, oldest first — one point per
    /// Session, never one per set.
    func topSets(for exercise: Exercise) -> [TopSet] {
        Dictionary(grouping: performedNodes(of: exercise)) { $0.session?.persistentModelID }
            .values
            .compactMap { nodes -> TopSet? in
                guard
                    let date = nodes.first?.session?.date,
                    let best = nodes.flatMap(\.sets).max(by: isLighter)
                else { return nil }
                return TopSet(date: date, entry: best)
            }
            .sorted { $0.date < $1.date }
    }

    // MARK: - The per-exercise history list

    /// Every finished Session containing the Exercise, newest first, each with
    /// the Session Exercises it was performed under.
    func sessions(containing exercise: Exercise) -> [(session: Session, nodes: [SessionExercise])] {
        Dictionary(grouping: performedNodes(of: exercise)) { $0.session?.persistentModelID }
            .values
            .compactMap { nodes -> (session: Session, nodes: [SessionExercise])? in
                guard let session = nodes.first?.session else { return nil }
                return (session, nodes.inPositionOrder)
            }
            .sorted { $0.session.date > $1.session.date }
    }

    // MARK: - The whole journal

    /// Every finished Session, newest first — the history list, which is not
    /// per-exercise and so does not go through `performedNodes`.
    func finishedSessions() -> [Session] {
        let descriptor = FetchDescriptor<Session>(
            predicate: #Predicate { $0.isFinished == true },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return (try? context.fetch(descriptor)) ?? []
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
    private func isLighter(_ lhs: SetEntry, _ rhs: SetEntry) -> Bool {
        let left = lhs.weightKilograms ?? -1
        let right = rhs.weightKilograms ?? -1
        if left != right { return left < right }
        return lhs.reps < rhs.reps
    }
}
