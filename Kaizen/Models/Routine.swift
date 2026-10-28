import Foundation
import SwiftData

/// A reusable, named, ordered list of exercises the user builds once and trains
/// from repeatedly — "Push Day". A template: nothing about it records what
/// happened, which is a `Session`.
@Model
final class Routine {
    var name: String
    /// Contiguous, and set only by drag-to-reorder. Manual order rather than
    /// recency, which is actively wrong on a push/pull/legs split.
    var position: Int
    /// A tombstone: when this is set the Routine is gone from every surface,
    /// permanently, with no unhide. It exists only so a finished Session can
    /// still resolve the name it was trained under.
    var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \RoutineExercise.routine)
    var exercises: [RoutineExercise]

    init(
        name: String,
        position: Int,
        deletedAt: Date? = nil,
        exercises: [RoutineExercise] = []
    ) {
        self.name = name
        self.position = position
        self.deletedAt = deletedAt
        self.exercises = exercises
    }

    /// Named for the tombstone rather than for the delete, because
    /// `PersistentModel` already has an `isDeleted` meaning "removed from the
    /// context" — one word for two states on one type is how the wrong one gets
    /// read at three in the morning.
    var isTombstoned: Bool { deletedAt != nil }

    /// The only way a Routine leaves: a tombstone, never a delete, so every
    /// Session trained under it still resolves its name. Renumbers the Routines
    /// still live, so no gap is stored.
    func tombstone(in context: ModelContext) {
        deletedAt = .now
        Self.renumberLive(in: context)
    }

    /// Removes a Routine backed out of empty. One nothing was ever trained under
    /// is deleted outright: no Session needs its name, so a tombstone would be
    /// a dead row kept forever. One that was trained is tombstoned as usual.
    func discard(in context: ModelContext) {
        let id = persistentModelID
        let trained = FetchDescriptor<Session>(predicate: #Predicate { $0.routine?.persistentModelID == id })
        guard (try? context.fetchCount(trained)) == 0 else { return tombstone(in: context) }
        context.delete(self)
        try? context.save()
        Self.renumberLive(in: context)
    }

    private static let live = FetchDescriptor<Routine>(predicate: #Predicate { $0.deletedAt == nil })

    private static func renumberLive(in context: ModelContext) {
        renumber(((try? context.fetch(live)) ?? []).inPositionOrder)
        try? context.save()
    }

    /// How many Routines are live, which is the position a new one takes at
    /// the end of the list.
    static func liveCount(in context: ModelContext) -> Int {
        (try? context.fetchCount(live)) ?? 0
    }

    /// The Routine Exercises in the order the user arranged them.
    var orderedExercises: [RoutineExercise] { exercises.inPositionOrder }

    /// Appends an exercise with no set count yet. The editor opens on the row
    /// immediately, with the field empty, so the Routine never holds a number
    /// the user did not choose.
    @discardableResult
    func append(_ exercise: Exercise, in context: ModelContext) -> RoutineExercise {
        let row = RoutineExercise(position: exercises.count, exercise: exercise)
        context.insert(row)
        row.routine = self
        return row
    }

    /// Removes a Routine Exercise and renumbers the survivors. It touches no
    /// Session: a Session Exercise holds its own copy of the set count.
    func remove(_ row: RoutineExercise, in context: ModelContext) {
        context.delete(row)
        renumber(orderedExercises.filter { $0 !== row })
    }
}

extension Routine: Positioned {}

/// One exercise as it appears within a Routine, holding its place in the order
/// and how many sets it asks for. Intended, where a `SessionExercise` is
/// performed.
@Model
final class RoutineExercise {
    var position: Int
    /// Optional because `.nullify` needs somewhere to put the nil, not because
    /// the app ever writes one — nothing hard-deletes an `Exercise`. A nil here
    /// is a data error, and the screens render it as a placeholder name rather
    /// than dropping the row, so a bug stays visible.
    @Relationship(deleteRule: .nullify) var exercise: Exercise?
    var routine: Routine?
    /// How many sets this exercise asks for — the whole of what a Routine
    /// prescribes.
    ///
    /// There is deliberately no prescribed weight and no rep target. Both are
    /// decided set by set, under the bar: the third set of a hard five is not
    /// the first, and one pair of numbers standing for every set of an exercise
    /// is a plan that is wrong by the second row. What the Routine can say
    /// ahead of time is how many times you are going to do it, which is what
    /// lays out the rows on the logging screen.
    ///
    /// A plain `Int?` rather than a stored type: `nil` is "no plan" — a
    /// half-built Routine, an exercise added and then left before its count was
    /// filled in — and there is no sentinel zero to misread.
    var prescribedSets: Int?

    init(
        position: Int,
        exercise: Exercise? = nil,
        prescribedSets: Int? = nil
    ) {
        self.position = position
        self.exercise = exercise
        self.prescribedSets = prescribedSets
    }

    /// The name to show, including when a bug has left the reference nil — the
    /// row stays visible and says so, rather than disappearing from a Routine
    /// the user built.
    var exerciseName: String { exercise?.name ?? Exercise.missingName }

    /// `3 SETS`, which is the entire plan for this row.
    var prescriptionSummary: String? {
        prescribedSets.map { String(localized: "\($0) SETS") }
    }
}

extension RoutineExercise: Positioned {}
