import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// Typing is the only way a weigh-in gets into the app, and deleting is the
/// only way one gets corrected. Between them that is the whole lifecycle of the
/// single piece of data this tab holds, so both ends are pinned here.
@MainActor
@Suite("Weight entries")
struct WeightEntryTests {

    /// Newest first, which is the order the screen reads and the order its
    /// per-row deltas are computed against.
    private func stored(in context: ModelContext) throws -> [WeightEntry] {
        try context.fetch(
            FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        )
    }

    @Test("A weigh-in is manual unless it says otherwise")
    func manualIsTheDefault() throws {
        let context = try makeInMemoryContext()
        let entry = WeightEntry(date: Fixture.date(daysAgo: 0), kilograms: 82.4)
        context.insert(entry)
        try context.save()

        #expect(entry.source == .manual)
    }

    @Test("Deleting a weigh-in removes it and leaves the rest alone")
    func deletingOneLeavesTheRest() throws {
        let context = try makeInMemoryContext()
        _ = Fixture.weights(days: 0...4, kilograms: 82, in: context)
        try context.save()
        #expect(try stored(in: context).count == 5)

        // The row the screen would hand `onDelete` for the second line down.
        let middle = try stored(in: context)[1]
        let doomedDate = middle.date
        context.delete(middle)
        try context.save()

        let survivors = try stored(in: context)
        #expect(survivors.count == 4)
        #expect(!survivors.contains { $0.date == doomedDate })
    }

    @Test("Deleting the last weigh-in empties the trend rather than breaking it")
    func deletingTheLastOneIsSafe() throws {
        let context = try makeInMemoryContext()
        let entry = WeightEntry(date: Fixture.date(daysAgo: 0), kilograms: 82.4)
        context.insert(entry)
        try context.save()

        context.delete(entry)
        try context.save()

        #expect(try stored(in: context).isEmpty)
        // The screen reads this straight into its headline number, so an empty
        // history has to come back as "nothing to say" rather than a zero.
        let trend = WeightTrend(
            entries: try stored(in: context),
            referenceDate: Fixture.now,
            calendar: Fixture.calendar
        )
        #expect(trend.currentAverage == nil)
        #expect(trend.lastWeek == nil)
        #expect(trend.series.isEmpty)
    }

    @Test("A deleted weigh-in stops counting towards the average")
    func deletingChangesTheTrend() throws {
        let context = try makeInMemoryContext()
        // Six days at 80, and one outlier that drags the week's mean up.
        _ = Fixture.weights(days: 1...6, kilograms: 80, in: context)
        let typo = WeightEntry(date: Fixture.date(daysAgo: 0), kilograms: 108, source: .manual)
        context.insert(typo)
        try context.save()

        func average() throws -> Double? {
            WeightTrend(
                entries: try stored(in: context),
                referenceDate: Fixture.now,
                calendar: Fixture.calendar
            ).currentAverage
        }

        // 108 is a mistyped 80.8, and it moves the average by four kilos.
        try expectClose(average(), (80 * 6 + 108) / 7)

        context.delete(typo)
        try context.save()

        // Deleting it is the correction, and the number follows immediately.
        try expectClose(average(), 80)
    }

    @Test("Nothing in the schema carries an Apple Health identifier any more")
    func theImportLeftNoTrace() throws {
        let context = try makeInMemoryContext()
        context.insert(WeightEntry(date: Fixture.date(daysAgo: 0), kilograms: 82))
        try context.save()

        // Two cases, neither of them an import. A third would mean the import
        // came back without this test being asked about it.
        #expect(WeightSource(rawValue: "appleHealth") == nil)
        #expect(WeightSource(rawValue: "manual") == .manual)
        #expect(WeightSource(rawValue: "sample") == .sample)
    }

    @Test("A day with a weigh-in counts as logged, whatever the time")
    func oneWeighInPerDay() throws {
        let context = try makeInMemoryContext()
        let entries = Fixture.weights(days: [1], kilograms: 82, in: context)

        #expect(entries.hasEntry(on: Fixture.date(daysAgo: 1, hour: 23), calendar: Fixture.calendar))
        #expect(!entries.hasEntry(on: Fixture.date(daysAgo: 0), calendar: Fixture.calendar))
        #expect(!entries.hasEntry(on: Fixture.date(daysAgo: 2), calendar: Fixture.calendar))
    }
}
