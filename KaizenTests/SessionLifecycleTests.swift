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
            exercises: [(bench, 3)],
            in: context
        )

        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        #expect(session.isFinished == false)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(SessionLifecycle.inProgress(in: context) === session)
    }

    @Test("Starting from a Routine copies the set count onto each Session Exercise, in order")
    func startCopiesTheSetCounts() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let routine = Fixture.routine(
            exercises: [
                (bench, 3),
                (fly, 3),
            ],
            in: context
        )

        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        #expect(session.orderedExercises.map(\.exerciseName) == ["Barbell Bench Press", "Cable Fly"])
        #expect(session.orderedExercises.map(\.position) == [0, 1])
        #expect(session.orderedExercises.map(\.prescribedSets) == [3, 3])
    }

    @Test("Editing the Routine afterwards cannot change the Session in progress")
    func theCopyIsNotALiveRead() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, 3)],
            in: context
        )
        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        routine.orderedExercises[0].prescribedSets = 5
        try context.save()

        #expect(session.orderedExercises.first?.prescribedSets == 3)
        #expect(session.orderedExercises.first?.rowCount == 3)
    }

    @Test("A hidden exercise still becomes a Session Exercise")
    func hidingNeverChangesWhatARoutineTrains() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(hidden: true, in: context)
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)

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
        SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)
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
        #expect(node.prescribedSets == nil)
        #expect(node.rowCount == 0)
    }

    @Test("Switching an exercise keeps its place and its plan")
    func switchKeepsPlaceAndPlan() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let press = Fixture.exercise("Dumbbell Bench Press", catalogID: "dumbbell-bench-press", in: context)
        let squat = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        let routine = Fixture.routine(exercises: [(bench, 3), (squat, 4)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        let node = try #require(session.orderedExercises.first)

        SessionLifecycle.switchExercise(of: node, to: press, in: context)

        #expect(session.orderedExercises.map(\.exercise) == [press, squat])
        #expect(node.prescribedSets == 3)
    }

    @Test("Dropping a planned set lowers this Session's plan only, and never below the sets written")
    func dropPlannedSet() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let routine = Fixture.routine(exercises: [(bench, 4), (fly, 3)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        let node = try #require(session.orderedExercises.first)
        for _ in 0..<3 { SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context) }
        SessionLifecycle.log(SetValues(reps: 12, weightKilograms: 15), to: session.orderedExercises[1], in: context)

        // The open row is the bench's fourth set until it is dropped; then the lock screen moves on.
        #expect(WorkoutActivity.state(for: session, history: TrainingHistory(context: context), keeping: nil).row?.exercise == 0)
        #expect(SessionLifecycle.dropPlannedSet(of: node, in: context))
        #expect(node.prescribedSets == 3)
        #expect(routine.orderedExercises[0].prescribedSets == 4)
        #expect(WorkoutActivity.state(for: session, history: TrainingHistory(context: context), keeping: nil).row?.exercise == 1)

        // Every planned row is written now, and an unplanned exercise has no plan to drop.
        #expect(!SessionLifecycle.dropPlannedSet(of: node, in: context))
        #expect(node.prescribedSets == 3)
        let added = SessionLifecycle.add(bench, to: session, in: context)
        #expect(!SessionLifecycle.dropPlannedSet(of: added, in: context))
        #expect(added.prescribedSets == nil)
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
            SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)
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
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)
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

        // What the screen asks before it confirms, and it has to agree.
        #expect(!SessionLifecycle.deleteEndsSession(node.orderedSets[0]))
        SessionLifecycle.delete(node.orderedSets[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(node.orderedSets.map(\.position) == [0])

        #expect(SessionLifecycle.deleteEndsSession(node.orderedSets[0]))
        SessionLifecycle.delete(node.orderedSets[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
        // What `SessionDetailView` reads to know it is showing a deleted Session.
        #expect(session.modelContext == nil)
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

        #expect(!SessionLifecycle.removeEndsSession(session.orderedExercises[0]))
        SessionLifecycle.remove(session.orderedExercises[0], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(session.orderedExercises.map(\.position) == [0])

        #expect(SessionLifecycle.removeEndsSession(session.orderedExercises[0]))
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
        let logged = SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)

        #expect(!SessionLifecycle.deleteEndsSession(logged))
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
        SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)

        SessionLifecycle.delete(session, in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
    }

    @Test("A set is written from the two numbers it was given, and corrected in place")
    func aSetIsWrittenAsGiven() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let node = SessionLifecycle.add(bench, to: session, in: context)

        let logged = SessionLifecycle.log(
            SetValues(reps: 8, weightKilograms: 80),
            to: node,
            in: context
        )
        #expect(logged.reps == 8)
        #expect(logged.weightKilograms == 80)

        // Corrected by hand, keeping its place in the order.
        SessionLifecycle.update(logged, to: SetValues(reps: 7, weightKilograms: 82.5), in: context)
        #expect(logged.reps == 7)
        #expect(logged.weightKilograms == 82.5)
        #expect(logged.position == 0)
    }

    @Test("Resuming a Session never rewrites its date")
    func resumeKeepsTheDate() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = try #require(SessionLifecycle.startAdHoc(in: context))
        let started = session.date
        let node = SessionLifecycle.add(bench, to: session, in: context)
        SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)

        #expect(SessionLifecycle.inProgress(in: context)?.date == started)
        SessionLifecycle.finish(session, in: context)
        #expect(session.date == started)
    }

    // MARK: - The note

    @Test("A note is stored trimmed, on one line, and blank stores no note")
    func noteIsTidied() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [(8, 80)])], in: context)
        let node = try #require(session.orderedExercises.first)

        SessionLifecycle.setNote("  seat height 4 \n", on: node, in: context)
        #expect(node.note == "seat height 4")

        SessionLifecycle.setNote("grip gave out\nnot the back", on: node, in: context)
        #expect(node.note == "grip gave out not the back")

        SessionLifecycle.setNote("   ", on: node, in: context)
        #expect(node.note == nil)
    }

    @Test("A note never runs past its cap")
    func noteIsCapped() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [(8, 80)])], in: context)
        let node = try #require(session.orderedExercises.first)

        SessionLifecycle.setNote(String(repeating: "a", count: 200), on: node, in: context)

        #expect(node.note?.count == SessionExercise.noteLimit)

        // A cap landing just after a space leaves no trailing space.
        SessionLifecycle.setNote(String(repeating: "a", count: 139) + " tail", on: node, in: context)
        #expect(node.note == String(repeating: "a", count: 139))
    }

    @Test("A Session Exercise holding a note but no sets is dropped on finish, note and all")
    func noteAloneDoesNotKeepAnExercise() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [(8, 80)]), (fly, [])], in: context)
        let flyNode = try #require(session.orderedExercises.last)
        SessionLifecycle.setNote("machine taken", on: flyNode, in: context)

        SessionLifecycle.finish(session, in: context)

        #expect(session.orderedExercises.map(\.exerciseName) == ["Barbell Bench Press"])
    }
}
