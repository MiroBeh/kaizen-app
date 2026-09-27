import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// A store that exists only for the duration of one test.
@MainActor
func makeInMemoryContext() throws -> ModelContext {
    let container = try ModelContainer(
        for: Schema(CurrentSchema.models, version: CurrentSchema.versionIdentifier),
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    return ModelContext(container)
}

/// Fixed dates, so no test depends on the day it happens to run — or on the
/// time zone of the machine running it.
enum Fixture {

    /// UTC, so a "day" is always 24 hours and the windows in `WeightTrend`
    /// cannot shift under a daylight-saving change.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    /// 2025-06-15 15:06:40 UTC. Mid-afternoon, so "today" already has hours
    /// behind it — a morning weigh-in today has to fall inside the current week.
    static let now = Date(timeIntervalSince1970: 1_750_000_000)

    /// Midnight-relative day offset from `now`, at `hour:minute` UTC.
    static func date(daysAgo: Int, hour: Int = 7, minute: Int = 20) -> Date {
        let midnight = calendar.startOfDay(for: now)
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: midnight) ?? midnight
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    /// Weigh-ins at `kilograms`, one per day, for each day in `days`.
    @MainActor
    static func weights(
        days: some Sequence<Int>,
        kilograms: Double,
        in context: ModelContext
    ) -> [WeightEntry] {
        days.map { daysAgo in
            let entry = WeightEntry(date: date(daysAgo: daysAgo), kilograms: kilograms, source: .manual)
            context.insert(entry)
            return entry
        }
    }
}

/// Comparison that tolerates the last bits of a `Double`, so a test states the
/// number it means rather than the number the arithmetic happens to land on.
func expectClose(
    _ value: Double?,
    _ expected: Double,
    tolerance: Double = 0.0001,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    let value = try #require(value, "expected a value, got nil", sourceLocation: sourceLocation)
    #expect(
        abs(value - expected) < tolerance,
        "expected \(expected) ± \(tolerance), got \(value)",
        sourceLocation: sourceLocation
    )
}
