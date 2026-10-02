import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// Starting, resuming, finishing and editing a Session — and the one invariant
/// underneath all of it: no finished Session holds zero Set Entries.
@MainActor
@Suite("Session lifecycle")
struct SessionLifecycleTests {

    @Test("A Session is written on start, so a cold launch can resume it")
    func startWritesImmediately() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, Prescription(sets: 3, reps: 8, weightKilograms: 80))],
            in: context
        )

        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        #expect(session.isFinished == false)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(SessionLifecycle.inProgress(in: context) === session)
    }

    @Test("Starting from a Routine copies the plan onto each Session Exercise, in order")
    func startCopiesThePrescriptions() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let routine = Fixture.routine(
            exercises: [
                (bench, Prescription(sets: 3, reps: 8, weightKilograms: 80)),
                (fly, Prescription(sets: 3, reps: 14, weightKilograms: 22.5)),
            ],
            in: context
        )

        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        #expect(session.orderedExercises.map(\.exerciseName) == ["Barbell Bench Press", "Cable Fly"])
        #expect(session.orderedExercises.map(\.position) == [0, 1])
        #expect(session.orderedExercises.first?.prescription == Prescription(sets: 3, reps: 8, weightKilograms: 80))
    }

    @Test("Editing the Routine afterwards cannot change the Session in progress")
    func theCopyIsNotALiveRead() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, Prescription(sets: 3, reps: 8, weightKilograms: 80))],
            in: context
        )
        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        routine.orderedExercises[0].prescription = Prescription(sets: 5, reps: 5, weightKilograms: 100)
        try context.save()

        #expect(session.orderedExercises.first?.prescription?.sets == 3)
        #expect(session.orderedExercises.first?.rowCount == 3)
    }

    @Test("A hidden exercise still becomes a Session Exercise")
    func hidingNeverChangesWhatARoutineTrains() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(hidden: true, in: context)
        let routine = Fixture.routine(exercises: [(bench, Prescription(sets: 3, reps: 8))], in: context)

        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        #expect(session.orderedExercises.count == 1)
        #expect(session.orderedExercises.first?.exercise?.isHidden == true)
    }

    @Test("At most one Session is in progress")
    func aSecondStartIsRefused() throws {
        let context = try makeInMemoryContext()
        let routine = Fixture.routine(in: context)
        _ = try #require(SessionLifecycle.startAdHoc(in: context))

        #expect(SessionLifecycle.start(from: routine, in: context) == nil)
        #expect(SessionLifecycle.startAdHoc(in: context) == nil)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)

        // A finished Session is not in the way of the next one.
        let first = try #require(SessionLifecycle.inProgress(in: context))
        let bench = Fixture.exercise(in: context)
        let node = SessionLifecycle.add(bench, to: first, in: context)
        SessionLifecycle.log(reps: 8, weightKilograms: 80, repsFromPrescription: false, weightFromPrescription: false, to: node, in: context)
        SessionLifecycle.finish(first, in: context)

        #expect(SessionLifecycle.inProgress(in: context) == nil)
        #expect(SessionLifecycle.startAdHoc(in: context) != nil)
    }

    @Test("An exercise added to a Session was prescribed nothing")
    func addedMidSessionHasNoPlan() throws {
        let context = try makeInMemoryContext()
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let bench = Fixture.exercise(in: context)

        let node = SessionLifecycle.add(bench, to: session, in: context)

        #expect(session.routine == nil)
        #expect(node.prescription == nil)
        #expect(node.rowCount == 0)
    }

    @Test("Finishing prunes the exercises nothing was logged against")
    func finishPrunesAndRenumbers() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let press = Fixture.exercise("Incline Press", catalogID: "incline-press", in: context)
        let routine = Fixture.routine(
            exercises: [(bench, nil), (fly, nil), (press, nil)],
            in: context
        )
        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        // Bench and the incline press were done; the fly in the middle was not.
        for node in [session.orderedExercises[0], session.orderedExercises[2]] {
            SessionLifecycle.log(reps: 8, weightKilograms: 80, repsFromPrescription: false, weightFromPrescription: false, to: node, in: context)
        }

        SessionLifecycle.finish(session, in: context)
        try context.save()

        #expect(session.isFinished)
        #expect(session.orderedExercises.map(\.exerciseName) == ["Barbell Bench Press", "Incline Press"])
        #expect(session.orderedExercises.map(\.position) == [0, 1])
        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 2)
    }

    @Test("Finishing a Session that holds no sets discards it outright")
    func finishDiscardsAnEmptySession() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, Prescription(sets: 3, reps: 8))], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        SessionLifecycle.finish(session, in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
    }

    @Test("Leaving the edit surface prunes exactly as finishing does")
    func settlePrunesAFinishedSession() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let session = Fixture.session(performed: [(bench, [(8, 80)])], in: context)
        // An exercise added to a finished Session while editing it, then left empty.
        SessionLifecycle.add(fly, to: session, in: context)
        #expect(session.orderedExercises.count == 2)

        SessionLifecycle.settle(session, in: context)
        try context.save()

        #expect(session.orderedExercises.map(\.exerciseName) == ["Barbell Bench Press"])
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
    }

    @Test("Deleting a finished Session's last set removes the Session")
    func theLastSetTakesTheSessionWithIt() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(performed: [(bench, [(8, 80), (8, 80)])], in: context)
        try context.save()
        let node = try #require(session.orderedExercises.first)

        SessionLifecycle.delete(node.orderedSets[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(node.orderedSets.map(\.position) == [0])

        SessionLifecycle.delete(node.orderedSets[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
    }

    @Test("Deleting a finished Session's last exercise removes the Session too")
    func theLastExerciseTakesTheSessionWithIt() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let session = Fixture.session(
            performed: [(bench, [(8, 80)]), (fly, [(14, 22.5)])],
            in: context
        )
        try context.save()

        SessionLifecycle.remove(session.orderedExercises[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(session.orderedExercises.map(\.position) == [0])

        SessionLifecycle.remove(session.orderedExercises[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
    }

    @Test("Un-ticking the only set of a Session in progress leaves the Session alone")
    func theInvariantIsOverFinishedSessionsOnly() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let node = SessionLifecycle.add(bench, to: session, in: context)
        let logged = SessionLifecycle.log(reps: 8, weightKilograms: 80, repsFromPrescription: false, weightFromPrescription: false, to: node, in: context)

        SessionLifecycle.delete(logged, in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(session.setCount == 0)
        #expect(SessionLifecycle.inProgress(in: context) === session)
    }

    @Test("Discarding a Session in progress leaves nothing behind")
    func discardIsAHardDelete() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let node = SessionLifecycle.add(bench, to: session, in: context)
        SessionLifecycle.log(reps: 8, weightKilograms: 80, repsFromPrescription: false, weightFromPrescription: false, to: node, in: context)

        SessionLifecycle.discard(session, in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
    }

    @Test("A Set Entry records which of its numbers came from the Prescription")
    func theFlagsAreWrittenAsGiven() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let node = SessionLifecycle.add(bench, to: session, in: context)

        let ghosted = SessionLifecycle.log(
            reps: 8,
            weightKilograms: 80,
            repsFromPrescription: true,
            weightFromPrescription: true,
            to: node,
            in: context
        )
        #expect(ghosted.isFullyTyped == false)

        SessionLifecycle.update(
            ghosted,
            reps: 7,
            weightKilograms: 82.5,
            repsFromPrescription: false,
            weightFromPrescription: false,
            in: context
        )
        #expect(ghosted.reps == 7)
        #expect(ghosted.isFullyTyped)
        #expect(ghosted.position == 0)
    }

    @Test("Resuming a Session never rewrites its date")
    func resumeKeepsTheDate() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let started = session.date
        let node = SessionLifecycle.add(bench, to: session, in: context)
        SessionLifecycle.log(reps: 8, weightKilograms: 80, repsFromPrescription: false, weightFromPrescription: false, to: node, in: context)

        #expect(SessionLifecycle.inProgress(in: context)?.date == started)
        SessionLifecycle.finish(session, in: context)
        #expect(session.date == started)
    }
}
