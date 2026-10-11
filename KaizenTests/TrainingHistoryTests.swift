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

    @Test("Last Time answers inside an ad-hoc Session, and across Routines")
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
        #expect(history.personalBest(for: bench) == nil)
        #expect(history.topSets(for: bench).isEmpty)
        #expect(history.sessions(containing: bench).isEmpty)
    }

    @Test("Personal Best is the heaviest set ever, with reps breaking a tie")
    func personalBestBreaksTiesOnReps() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 20, performed: [(bench, [(5, 85), (8, 80)])], in: context)
        _ = Fixture.session(daysAgo: 10, performed: [(bench, [(6, 85), (3, 85)])], in: context)
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(10, 100)])], in: context)
        try context.save()

        let best = try #require(TrainingHistory(context: context).personalBest(for: bench))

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

        let best = try #require(TrainingHistory(context: context).personalBest(for: pullUp))
        #expect(best.summary == "BW × 11")

        // And a loaded set beats every bodyweight one, whatever the reps.
        _ = Fixture.session(daysAgo: 1, performed: [(pullUp, [(3, 10)])], in: context)
        try context.save()
        #expect(TrainingHistory(context: context).personalBest(for: pullUp)?.summary == "10 × 3")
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

        let series = TrainingHistory(context: context).topSets(for: bench)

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

        let rows = TrainingHistory(context: context).sessions(containing: bench)

        #expect(rows.count == 2)
        #expect(rows[0].session.date == Fixture.date(daysAgo: 2, hour: 18, minute: 0))
        // Both nodes of the Session that held bench twice, in performed order.
        #expect(rows[0].nodes.count == 2)
        #expect(rows[0].nodes.flatMap(\.orderedSets).map(\.summary) == ["80 × 8", "60 × 12"])
        #expect(rows[1].session.date == Fixture.date(daysAgo: 12, hour: 18, minute: 0))
    }

    @Test("The journal is every finished Session, newest first")
    func finishedSessionsAreTheJournal() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(daysAgo: 3, hour: 7, performed: [(bench, [(8, 80)])], in: context)
        // Two on one day: both are history and neither is special.
        _ = Fixture.session(daysAgo: 1, hour: 7, performed: [(bench, [(8, 80)])], in: context)
        _ = Fixture.session(daysAgo: 1, hour: 19, performed: [(bench, [(8, 80)])], in: context)
        _ = Fixture.session(daysAgo: 0, finished: false, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        let journal = TrainingHistory(context: context).finishedSessions()

        #expect(journal.count == 3)
        #expect(journal.map(\.date) == [
            Fixture.date(daysAgo: 1, hour: 19, minute: 0),
            Fixture.date(daysAgo: 1, hour: 7, minute: 0),
            Fixture.date(daysAgo: 3, hour: 7, minute: 0),
        ])
        #expect(journal[0].day(in: Fixture.calendar) == journal[1].day(in: Fixture.calendar))
    }
}
