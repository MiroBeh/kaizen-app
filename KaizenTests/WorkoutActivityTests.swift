import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// What the lock screen shows for a Session in progress: its Open Row, and the
/// set the steppers start from.
@MainActor
@Suite("Workout activity")
struct WorkoutActivityTests {

    @Test("The first set starts from the Last Time set it lines up with")
    func firstSetStartsFromLastTime() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        Fixture.session(daysAgo: 3, performed: [(bench, [(8, 80), (6, 85)])], in: context)
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))

        let state = WorkoutActivity.state(for: session, history: TrainingHistory(context: context), keeping: nil)

        #expect(state.row == .init(exercise: 0, set: 1))
        #expect(state.setLabel == "SET 1/3")
        #expect(state.weightKilograms == 80)
        #expect(state.reps == 8)
        #expect(state.lastTime == "80 × 8")
        #expect(!state.weightTouched && !state.repsTouched)
    }

    @Test("A later set starts from the set just done, and past Last Time's end from its final set")
    func laterSetStartsFromThisSession() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        Fixture.session(daysAgo: 3, performed: [(bench, [(8, 80)])], in: context)
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        SessionLifecycle.log(SetValues(reps: 5, weightKilograms: 90), to: session.orderedExercises[0], in: context)

        let state = WorkoutActivity.state(for: session, history: TrainingHistory(context: context), keeping: nil)

        #expect(state.row == .init(exercise: 0, set: 2))
        #expect(state.weightKilograms == 90)
        #expect(state.reps == 5)
        #expect(state.lastTime == "80 × 8")
    }

    @Test("Stepper values survive a sync while the row is the same, and reset when it moves")
    func keepsTheDraftOnTheSameRow() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, 2)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        let history = TrainingHistory(context: context)

        var adjusted = WorkoutActivity.state(for: session, history: history, keeping: nil)
        #expect(adjusted.reps == nil)
        adjusted.reps = 10
        adjusted.repsTouched = true
        #expect(WorkoutActivity.state(for: session, history: history, keeping: adjusted).reps == 10)

        SessionLifecycle.log(SetValues(reps: 7, weightKilograms: nil), to: session.orderedExercises[0], in: context)
        let moved = WorkoutActivity.state(for: session, history: history, keeping: adjusted)
        #expect(moved.row == .init(exercise: 0, set: 2))
        #expect(moved.reps == 7)
        #expect(!moved.repsTouched)
    }

    @Test("Removing the exercise on screen starts the next one fresh, though it takes the same position")
    func removedExerciseDropsItsValues() throws {
        let context = try makeInMemoryContext()
        let squat = Fixture.exercise("Squat", catalogID: nil, in: context)
        let bench = Fixture.exercise("Bench", catalogID: nil, in: context)
        Fixture.session(daysAgo: 3, performed: [(bench, [(8, 80)])], in: context)
        let routine = Fixture.routine(exercises: [(squat, 3), (bench, 3)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        let history = TrainingHistory(context: context)

        let empty = WorkoutActivity.state(for: session, history: history, keeping: nil)
        #expect(empty.reps == nil, "squat has no history")
        SessionLifecycle.remove(session.orderedExercises[0], in: context)

        let next = WorkoutActivity.state(for: session, history: history, keeping: empty)
        #expect(next.row == empty.row, "bench moved up to the same position")
        #expect(next.weightKilograms == 80)
        #expect(next.reps == 8)
    }

    @Test("Every planned set written leaves no row")
    func completeHasNoRow() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, 1)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        SessionLifecycle.log(SetValues(reps: 5, weightKilograms: 60), to: session.orderedExercises[0], in: context)

        let state = WorkoutActivity.state(for: session, history: TrainingHistory(context: context), keeping: nil)

        #expect(state.isComplete)
    }

    @Test("The rest clock runs from the latest tick, stops on a delete, and reaches the lock screen")
    func restClockFollowsTheTicks() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        let history = TrainingHistory(context: context)
        #expect(RestClock.shared.since == nil, "a new Session starts with no clock")

        let entry = SessionLifecycle.log(SetValues(reps: 5, weightKilograms: 60), to: session.orderedExercises[0], in: context)
        let since = try #require(RestClock.shared.since)
        #expect(WorkoutActivity.state(for: session, history: history, keeping: nil).restSince == since)

        SessionLifecycle.delete(entry, in: context)
        #expect(RestClock.shared.since == nil)
        #expect(WorkoutActivity.state(for: session, history: history, keeping: nil).restSince == nil)
    }

    @Test("Editing a finished Session does not start the clock")
    func editingHistoryIsNotResting() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, 3)], in: context)
        let session = try #require(SessionLifecycle.start(from: routine, in: context))
        SessionLifecycle.log(SetValues(reps: 5, weightKilograms: 60), to: session.orderedExercises[0], in: context)
        SessionLifecycle.finish(session, in: context)
        RestClock.shared.reset()

        SessionLifecycle.log(SetValues(reps: 5, weightKilograms: 60), to: session.orderedExercises[0], in: context)

        #expect(RestClock.shared.since == nil)
    }

    @Test("After a relaunch the clock is taken from the activity once, and never over a newer tick")
    func restoresOnce() {
        let killed = Date(timeIntervalSince1970: 1_000)
        let clock = RestClock()
        clock.restore(killed)
        #expect(clock.since == killed)
        clock.reset()
        clock.restore(killed)
        #expect(clock.since == nil, "a stale activity must not revive a clock a delete stopped")

        let ticked = RestClock()
        ticked.ticked(at: Date(timeIntervalSince1970: 2_000))
        ticked.restore(killed)
        #expect(ticked.since == Date(timeIntervalSince1970: 2_000))
    }
}
