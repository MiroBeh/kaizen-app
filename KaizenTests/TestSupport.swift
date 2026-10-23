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

/// Resolves the test bundle, which is where checked-in fixture files land.
private final class TestBundleToken {}

extension Fixture {
    /// A store written by the shipped V1 build, checked in as a binary.
    ///
    /// It is the only way to prove the migration that actually meets real data
    /// on a phone: the V1 shape is no longer in the source, so nothing in the
    /// test suite can write one any more.
    static var v1StoreURL: URL? {
        Bundle(for: TestBundleToken.self).url(forResource: "v1", withExtension: "store")
    }

    /// A store written by the shipped V2 build — the four-tab app, with
    /// check-ins and plan targets in it. Captured at the V2 commit, before the
    /// MVP cut deleted the shapes that could write one.
    static var v2StoreURL: URL? {
        Bundle(for: TestBundleToken.self).url(forResource: "v2", withExtension: "store")
    }
}

// MARK: - Training fixtures

extension Fixture {

    @MainActor
    static func exercise(
        _ name: String = "Barbell Bench Press",
        group: MuscleGroup = .chest,
        catalogID: String? = "barbell-bench-press",
        hidden: Bool = false,
        in context: ModelContext
    ) -> Exercise {
        let exercise = Exercise(
            name: name,
            muscleGroup: group,
            catalogID: catalogID,
            hiddenAt: hidden ? date(daysAgo: 1) : nil
        )
        context.insert(exercise)
        return exercise
    }

    /// A Routine holding one Routine Exercise per entry, in the order given.
    @MainActor
    static func routine(
        _ name: String = "PUSH DAY",
        position: Int = 0,
        exercises: [(Exercise, Int?)] = [],
        in context: ModelContext
    ) -> Routine {
        let routine = Routine(name: name, position: position)
        context.insert(routine)
        for (index, entry) in exercises.enumerated() {
            let row = RoutineExercise(position: index, exercise: entry.0, prescribedSets: entry.1)
            context.insert(row)
            row.routine = routine
        }
        return routine
    }

    /// A Session with its Session Exercises and their sets already written —
    /// finished by default, since every history read ignores the other kind.
    @MainActor
    static func session(
        daysAgo: Int = 0,
        hour: Int = 18,
        finished: Bool = true,
        routine: Routine? = nil,
        performed: [(Exercise, [(reps: Int, weight: Double?)])] = [],
        in context: ModelContext
    ) -> Session {
        let session = Session(
            date: date(daysAgo: daysAgo, hour: hour, minute: 0),
            isFinished: finished,
            routine: routine
        )
        context.insert(session)
        for (index, entry) in performed.enumerated() {
            let node = SessionExercise(position: index, exercise: entry.0)
            context.insert(node)
            node.session = session
            for (setIndex, performedSet) in entry.1.enumerated() {
                let logged = SetEntry(
                    position: setIndex,
                    reps: performedSet.reps,
                    weightKilograms: performedSet.weight
                )
                context.insert(logged)
                logged.sessionExercise = node
            }
        }
        return session
    }
}
