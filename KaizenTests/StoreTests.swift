import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The promises this suite holds the app to are the ones that decide whether a
/// month of real weigh-ins and photos survives a reinstall.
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

        let checkIn = CheckIn(date: .now, weightKilograms: 81.2, note: "week 4")
        context.insert(checkIn)
        context.insert(WeightEntry(date: .now, kilograms: 81.2, source: .appleHealth, healthKitIdentifier: "abc"))
        _ = PlanTargets.current(in: context)
        let photo = ProgressPhoto(pose: .front, fileName: "front.jpg")
        context.insert(photo)
        photo.checkIn = checkIn
        try context.save()

        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, Prescription(sets: 3, reps: 8, weightKilograms: 80))],
            in: context
        )
        _ = Fixture.session(routine: routine, performed: [(bench, [(8, 80)])], in: context)
        _ = CatalogSeedState.current(in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<CheckIn>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ProgressPhoto>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PlanTargets>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<RoutineExercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<CatalogSeedState>()) == 1)
        #expect(CurrentSchema.models.count == 11)
    }

    @Test("The current version and its migration stages are declared, not discovered")
    func migrationIsDeclared() {
        #expect(CurrentSchema.versionIdentifier == Schema.Version(2, 0, 0))
        // One stage per version step, so a second change cannot quietly ship
        // without one: V1 → V2 is one.
        #expect(KaizenMigrationPlan.schemas.count == 2)
        #expect(KaizenMigrationPlan.stages.count == 1)
    }

    @Test("A store holding only the V1 models opens under V2 and still reads them back")
    func aV1ShapedStoreOpensUnderV2() throws {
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
            let checkIn = CheckIn(date: Fixture.date(daysAgo: 3), weightKilograms: 84.2)
            context.insert(checkIn)
            PlanTargets.current(in: context).calories = 2100
            try context.save()
        }

        let opened = ModelStore.open(at: url)
        #expect(opened.quarantine == nil, "the lightweight stage should have migrated the store, not rejected it")
        let context = ModelContext(opened.container)

        #expect(try context.fetch(FetchDescriptor<WeightEntry>()).first?.kilograms == 84.2)
        #expect(try context.fetchCount(FetchDescriptor<CheckIn>()) == 1)
        #expect(PlanTargets.current(in: context).calories == 2100)
        // The training tables are there and empty: the migration adds them, and
        // seeding the catalog is launch-time work rather than a stage.
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
    }

    @Test("A store written by the shipped V1 build opens under V2 with its data intact")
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

        // What was in it when V1 wrote it.
        let weights = try context.fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date)]))
        #expect(weights.count == 6)
        #expect(weights.last?.kilograms == 83.4)
        #expect(weights.first?.source == .appleHealth)
        let checkIns = try context.fetch(FetchDescriptor<CheckIn>())
        #expect(checkIns.count == 1)
        #expect(checkIns.first?.note == "week 4")
        #expect(checkIns.first?.capturedPoses == Pose.allCases)
        #expect(PlanTargets.current(in: context).calories == 2310)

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

    @Test("A Prescription survives a store reopen, including the nils inside it")
    func prescriptionRoundTripsAcrossALaunch() throws {
        let url = try temporaryStoreURL()

        do {
            let context = ModelContext(ModelStore.open(at: url).container)
            let bench = Fixture.exercise(in: context)
            let pullUp = Fixture.exercise("Pull-Up", group: .back, catalogID: "pull-up", in: context)
            _ = Fixture.routine(
                exercises: [
                    (bench, Prescription(sets: 3, reps: 8, weightKilograms: 80)),
                    (pullUp, Prescription(sets: 3, reps: 8)),
                    (bench, nil),
                ],
                in: context
            )
            try context.save()
        }

        let context = ModelContext(ModelStore.open(at: url).container)
        let routine = try #require(try context.fetch(FetchDescriptor<Routine>()).first)
        let rows = routine.orderedExercises

        #expect(rows[0].prescription == Prescription(sets: 3, reps: 8, weightKilograms: 80))
        // A nil weight inside a stored Prescription stays nil rather than
        // coming back as a zero, which is what makes `BW` expressible.
        #expect(rows[1].prescription?.weightKilograms == nil)
        #expect(rows[1].prescription?.reps == 8)
        // And no Prescription at all stays no Prescription — the marker for
        // "no plan, no ghost".
        #expect(rows[2].prescription == nil)
    }

    @Test("Hiding an exercise changes no Routine and no Session")
    func hidingAnExerciseMovesNoRow() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let routine = Fixture.routine(
            exercises: [(bench, Prescription(sets: 3, reps: 8, weightKilograms: 80))],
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
            let plan = PlanTargets.current(in: context)
            plan.calories = 2222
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
        #expect(PlanTargets.current(in: context).calories == 2222)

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

    @Test("Deleting a check-in deletes its photos")
    func deletingACheckInCascades() throws {
        let context = try makeInMemoryContext()
        let checkIn = CheckIn(date: .now)
        context.insert(checkIn)
        for pose in Pose.allCases {
            let photo = ProgressPhoto(pose: pose, fileName: "\(pose.rawValue).jpg")
            context.insert(photo)
            photo.checkIn = checkIn
        }
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ProgressPhoto>()) == 3)

        context.delete(checkIn)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<ProgressPhoto>()) == 0)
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

    @Test("Poses are reported in a fixed order, whatever order the photos arrived in")
    func capturedPosesAreCanonical() throws {
        let context = try makeInMemoryContext()
        let checkIn = CheckIn(date: .now)
        context.insert(checkIn)
        for pose in [Pose.back, .front] {
            let photo = ProgressPhoto(pose: pose, fileName: "\(pose.rawValue).jpg")
            context.insert(photo)
            photo.checkIn = checkIn
        }
        try context.save()

        #expect(checkIn.capturedPoses == [.front, .back])
        #expect(checkIn.photo(for: .side) == nil)
        #expect(checkIn.photo(for: .front)?.fileName == "front.jpg")
    }
}
