import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The delete rules and the contiguous positions, which are invariants rather
/// than preferences: no delete may ever reach logged history, and no stored
/// order may ever hold a gap.
@MainActor
@Suite("Training models")
struct TrainingModelTests {

    @Test("Deleting a Session takes its sets with it and leaves the catalog standing")
    func deletingASessionSparesTheExercise() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)
        let session = Fixture.session(
            routine: routine,
            performed: [(bench, [(8, 80), (8, 80)])],
            in: context
        )
        try context.save()

        context.delete(session)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        // The two things a delete may never cost: the exercise and the Routine.
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<RoutineExercise>()) == 1)
    }

    @Test("Deleting a Routine keeps the history trained under it")
    func deletingARoutineSparesItsSessions() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, nil)], in: context)
        let session = Fixture.session(routine: routine, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        // Nothing in the app does this — a delete writes `deletedAt` instead —
        // but if something ever did, the Session and its sets have to survive
        // it. They are what cannot be reconstructed; the Routine's name is not.
        //
        // What is deliberately *not* asserted is that `session.routine` goes
        // nil. `.nullify` is declared on the side that owns the reference, and
        // `Routine` has no `sessions` array for SwiftData to clear from the
        // other direction — that absence is the guarantee there is no
        // relationship for it to infer a cascade on. A hard-deleted Routine
        // therefore leaves the forward reference as it finds it, which is one
        // more reason the app tombstones instead.
        context.delete(routine)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(session.setCount == 1)
        #expect(session.orderedExercises.first?.exerciseName == "Barbell Bench Press")
        #expect(try context.fetchCount(FetchDescriptor<RoutineExercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
    }

    @Test("A Routine's tombstone keeps the name a Session was trained under")
    func aDeletedRoutineStillResolvesItsName() throws {
        let context = try makeInMemoryContext()
        let routine = Fixture.routine("LEG DAY", in: context)
        let session = Fixture.session(routine: routine, in: context)
        routine.deletedAt = Fixture.date(daysAgo: 0)
        try context.save()

        #expect(session.routine?.name == "LEG DAY")
        #expect(session.routine?.isTombstoned == true)
    }

    @Test("Tombstoning a Routine keeps its name on past Sessions and renumbers the rest")
    func tombstoningKeepsHistoryAndRenumbers() throws {
        let context = try makeInMemoryContext()
        let routines = (0..<3).map { Fixture.routine("ROUTINE \($0)", position: $0, in: context) }
        let session = Fixture.session(routine: routines[1], in: context)
        try context.save()

        routines[1].tombstone(in: context)

        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 3)
        #expect(session.routine?.name == "ROUTINE 1")
        #expect(SessionCaption.note(for: session) == "ROUTINE DELETED")
        #expect([routines[0], routines[2]].map(\.position) == [0, 1])
    }

    @Test("Discarding a Routine deletes it when nothing was trained under it, and tombstones it otherwise")
    func discardDeletesOnlyAnUntrainedRoutine() throws {
        let context = try makeInMemoryContext()
        let routines = (0..<3).map { Fixture.routine("ROUTINE \($0)", position: $0, in: context) }
        let session = Fixture.session(routine: routines[2], in: context)
        try context.save()

        routines[1].discard(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 2)
        #expect([routines[0], routines[2]].map(\.position) == [0, 1])

        routines[2].discard(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 2)
        #expect(session.routine?.isTombstoned == true)
        #expect(routines[0].position == 0)
    }

    @Test("Removing an exercise from a Routine renumbers the survivors and touches no Session")
    func removingARoutineExerciseRenumbers() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let press = Fixture.exercise("Incline Press", catalogID: "incline-press", in: context)
        let routine = Fixture.routine(exercises: [(bench, nil), (fly, nil), (press, nil)], in: context)
        let session = Fixture.session(routine: routine, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        let middle = routine.orderedExercises[1]
        routine.remove(middle, in: context)
        try context.save()

        #expect(routine.orderedExercises.map { $0.exercise?.name } == ["Barbell Bench Press", "Incline Press"])
        #expect(routine.orderedExercises.map(\.position) == [0, 1])
        #expect(session.setCount == 1)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 3)
    }

    @Test("A drag writes contiguous positions, whichever way the row moved")
    func draggingRenumbersContiguously() throws {
        let context = try makeInMemoryContext()
        let routines = (0..<4).map { Fixture.routine("ROUTINE \($0)", position: $0, in: context) }
        try context.save()

        reposition(routines, from: IndexSet(integer: 3), to: 1)
        #expect(routines.inPositionOrder.map(\.name) == ["ROUTINE 0", "ROUTINE 3", "ROUTINE 1", "ROUTINE 2"])
        #expect(routines.inPositionOrder.map(\.position) == [0, 1, 2, 3])

        reposition(routines, from: IndexSet(integer: 0), to: 4)
        #expect(routines.inPositionOrder.map(\.name) == ["ROUTINE 3", "ROUTINE 1", "ROUTINE 2", "ROUTINE 0"])
        #expect(routines.inPositionOrder.map(\.position) == [0, 1, 2, 3])
    }

    @Test("Reordering a Session's exercises keeps positions contiguous and every set where it was")
    func reorderMovesOnlyTheOrder() throws {
        let context = try makeInMemoryContext()
        let squat = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        let bench = Fixture.exercise(in: context)
        let row = Fixture.exercise("Barbell Row", group: .back, catalogID: "barbell-row", in: context)
        let session = Fixture.session(
            finished: false,
            performed: [(squat, [(5, 100)]), (bench, [(8, 60), (8, 60)]), (row, [])],
            in: context
        )
        try context.save()
        let setsBefore = session.orderedExercises.map { ($0.exerciseName, $0.orderedSets.map(\.summary)) }

        // Squats go last, in one drag.
        reposition(session.exercises, from: IndexSet(integer: 0), to: 3)

        let ordered = session.orderedExercises
        #expect(ordered.map(\.exerciseName) == ["Barbell Bench Press", "Barbell Row", "Back Squat"])
        #expect(ordered.map(\.position) == [0, 1, 2])
        for (name, sets) in setsBefore {
            let node = try #require(ordered.first { $0.exerciseName == name })
            #expect(node.orderedSets.map(\.summary) == sets)
            #expect(node.sets.allSatisfy { $0.sessionExercise === node })
        }
    }

    @Test("A bodyweight set stores no weight rather than a zero")
    func bodyweightIsNilNeverZero() throws {
        let context = try makeInMemoryContext()
        let pullUp = Fixture.exercise("Pull-Up", group: .back, catalogID: "pull-up", in: context)
        let session = Fixture.session(performed: [(pullUp, [(8, nil)])], in: context)
        try context.save()

        let logged = try #require(session.orderedExercises.first?.orderedSets.first)
        #expect(logged.weightKilograms == nil)
        #expect(logged.summary == "BW × 8")
    }

    @Test("The rows a panel lays out are the plan, or further when it is exceeded")
    func rowCountFollowsThePlanThenTheSets() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [])], in: context)
        let node = try #require(session.orderedExercises.first)

        node.prescribedSets = 3
        #expect(node.rowCount == 3)

        for index in 0..<4 {
            SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)
            #expect(node.orderedSets.last?.position == index)
        }
        #expect(node.rowCount == 4)

        // No plan at all: the rows are exactly what was written.
        node.prescribedSets = nil
        #expect(node.rowCount == 4)
    }

    @Test("What a Routine Exercise prescribes reads as a count of sets, and nothing else")
    func whatARoutinePrescribes() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, 3), (bench, 1), (bench, nil)], in: context)
        let rows = routine.orderedExercises

        #expect(rows[0].prescriptionSummary == "3 SETS")
        #expect(rows[1].prescriptionSummary == "1 SET")
        // A half-built row: added, and left before its count was filled in.
        #expect(rows[2].prescriptionSummary == nil)
    }

    @Test("Custom-ness and hiddenness are read off the row, never stored twice")
    func derivedExerciseState() throws {
        let context = try makeInMemoryContext()
        let seeded = Fixture.exercise(in: context)
        let mine = Fixture.exercise("Sandbag Carry", group: .core, catalogID: nil, in: context)

        #expect(seeded.isCustom == false)
        #expect(mine.isCustom)
        #expect(mine.isHidden == false)

        mine.hiddenAt = Fixture.date(daysAgo: 0)
        #expect(mine.isHidden)

        // A group a later build invented must not read as the first section.
        seeded.muscleGroupRaw = "forearms"
        #expect(seeded.muscleGroup == .core)
    }
}
