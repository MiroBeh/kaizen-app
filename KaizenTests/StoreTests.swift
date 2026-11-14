import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The promises this suite holds the app to are the ones that will decide
/// whether a month of real weigh-ins and logged Sessions survives a reinstall.
///
/// What is tested is that the version is *declared*, that a store
/// written by the shipped V1 opens under the current version, and that the
/// current stored shape is pinned — the guard that fails the day a model
/// changes without a new version and a stage to carry the store already on the
/// phone.
@MainActor
@Suite("Store", .serialized)
struct StoreTests {

    /// Each test gets its own directory, so a quarantine in one cannot be seen
    /// by another.
    private func temporaryStoreURL() throws -> URL {
        let directory = URL.temporaryDirectory.appending(path: "KaizenStoreTests/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: "default.store")
    }

    @Test("The schema loads and every model in it can be stored")
    func schemaLoads() throws {
        let context = try makeInMemoryContext()

        context.insert(WeightEntry(date: .now, kilograms: 81.2, source: .manual))
        try context.save()

        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, 3)],
            in: context
        )
        _ = Fixture.session(routine: routine, performed: [(bench, [(8, 80)])], in: context)
        _ = CatalogSeedState.current(in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<RoutineExercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<CatalogSeedState>()) == 1)
        // Eight: one for body weight, six for training, one for the seed state.
        #expect(CurrentSchema.models.count == 8)
    }

    @Test("The schema version is declared, and V1 is carried up by inference")
    func migrationIsDeclared() {
        #expect(CurrentSchema.versionIdentifier == Schema.Version(2, 0, 0))
        // No stage for V1 → V2: it is additive and inferred, and
        // `aV1StoreOpensUnderTheCurrentVersion` is what proves it.
        #expect(KaizenMigrationPlan.schemas.count == 1)
        #expect(KaizenMigrationPlan.stages.isEmpty)
    }

    /// 0.3.0 went to TestFlight writing V1, so a store in exactly that shape is
    /// on real phones. `Fixtures/V1.store` was written by `main` at c629d1f — a
    /// weigh-in, a Routine, and one Session of two exercises and three sets —
    /// and is opened here the way the first launch after the update opens it.
    @Test("A store written by V1 opens under the current version, its sets intact and no note")
    func aV1StoreOpensUnderTheCurrentVersion() throws {
        let fixture = try #require(Bundle(for: FixtureBundle.self).url(forResource: "V1", withExtension: "store"))
        let url = try temporaryStoreURL()
        try FileManager.default.copyItem(at: fixture, to: url)

        let opened = ModelStore.open(at: url)
        #expect(opened.quarantine == nil)
        let context = ModelContext(opened.container)

        let session = try #require(try context.fetch(FetchDescriptor<Session>()).first)
        #expect(session.routine?.orderedExercises.map(\.prescribedSets) == [3, 3])
        #expect(session.orderedExercises.map { $0.orderedSets.map(\.summary) } == [["80 × 8", "80 × 7"], ["BW × 10"]])
        #expect(session.orderedExercises.map(\.note) == [nil, nil])
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)

        // And it goes on being written to, relationships and all.
        let node = try #require(session.orderedExercises.first)
        SessionLifecycle.setNote("seat height 4", on: node, in: context)
        let bench = try #require(node.exercise)
        _ = Fixture.session(performed: [(bench, [(10, 60)])], in: context)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<SessionExercise>()).compactMap(\.note) == ["seat height 4"])
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 4)
    }

    /// The version number cannot see a model change, so this pins what the
    /// current version actually stores. Change it without a new version and a
    /// stage, and the store on the phone is quarantined on the next launch.
    /// Update this list only together with a new version.
    @Test("What the current version stores is pinned, so a model change cannot slip past the version")
    func storedShapeIsPinned() {
        let shape = Schema(CurrentSchema.models).entities
            .map { entity in
                let properties = entity.properties
                    .map { "\($0.name)\($0.isOptional ? "?" : "")" }
                    .sorted()
                return "\(entity.name): \(properties.joined(separator: ", "))"
            }
            .sorted()

        #expect(shape == [
            "CatalogSeedState: seededCatalogVersion",
            "Exercise: catalogID?, hiddenAt?, muscleGroupRaw, name",
            "Routine: deletedAt?, exercises, name, position",
            "RoutineExercise: exercise?, position, prescribedSets?, routine?",
            "Session: date, exercises, isFinished, routine?",
            "SessionExercise: exercise?, note?, position, prescribedSets?, session?, sets",
            "SetEntry: position, reps, sessionExercise?, weightKilograms?",
            "WeightEntry: date, kilograms, sourceRaw",
        ])
    }

    @Test("A prescribed set count survives a store reopen, and so does the absence of one")
    func theSetCountRoundTripsAcrossALaunch() throws {
        let url = try temporaryStoreURL()

        do {
            let context = ModelContext(ModelStore.open(at: url).container)
            let bench = Fixture.exercise(in: context)
            let pullUp = Fixture.exercise("Pull-Up", group: .back, catalogID: "pull-up", in: context)
            _ = Fixture.routine(
                exercises: [
                    (bench, 3),
                    (pullUp, 4),
                    (bench, nil),
                ],
                in: context
            )
            try context.save()
        }

        let context = ModelContext(ModelStore.open(at: url).container)
        let routine = try #require(try context.fetch(FetchDescriptor<Routine>()).first)
        let rows = routine.orderedExercises

        #expect(rows[0].prescribedSets == 3)
        #expect(rows[1].prescribedSets == 4)
        // And no count at all stays no count rather than coming back as a
        // zero — nil is the marker for "no plan", and a zero would read as a
        // plan of no sets.
        #expect(rows[2].prescribedSets == nil)
    }

    @Test("Hiding an exercise changes no Routine and no Session")
    func hidingAnExerciseMovesNoRow() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, 3)],
            in: context
        )
        _ = Fixture.session(routine: routine, performed: [(bench, [(8, 80), (8, 80)])], in: context)
        try context.save()

        bench.hiddenAt = Fixture.date(daysAgo: 0)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<RoutineExercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 2)
        #expect(routine.orderedExercises.first?.exercise?.name == "Barbell Bench Press")
    }

    @Test("Deleting a Session leaves its Routine and its Exercises standing")
    func deletingASessionReachesNoCatalogRow() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(exercises: [(bench, nil)], in: context)
        let session = Fixture.session(routine: routine, performed: [(bench, [(8, 80)])], in: context)
        try context.save()

        context.delete(session)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
    }

    @Test("Data written by one launch is still there on the next")
    func dataSurvivesReopening() throws {
        let url = try temporaryStoreURL()

        do {
            let opened = ModelStore.open(at: url)
            #expect(opened.quarantine == nil)
            let context = ModelContext(opened.container)
            context.insert(WeightEntry(date: Fixture.date(daysAgo: 1), kilograms: 83.1, source: .manual))
            let bench = Fixture.exercise(in: context)
            _ = Fixture.session(daysAgo: 1, performed: [(bench, [(8, 80), (6, 82.5)])], in: context)
            try context.save()
        }

        // A new container over the same file is what an app update amounts to.
        let reopened = ModelStore.open(at: url)
        #expect(reopened.quarantine == nil)
        let context = ModelContext(reopened.container)

        let weights = try context.fetch(FetchDescriptor<WeightEntry>())
        #expect(weights.count == 1)
        #expect(weights.first?.kilograms == 83.1)

        // The sets are the thing that cannot be re-derived from anywhere.
        let sessions = try context.fetch(FetchDescriptor<Session>())
        #expect(sessions.count == 1)
        #expect(sessions.first?.orderedExercises.first?.orderedSets.map(\.summary) == ["80 × 8", "82.5 × 6"])
    }

    @Test("An unreadable store is set aside rather than crashing the app")
    func unreadableStoreIsQuarantined() throws {
        let url = try temporaryStoreURL()
        try Data("this is not a database".utf8).write(to: url)

        let opened = ModelStore.open(at: url)

        let quarantine = try #require(opened.quarantine, "expected the bad store to be quarantined")
        #expect(FileManager.default.fileExists(atPath: quarantine.directory.path))
        // The old bytes are still recoverable…
        let salvaged = quarantine.directory.appending(path: url.lastPathComponent)
        #expect(try Data(contentsOf: salvaged) == Data("this is not a database".utf8))
        // …and the app has a working, empty store to carry on with.
        let context = ModelContext(opened.container)
        context.insert(WeightEntry(date: .now, kilograms: 80, source: .manual))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)
    }

    @Test("A weight entry remembers where it came from, and tolerates an unknown source")
    func weightSourceRoundTrips() throws {
        let context = try makeInMemoryContext()
        let seeded = WeightEntry(date: .now, kilograms: 80, source: .sample)
        context.insert(seeded)
        try context.save()

        #expect(seeded.source == .sample)

        // A store written by a future build could hold a source this one has
        // never heard of — including `appleHealth`, which a build before the
        // import was removed could have written. That must read as a manual
        // entry rather than crash or vanish.
        seeded.sourceRaw = "appleHealth"
        #expect(seeded.source == .manual)
        seeded.sourceRaw = "somethingNewer"
        #expect(seeded.source == .manual)
    }
}

/// Finds the test bundle, where `Fixtures/` is copied.
private final class FixtureBundle {}
