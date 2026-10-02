import Foundation
import SwiftData

/// One performed instance of training, on a date, holding what was actually
/// lifted. A Session is in progress from the moment it starts until it is
/// explicitly finished, and only one is ever in progress at a time.
///
/// It is written on start rather than on finish, so it survives a cold launch
/// mid-workout and resumes exactly where it was. It carries one timestamp and
/// nothing else: no `finishedAt`, no `createdAt`, no note, no cached counts, and
/// therefore no duration anywhere in the app.
@Model
final class Session {
    /// A full `Date`, so the time of day is readable on a history row. The
    /// calendar day it belongs to is normalized at read, never stored.
    var date: Date
    var isFinished: Bool
    /// `nil` on an ad-hoc Session, which is a real entry point rather than a
    /// missing Routine. `.nullify` and never a cascade: deleting a Routine may
    /// not take its history with it, and there is no `sessions` array here for
    /// SwiftData to infer one on.
    @Relationship(deleteRule: .nullify) var routine: Routine?

    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise]

    init(
        date: Date = .now,
        isFinished: Bool = false,
        routine: Routine? = nil,
        exercises: [SessionExercise] = []
    ) {
        self.date = date
        self.isFinished = isFinished
        self.routine = routine
        self.exercises = exercises
    }

    /// The Session Exercises in the order they were performed.
    var orderedExercises: [SessionExercise] { exercises.inPositionOrder }

    var setCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    /// The calendar day this Session is filed under, which is what groups the
    /// history list. Two Sessions on one day sit under one header and neither is
    /// special.
    func day(in calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: date)
    }
}

/// One exercise as it appears within a Session, holding the sets performed
/// against it and the Prescription that was asked of it.
///
/// Exists from the moment the exercise comes up, so an exercise reached but not
/// yet started is a real state rather than a gap.
@Model
final class SessionExercise {
    var position: Int
    /// Optional for `.nullify`'s sake; see `RoutineExercise.exercise`. The set
    /// is the thing that cannot be reconstructed, and the exercise's name is
    /// not — so a stray delete costs a name and never a set.
    @Relationship(deleteRule: .nullify) var exercise: Exercise?
    var session: Session?
    /// The Prescription as it stood when this exercise came up — a *copy* taken
    /// at start, not a live read of the Routine, so editing a Routine can no
    /// more change a Session in progress than it can change a finished one.
    ///
    /// `nil` is the single marker for "no plan, no ghost": an ad-hoc Session, or
    /// an exercise added mid-Session.
    var prescription: Prescription?

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.sessionExercise)
    var sets: [SetEntry]

    init(
        position: Int,
        exercise: Exercise? = nil,
        prescription: Prescription? = nil,
        sets: [SetEntry] = []
    ) {
        self.position = position
        self.exercise = exercise
        self.prescription = prescription
        self.sets = sets
    }

    /// The Set Entries in the order they were logged.
    var orderedSets: [SetEntry] { sets.inPositionOrder }

    /// How many rows the logging screen lays out: the plan, or further if the
    /// plan has been exceeded. A prescription is a plan, never a cap.
    var rowCount: Int { max(prescription?.sets ?? 0, sets.count) }

    /// The name to show for an exercise, including when a bug has left the
    /// reference nil — the row stays visible rather than silently disappearing.
    var exerciseName: String { exercise?.exerciseName ?? Exercise.missingName }
}

extension SessionExercise: Positioned {}

/// One logged set within a Session Exercise: the reps performed and the weight
/// used. Always a working set, and only ever written once performed — there is
/// no blank set waiting to be filled in.
@Model
final class SetEntry {
    var position: Int
    /// Non-optional: a Set Entry cannot exist unfilled.
    var reps: Int
    /// `nil` means no external load, never a stored `0`. Its *meaning* — bar
    /// included or not, one hand or the pair — is the user's own convention, and
    /// the app asserts none and validates none.
    var weightKilograms: Double?
    /// `true` only when the stored number came from the Prescription: the Ghost
    /// went in untouched. Typing the number, clearing a field that had a ghost
    /// in it, and tapping `BW` are all `false`.
    ///
    /// Named for the Prescription rather than for typing because two of those
    /// three cases are not typing. Nothing on screen reads either flag; they
    /// exist so the question "how many of these numbers did nobody choose" can
    /// be answered off a backup months from now.
    var repsFromPrescription: Bool
    var weightFromPrescription: Bool
    var sessionExercise: SessionExercise?

    init(
        position: Int,
        reps: Int,
        weightKilograms: Double? = nil,
        repsFromPrescription: Bool = false,
        weightFromPrescription: Bool = false
    ) {
        self.position = position
        self.reps = reps
        self.weightKilograms = weightKilograms
        self.repsFromPrescription = repsFromPrescription
        self.weightFromPrescription = weightFromPrescription
    }

    /// `80 × 8`, or `BW × 8` for a set carrying no external load — weight then
    /// reps, the order `Prescription.summary` states them in.
    var summary: String { hudSetSummary(weightKilograms: weightKilograms, reps: reps) }
}

/// The four numbers a Set Entry is written from, travelling together because
/// they are decided together: what was done, and which of it the user chose.
///
/// It is what the logging screen's draft resolves to and what `SessionLifecycle`
/// writes, so neither side can set three of the four and forget the last.
struct SetValues: Equatable {
    var reps: Int
    var weightKilograms: Double?
    /// True only when the stored number came from the Prescription.
    var repsFromPrescription: Bool
    var weightFromPrescription: Bool

    /// In the same words the written row will use.
    var summary: String { hudSetSummary(weightKilograms: weightKilograms, reps: reps) }

    /// Both numbers chosen by the user, which is every set written anywhere but
    /// the logging screen's Ghost — sample data included.
    static func typed(reps: Int, weightKilograms: Double?) -> SetValues {
        SetValues(
            reps: reps,
            weightKilograms: weightKilograms,
            repsFromPrescription: false,
            weightFromPrescription: false
        )
    }
}

extension SetEntry: Positioned {}
