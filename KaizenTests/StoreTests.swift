import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The promises this suite holds the app to are the ones that decide whether a
/// month of real weigh-ins and logged Sessions survives a reinstall — including
/// the reinstall that drops three models, which is what the MVP cut is to a
/// store that already exists.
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

        context.insert(WeightEntry(date: .now, kilograms: 81.2, source: .appleHealth, healthKitIdentifier: "abc"))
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
        // Eight, not eleven: `PlanTargets`, `CheckIn` and `ProgressPhoto` left
        // with the Plan tab and the camera.
        #expect(CurrentSchema.models.count == 8)
    }

    @Test("The current version and its migration stages are declared, not discovered")
    func migrationIsDeclared() {
        #expect(CurrentSchema.versionIdentifier == Schema.Version(3, 0, 0))
        // One stage per version step, so a change cannot quietly ship without
        // one: V1 → V2 adds the training models, V2 → V3 drops three.
        #expect(KaizenMigrationPlan.schemas.count == 3)
        #expect(KaizenMigrationPlan.stages.count == 2)
    }

    @Test("A store holding only the V1 models opens under V3, and the weigh-ins come back")
    func aV1ShapedStoreOpensUnderV3() throws {
        let url = try temporaryStoreURL()

        do {
            // The four V1 models and nothing else, written through a container
            // that has never heard of the training models.
            let container = try ModelContainer(
                for: Schema(KaizenSchemaV1.models, version: KaizenSchemaV1.versionIdentifier),
                migrationPlan: nil,
                configurations: ModelConfiguration(url: url)
            )
            let context = ModelContext(container)
            context.insert(WeightEntry(date: Fixture.date(daysAgo: 3), kilograms: 84.2, source: .manual))
            let checkIn = KaizenSchemaV1.CheckIn(date: Fixture.date(daysAgo: 3), weightKilograms: 84.2)
            context.insert(checkIn)
            context.insert(KaizenSchemaV1.PlanTargets(calories: 2100))
            try context.save()
        }

        let opened = ModelStore.open(at: url)
        #expect(opened.quarantine == nil, "both lightweight stages should have run, not rejected the store")
        let context = ModelContext(opened.container)

        // The weigh-in is what had to survive two stages, and it did.
        #expect(try context.fetch(FetchDescriptor<WeightEntry>()).first?.kilograms == 84.2)
        // The training tables are there and empty: V2 adds them, and seeding
        // the catalog is launch-time work rather than a stage.
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        // And the three dropped models are not in the schema any more, so there
        // is nothing left to fetch them with.
        #expect(!CurrentSchema.models.contains { "\($0)".contains("CheckIn") })
        #expect(!CurrentSchema.models.contains { "\($0)".contains("PlanTargets") })
        #expect(!CurrentSchema.models.contains { "\($0)".contains("ProgressPhoto") })
    }

    @Test("A store written by the shipped V1 build opens under V3 with its weigh-ins intact")
    func theShippedV1StoreMigrates() throws {
        let fixture = try #require(
            Fixture.v1StoreURL,
            "KaizenTests/Fixtures/v1.store is missing from the test bundle"
        )
        // Copied out of the bundle first: opening it migrates it in place, and
        // a fixture that migrates itself only proves anything once.
        let url = try temporaryStoreURL()
        try FileManager.default.copyItem(at: fixture, to: url)

        let opened = ModelStore.open(at: url)
        #expect(opened.quarantine == nil, "the real V1 store was rejected rather than migrated")
        let context = ModelContext(opened.container)

        // The weigh-ins that were in it when V1 wrote it. Its one check-in and
        // its plan targets are gone with their models — this is the test that
        // says so, and that the weights beside them were not taken too.
        let weights = try context.fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date)]))
        #expect(weights.count == 6)
        #expect(weights.last?.kilograms == 83.4)
        #expect(weights.first?.source == .appleHealth)

        // And the training tables arrive empty, ready for the catalog seed.
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)

        // It is a real store afterwards, not a read-only curiosity.
        let bench = Fixture.exercise(in: context)
        _ = Fixture.session(performed: [(bench, [(8, 80)])], in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 1)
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
        let imported = WeightEntry(date: .now, kilograms: 80, source: .appleHealth, healthKitIdentifier: "uuid")
        context.insert(imported)
        try context.save()

        #expect(imported.source == .appleHealth)
        #expect(imported.healthKitIdentifier == "uuid")

        // A store written by a future build could hold a source this one has
        // never heard of; that must not be read as a crash or as Apple Health.
        imported.sourceRaw = "somethingNewer"
        #expect(imported.source == .manual)
    }

    @Test("A store written by the shipped V2 build opens under V3, minus the three dropped models")
    func theShippedV2StoreMigrates() throws {
        let fixture = try #require(
            Fixture.v2StoreURL,
            "KaizenTests/Fixtures/v2.store is missing from the test bundle"
        )
        // Copied out of the bundle first: opening it migrates it in place, and
        // a fixture that migrates itself only proves anything once.
        let url = try temporaryStoreURL()
        try FileManager.default.copyItem(at: fixture, to: url)

        let opened = ModelStore.open(at: url)
        #expect(opened.quarantine == nil, "the real V2 store was rejected rather than migrated")
        let context = ModelContext(opened.container)

        // This is the migration that meets the phone this change actually
        // ships to: a four-tab store with check-ins, plan targets, weigh-ins
        // and a logged Session in it. The first two go; the rest must not.
        let weights = try context.fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date)]))
        #expect(weights.count == 6)
        #expect(weights.first?.kilograms == 83.4)
        #expect(weights.first?.source == .manual)
        #expect(weights.last?.source == .appleHealth)

        // The Session, which is the thing that cannot be re-derived from
        // anywhere — not from Health, not from a backup, not from the catalog.
        let sessions = try context.fetch(FetchDescriptor<Session>())
        #expect(sessions.count == 1)
        let session = try #require(sessions.first)
        #expect(session.isFinished)
        #expect(session.routine?.name == "Push Day")
        let node = try #require(session.orderedExercises.first)
        #expect(node.exerciseName == "Barbell Bench Press")
        #expect(node.prescribedSets == 3)
        #expect(node.orderedSets.map(\.summary) == ["80 × 8", "80 × 8", "80 × 6"])

        // The Routine it was logged against, with its prescription.
        let routines = try context.fetch(FetchDescriptor<Routine>())
        #expect(routines.count == 1)
        #expect(routines.first?.orderedExercises.first?.prescribedSets == 3)

        // It is a real store afterwards, not a read-only curiosity.
        context.insert(WeightEntry(date: .now, kilograms: 82.0, source: .manual))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 7)
    }
}
