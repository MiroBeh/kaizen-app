import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The trend maths is the one part of the app that turns data into a claim about
/// the user's body, so it gets tested against hand-built histories rather than
/// against whatever happens to be in the store.
@MainActor
@Suite("Weight trend")
struct WeightTrendTests {

    private func trend(_ entries: [WeightEntry]) -> WeightTrend {
        WeightTrend(entries: entries, referenceDate: Fixture.now, calendar: Fixture.calendar)
    }

    @Test("A week-on-week loss is the difference of the two 7-day averages")
    func weekOnWeekLoss() throws {
        let context = try makeInMemoryContext()
        var entries = Fixture.weights(days: 0...6, kilograms: 80, in: context)
        entries += Fixture.weights(days: 7...13, kilograms: 81, in: context)

        let result = trend(entries)

        try expectClose(result.currentAverage, 80)
        try expectClose(result.lastWeek, -1)
    }

    @Test("The week before compares week 1 against week 2")
    func weekBefore() throws {
        let context = try makeInMemoryContext()
        var entries = Fixture.weights(days: 0...6, kilograms: 80, in: context)
        entries += Fixture.weights(days: 7...13, kilograms: 81, in: context)
        entries += Fixture.weights(days: 14...20, kilograms: 82.5, in: context)

        let result = trend(entries)

        try expectClose(result.weekBefore, -1.5)
    }

    @Test("The month delta compares this week against the week 23–29 days back")
    func lastMonth() throws {
        let context = try makeInMemoryContext()
        var entries = Fixture.weights(days: 0...6, kilograms: 80, in: context)
        entries += Fixture.weights(days: 23...29, kilograms: 84, in: context)

        let result = trend(entries)

        try expectClose(result.lastMonth, -4)
        // Weeks 1 and 2 are empty, so there is nothing honest to say about them.
        #expect(result.lastWeek == nil)
        #expect(result.weekBefore == nil)
    }

    @Test("A weigh-in on a week boundary counts in exactly one week")
    func boundaryDayIsNotCountedTwice() throws {
        let context = try makeInMemoryContext()
        var entries = Fixture.weights(days: 0...6, kilograms: 80, in: context)
        // Midnight on the first day of the previous week: the awkward case. If
        // the windows overlapped, this would drag the current average up.
        let boundary = WeightEntry(
            date: Fixture.date(daysAgo: 7, hour: 0, minute: 0),
            kilograms: 100,
            source: .manual
        )
        context.insert(boundary)
        entries.append(boundary)

        let result = trend(entries)

        try expectClose(result.currentAverage, 80)
    }

    @Test("A weigh-in from this morning counts towards this week")
    func todaysWeighInCounts() throws {
        let context = try makeInMemoryContext()
        let entry = WeightEntry(
            date: Fixture.date(daysAgo: 0, hour: 7, minute: 20),
            kilograms: 79,
            source: .manual
        )
        context.insert(entry)
        let entries = [entry]

        try expectClose(trend(entries).currentAverage, 79)
    }

    @Test("An empty history reports nothing rather than zero")
    func emptyHistory() {
        let result = trend([])

        #expect(result.currentAverage == nil)
        #expect(result.lastWeek == nil)
        #expect(result.weekBefore == nil)
        #expect(result.lastMonth == nil)
        #expect(result.series.isEmpty)
    }

    @Test("Entries in any order give the same answer")
    func orderIndependent() throws {
        let context = try makeInMemoryContext()
        var entries = Fixture.weights(days: 0...6, kilograms: 80, in: context)
        entries += Fixture.weights(days: 7...13, kilograms: 82, in: context)

        let forwards = trend(entries)
        let backwards = trend(Array(entries.reversed()))

        try expectClose(backwards.lastWeek, try #require(forwards.lastWeek))
        #expect(backwards.series == forwards.series)
    }

    @Test("The sparkline has one point per day over the 30-day window")
    func seriesLength() throws {
        let context = try makeInMemoryContext()
        let entries = Fixture.weights(days: 0...35, kilograms: 80, in: context)

        let result = trend(entries)

        #expect(result.series.count == 30)
        #expect(result.series.allSatisfy { abs($0 - 80) < 0.0001 })
    }

    @Test("A gap in the middle is carried forward, keeping the line continuous")
    func gapsAreCarriedForward() throws {
        let context = try makeInMemoryContext()
        var entries = Fixture.weights(days: 0...5, kilograms: 79, in: context)
        // Days 6–17 missing: two weeks without stepping on the scale.
        entries += Fixture.weights(days: 18...35, kilograms: 82, in: context)

        let result = trend(entries)

        #expect(result.series.count == 30)
        #expect(result.series.allSatisfy { $0.isFinite })
        // Oldest first: the series starts near the old weight and ends near the new.
        try expectClose(result.series.last, 79, tolerance: 1.5)
        try expectClose(result.series.first, 82, tolerance: 1.5)
    }

    @Test("A history shorter than the window yields a shorter series, not padding")
    func leadingGapIsNotInvented() throws {
        let context = try makeInMemoryContext()
        let entries = Fixture.weights(days: 0...9, kilograms: 80, in: context)

        let result = trend(entries)

        // Nothing is known before day 9, so nothing is drawn there. The centred
        // window reaches three days past the oldest entry.
        #expect(result.series.count <= 13)
        #expect(result.series.count >= 10)
    }
}
