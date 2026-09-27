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

        #expect(try context.fetchCount(FetchDescriptor<CheckIn>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<WeightEntry>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ProgressPhoto>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PlanTargets>()) == 1)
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
