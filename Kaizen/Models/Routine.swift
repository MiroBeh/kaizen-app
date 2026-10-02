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

    /// The Routine Exercises in the order the user arranged them.
    var orderedExercises: [RoutineExercise] { exercises.inPositionOrder }

    /// Appends an exercise with no Prescription yet. The Prescription editor
    /// opens on the row immediately, with empty fields, so the Routine never
    /// holds a number the user did not choose.
    @discardableResult
    func append(_ exercise: Exercise, in context: ModelContext) -> RoutineExercise {
        let row = RoutineExercise(position: exercises.count, exercise: exercise)
        context.insert(row)
        row.routine = self
        return row
    }

    /// Removes a Routine Exercise and renumbers the survivors. It touches no
    /// Session: a Session Exercise holds its own copy of the plan.
    func remove(_ row: RoutineExercise, in context: ModelContext) {
        context.delete(row)
        renumber(orderedExercises.filter { $0 !== row })
    }
}

extension Routine: Positioned {}

/// One exercise as it appears within a Routine, holding its place in the order
/// and its Prescription. Intended, where a `SessionExercise` is performed.
@Model
final class RoutineExercise {
    var position: Int
    /// Optional because `.nullify` needs somewhere to put the nil, not because
    /// the app ever writes one — nothing hard-deletes an `Exercise`. A nil here
    /// is a data error, and the screens render it as a placeholder name rather
    /// than dropping the row, so a bug stays visible.
    @Relationship(deleteRule: .nullify) var exercise: Exercise?
    var routine: Routine?
    /// `nil` only on a half-built Routine: an exercise added and then left
    /// before its Prescription was filled in.
    var prescription: Prescription?

    init(
        position: Int,
        exercise: Exercise? = nil,
        prescription: Prescription? = nil
    ) {
        self.position = position
        self.exercise = exercise
        self.prescription = prescription
    }

    /// The name to show, including when a bug has left the reference nil — the
    /// row stays visible and says so, rather than disappearing from a Routine
    /// the user built.
    var exerciseName: String { exercise?.exerciseName ?? Exercise.missingName }
}

extension RoutineExercise: Positioned {}

/// What a Routine Exercise asks for: a number of sets, a rep target and a
/// weight.
///
/// A stored value type rather than three loose fields, so "no plan" is a plain
/// `nil` and there is no sentinel count of zero to misread. SwiftData keeps it
/// as a composite attribute; the one rule that comes with that is **never reach
/// into it from a `#Predicate`** — every fetch filters on `exercise` instead,
/// and "has a Prescription" is read per row in the view.
struct Prescription: Codable, Hashable, Sendable {
    var sets: Int
    var reps: Int
    /// `nil` means no prescribed load — a pull-up — and never a stored `0`.
    var weightKilograms: Double?

    init(sets: Int, reps: Int, weightKilograms: Double? = nil) {
        self.sets = sets
        self.reps = reps
        self.weightKilograms = weightKilograms
    }

    /// `3 × 80 × 8`: sets, weight, reps, the order the Routine editor and the
    /// spec state it in. `3 × BW × 8` when there is no prescribed load.
    var summary: String { "\(sets) × \(rowGhost)" }

    /// What one planned row shows: the Ghost's pair, dim, on the row it applies
    /// to — `80 × 8`.
    var rowGhost: String { hudSetSummary(weightKilograms: weightKilograms, reps: reps) }
}
