import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// What the history surfaces read, and the two things every one of them has to
/// get right: finished Sessions only, and an exercise can appear twice in one.
@MainActor
@Suite("Training history")
struct TrainingHistoryTests {

    @Test("Last Time is the Session before this one, never the one in progress")
    func lastTimeExcludesTheSessionInProgress() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 9, performed: [(bench, [(8, 70)])], in: context)
        _ = Fixture.session(daysAgo: 3, performed: [(bench, [(8, 80), (7, 80)])], in: context)
        // Today's Session is under way, and two sets into it.
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(6, 85)])], in: context)
        try context.save()

        let history = TrainingHistory(context: context)
        let lastTime = try #require(history.lastTime(for: bench))

        #expect(lastTime.date == Fixture.date(daysAgo: 3, hour: 18, minute: 0))
        #expect(lastTime.nodes.count == 1)
        #expect(lastTime.nodes[0].map(\.summary) == ["80 × 8", "80 × 7"])
    }

    @Test("Editing a finished Session reads the Session before it, never itself or a later one")
    func lastTimeBeforeASessionBeingEdited() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 9, performed: [(bench, [(8, 70)])], in: context)
        let edited = Fixture.session(daysAgo: 5, performed: [(bench, [(8, 75)])], in: context)
        _ = Fixture.session(daysAgo: 1, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        let history = TrainingHistory(context: context)
        #expect(history.lastTime(for: bench)?.nodes[0].map(\.summary) == ["80 × 8"])
        #expect(history.lastTime(for: bench, before: edited.date)?.nodes[0].map(\.summary) == ["70 × 8"])
        // The first time it was ever done has nothing before it.
        #expect(history.lastTime(for: bench, before: Fixture.date(daysAgo: 9, hour: 18, minute: 0)) == nil)
    }

    @Test("Last Time returns both nodes when the exercise appeared twice, in order")
    func lastTimeReadsBothNodes() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        // Bench at the start, a back-off set at the end, with the fly between.
        _ = Fixture.session(
            daysAgo: 2,
            performed: [
                (bench, [(8, 80), (8, 80), (6, 80)]),
                (fly, [(14, 22.5)]),
                (bench, [(12, 60)]),
            ],
            in: context
        )
        try context.save()

        let lastTime = try #require(TrainingHistory(context: context).lastTime(for: bench))

        #expect(lastTime.nodes.count == 2)
        #expect(lastTime.nodes[0].map(\.summary) == ["80 × 8", "80 × 8", "80 × 6"])
        #expect(lastTime.nodes[1].map(\.summary) == ["60 × 12"])
        #expect(lastTime.setCount == 4)
    }

    @Test("Last Time answers inside an ad-hoc Session, across Routines")
    func lastTimeIgnoresRoutines() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let push = Fixture.routine("PUSH DAY", in: context)
        let upper = Fixture.routine("UPPER", position: 1, in: context)
        _ = Fixture.session(daysAgo: 8, routine: push, performed: [(bench, [(8, 75)])], in: context)
        _ = Fixture.session(daysAgo: 4, routine: upper, performed: [(bench, [(8, 82.5)])], in: context)
        // The Session being logged right now has no Routine at all.
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [])], in: context)
        try context.save()

        let lastTime = try #require(TrainingHistory(context: context).lastTime(for: bench))

        #expect(lastTime.nodes[0].map(\.summary) == ["82.5 × 8"])
    }

    @Test("Last Time reads within the Routine first, and falls back to anywhere")
    func lastTimePrefersTheRoutine() throws {
        let context = try makeInMemoryContext()
        let curl = Fixture.exercise("Preacher Curl", catalogID: "preacher-curl", in: context)
        let arms = Fixture.routine("ARMS", in: context)
        let pull = Fixture.routine("PULL", position: 1, in: context)
        let legs = Fixture.routine("LEGS", position: 2, in: context)
        _ = Fixture.session(daysAgo: 8, routine: arms, performed: [(curl, [(10, 30)])], in: context)
        _ = Fixture.session(daysAgo: 4, routine: pull, performed: [(curl, [(12, 20)])], in: context)
        try context.save()

        let history = TrainingHistory(context: context)

        #expect(history.lastTime(for: curl, in: arms)?.nodes[0].map(\.summary) == ["30 × 10"])
        // A Routine that has never done it reads the last time it was done at all.
        #expect(history.lastTime(for: curl, in: legs)?.nodes[0].map(\.summary) == ["20 × 12"])
        #expect(history.lastTime(for: curl)?.set(lining: 3)?.summary == "20 × 12")
    }

    @Test("Each row starts from the set it lines up with last time")
    func eachRowStartsFromItsOwnSet() throws {
        let context = try makeInMemoryContext()
        let curl = Fixture.exercise("Preacher Curl", catalogID: "preacher-curl", in: context)
        _ = Fixture.session(daysAgo: 4, performed: [(curl, [(10, 30), (8, 30)])], in: context)
        let today = Fixture.session(daysAgo: 0, finished: false, performed: [(curl, [(11, 30)])], in: context)
        try context.save()

        let lastTime = TrainingHistory(context: context).lastTime(for: curl)
        let done = try #require(today.orderedExercises.first).orderedSets
        let start = { (row: Int) in TrainingHistory.LastTime.start(row: row, lastTime: lastTime, done: done)?.summary }

        #expect(start(1) == "30 × 10")
        // Set 2 is last time's set 2, not the set just done.
        #expect(start(2) == "30 × 8")
        // Past the end of last time, the set just done carries on.
        #expect(start(3) == "30 × 11")
        #expect(TrainingHistory.LastTime.start(row: 1, lastTime: nil, done: []) == nil)
    }

    @Test("An exercise with no history reports nothing rather than zero")
    func emptyHistory() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        // A Session Exercise that was reached and never logged against is not
        // history: the panel shows nothing at all, not a row of dashes.
        _ = Fixture.session(daysAgo: 1, performed: [(bench, [])], in: context)
        try context.save()

        let history = TrainingHistory(context: context)

        #expect(history.lastTime(for: bench) == nil)
        let record = history.record(for: bench)
        #expect(record.personalBest == nil)
        #expect(record.topSets.isEmpty)
        #expect(record.sessions.isEmpty)
    }

    @Test("Personal Best is the heaviest set ever, with reps breaking a tie")
    func personalBestBreaksTiesOnReps() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 20, performed: [(bench, [(5, 85), (8, 80)])], in: context)
        _ = Fixture.session(daysAgo: 10, performed: [(bench, [(6, 85), (3, 85)])], in: context)
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(10, 100)])], in: context)
        try context.save()

        let best = try #require(TrainingHistory(context: context).record(for: bench).personalBest)

        // 85 × 6 beats 85 × 5 on reps, and the 100 in the Session still in
        // progress is not a Personal Best until that Session is finished.
        #expect(best.summary == "85 × 6")
    }

    @Test("A bodyweight-only exercise reports its best rep count rather than nothing")
    func personalBestAtBodyweight() throws {
        let context = try makeInMemoryContext()
        let pullUp = Fixture.exercise("Pull-Up", group: .back, catalogID: "pull-up", in: context)
        _ = Fixture.session(daysAgo: 6, performed: [(pullUp, [(8, nil), (6, nil)])], in: context)
        _ = Fixture.session(daysAgo: 2, performed: [(pullUp, [(11, nil), (9, nil)])], in: context)
        try context.save()

        let best = try #require(TrainingHistory(context: context).record(for: pullUp).personalBest)
        #expect(best.summary == "BW × 11")

        // And a loaded set beats every bodyweight one, whatever the reps.
        _ = Fixture.session(daysAgo: 1, performed: [(pullUp, [(3, 10)])], in: context)
        try context.save()
        #expect(TrainingHistory(context: context).record(for: pullUp).personalBest?.summary == "10 × 3")
    }

    @Test("A new Personal Best is the last set here to beat the one before it")
    func newBestMovesToTheLaterBest() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 7, performed: [(bench, [(5, 82.5), (8, 80)])], in: context)
        let today = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(5, 82.5), (6, 85), (3, 87.5), (8, 80)])], in: context)
        try context.save()

        let history = TrainingHistory(context: context)
        let best = history.personalBest(for: bench)
        // The Session in progress is not part of the figure it is beating.
        #expect(best?.summary == "82.5 × 5")

        let sets = today.orderedExercises.flatMap(\.orderedSets)
        // 82.5 × 5 only matches; 85 × 6 beats it; 87.5 × 3 beats that and takes the mark.
        #expect(TrainingHistory.newBest(in: sets, over: best)?.summary == "87.5 × 3")
        #expect(TrainingHistory.newBest(in: Array(sets.prefix(2)), over: best)?.summary == "85 × 6")
        #expect(TrainingHistory.newBest(in: Array(sets.prefix(1)), over: best) == nil)
    }

    @Test("A finished Session's new Personal Best is read against the Sessions before it")
    func newBestInAFinishedSession() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 14, performed: [(bench, [(5, 80)])], in: context)
        let past = Fixture.session(daysAgo: 7, performed: [(bench, [(5, 85)])], in: context)
        _ = Fixture.session(daysAgo: 0, performed: [(bench, [(5, 90)])], in: context)
        try context.save()

        let best = TrainingHistory(context: context).personalBest(for: bench, before: past.date)
        // Neither its own set nor the later 90 × 5 is the figure it had to beat.
        #expect(best?.summary == "80 × 5")
        #expect(TrainingHistory.newBest(in: past.orderedExercises.flatMap(\.orderedSets), over: best)?.summary == "85 × 5")
    }

    @Test("The first time on an exercise, nothing is a new Personal Best")
    func noNewBestWithoutHistory() throws {
        let context = try makeInMemoryContext()
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let today = Fixture.session(daysAgo: 0, finished: false, performed: [(fly, [(12, 15), (12, 17.5)])], in: context)
        try context.save()

        let history = TrainingHistory(context: context)
        #expect(history.personalBest(for: fly) == nil)
        #expect(TrainingHistory.newBest(in: today.orderedExercises.flatMap(\.orderedSets), over: nil) == nil)
    }

    @Test("The sparkline series is one point per Session, oldest first")
    func topSetsAreOnePointPerSession() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 14, performed: [(bench, [(8, 70), (8, 72.5)])], in: context)
        _ = Fixture.session(daysAgo: 7, performed: [(bench, [(8, 75), (6, 77.5), (5, 77.5)])], in: context)
        // Two nodes in one Session still produce one point.
        _ = Fixture.session(daysAgo: 1, performed: [(bench, [(8, 80)]), (bench, [(12, 60)])], in: context)
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(1, 120)])], in: context)
        try context.save()

        let series = TrainingHistory(context: context).record(for: bench).topSets

        #expect(series.map { $0.entry.weightKilograms } == [72.5, 77.5, 80])
        #expect(series.map(\.date) == [
            Fixture.date(daysAgo: 14, hour: 18, minute: 0),
            Fixture.date(daysAgo: 7, hour: 18, minute: 0),
            Fixture.date(daysAgo: 1, hour: 18, minute: 0),
        ])
    }

    @Test("The per-exercise history lists every finished Session, newest first")
    func sessionsContainingAnExercise() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let squat = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        _ = Fixture.session(daysAgo: 12, performed: [(bench, [(8, 75)])], in: context)
        _ = Fixture.session(daysAgo: 5, performed: [(squat, [(5, 110)])], in: context)
        _ = Fixture.session(daysAgo: 2, performed: [(bench, [(8, 80)]), (bench, [(12, 60)])], in: context)
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(8, 85)])], in: context)
        try context.save()

        let rows = TrainingHistory(context: context).record(for: bench).sessions

        #expect(rows.count == 2)
        #expect(rows[0].session.date == Fixture.date(daysAgo: 2, hour: 18, minute: 0))
        // Both nodes of the Session that held bench twice, in performed order.
        #expect(rows[0].nodes.count == 2)
        #expect(rows[0].nodes.flatMap(\.orderedSets).map(\.summary) == ["80 × 8", "60 × 12"])
        #expect(rows[1].session.date == Fixture.date(daysAgo: 12, hour: 18, minute: 0))
    }

    // MARK: - Used before

    @Test("Used before is every exercise trained, most recent first")
    func recentsAreRankedByRecency() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let squat = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        let curl = Fixture.exercise("Barbell Curl", group: .arms, catalogID: "barbell-curl", in: context)
        _ = Fixture.session(daysAgo: 20, performed: [(curl, [(10, 30)])], in: context)
        _ = Fixture.session(daysAgo: 8, performed: [(squat, [(5, 110)])], in: context)
        _ = Fixture.session(daysAgo: 2, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        let recents = TrainingHistory(context: context).recentlyTrained()

        #expect(recents.map(\.exercise.name) == ["Barbell Bench Press", "Back Squat", "Barbell Curl"])
        #expect(recents[0].date == Fixture.date(daysAgo: 2, hour: 18, minute: 0))
    }

    @Test("An exercise trained again moves up, and appears once")
    func recentsHoldTheLatestDateOnly() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let squat = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        _ = Fixture.session(daysAgo: 14, performed: [(bench, [(8, 75)])], in: context)
        _ = Fixture.session(daysAgo: 6, performed: [(squat, [(5, 110)])], in: context)
        _ = Fixture.session(daysAgo: 1, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        let recents = TrainingHistory(context: context).recentlyTrained()

        #expect(recents.map(\.exercise.name) == ["Barbell Bench Press", "Back Squat"])
        #expect(recents[0].date == Fixture.date(daysAgo: 1, hour: 18, minute: 0))
    }

    @Test("An exercise performed twice in one Session is one row")
    func recentsCountANodeTwiceAsOnce() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        // Bench at the start and a back-off set at the end.
        _ = Fixture.session(daysAgo: 3, performed: [(bench, [(8, 80)]), (bench, [(12, 60)])], in: context)
        try context.save()

        let recents = TrainingHistory(context: context).recentlyTrained()

        #expect(recents.count == 1)
        #expect(recents[0].date == Fixture.date(daysAgo: 3, hour: 18, minute: 0))
    }

    @Test("The Session in progress has not been trained yet")
    func recentsExcludeTheSessionInProgress() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let squat = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        _ = Fixture.session(daysAgo: 4, performed: [(bench, [(8, 80)])], in: context)
        // Today's Session is under way — squat is not history until it finishes.
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(squat, [(5, 110)])], in: context)
        try context.save()

        let recents = TrainingHistory(context: context).recentlyTrained()

        #expect(recents.map(\.exercise.name) == ["Barbell Bench Press"])
    }

    @Test("An exercise reached but never performed is not used before")
    func recentsIgnoreANodeWithNoSets() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        // The fly came up and the Session ended before a set was written.
        _ = Fixture.session(daysAgo: 3, performed: [(bench, [(8, 80)]), (fly, [])], in: context)
        try context.save()

        let recents = TrainingHistory(context: context).recentlyTrained()

        #expect(recents.map(\.exercise.name) == ["Barbell Bench Press"])
    }

    @Test("Everything in one Session ties, and a tie is broken by name")
    func recentsAreStableWithinASession() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let fly = Fixture.exercise("Cable Fly", catalogID: "cable-fly", in: context)
        let press = Fixture.exercise("Overhead Press", group: .shoulders, catalogID: "overhead-press", in: context)
        _ = Fixture.session(
            daysAgo: 2,
            performed: [(press, [(8, 45)]), (bench, [(8, 80)]), (fly, [(14, 22.5)])],
            in: context
        )
        try context.save()

        let history = TrainingHistory(context: context)

        // The same order twice, so the block cannot reshuffle itself between two
        // openings of the same sheet.
        #expect(history.recentlyTrained().map(\.exercise.name)
            == ["Barbell Bench Press", "Cable Fly", "Overhead Press"])
        #expect(history.recentlyTrained().map(\.exercise.name)
            == history.recentlyTrained().map(\.exercise.name))
    }

    @Test("Nothing trained is an empty block, not a list of the catalog")
    func recentsAreEmptyBeforeTheFirstSession() throws {
        let context = try makeInMemoryContext()
        _ = Fixture.exercise(in: context)
        _ = Fixture.exercise("Back Squat", group: .legs, catalogID: "back-squat", in: context)
        try context.save()

        #expect(TrainingHistory(context: context).recentlyTrained().isEmpty)
    }
}
