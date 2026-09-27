import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// Demo content is convenient in the simulator and actively harmful on the
/// phone, where it would be mixed into real weigh-ins. These tests pin down both
/// halves of that.
@MainActor
@Suite("Seeding", .serialized)
struct SeedingTests {

    /// Seeding writes real JPEGs through `PhotoStore`; a test that leaves them
    /// behind slowly fills the simulator's container.
    private func removeSeededPhotos(in context: ModelContext) throws {
        for photo in try context.fetch(FetchDescriptor<ProgressPhoto>()) {
            PhotoStore.shared.delete(fileName: photo.fileName)
        }
    }

    @Test("Seeding an empty store gives a history and four check-ins")
    func seedsAnEmptyStore() throws {
        let context = try makeInMemoryContext()

        SampleData.seedIfNeeded(in: context)
        defer { try? removeSeededPhotos(in: context) }

        // Roughly five weigh-ins a week across 120 days: the seeder skips a
        // couple of days a week on purpose, so this is a band rather than a
        // count — it should fail if the history stops being ~4 months long.
        let weights = try context.fetch(FetchDescriptor<WeightEntry>())
        #expect((80...100).contains(weights.count), "got \(weights.count) weigh-ins")
        #expect(weights.allSatisfy { $0.source == .sample })
        #expect(try context.fetchCount(FetchDescriptor<CheckIn>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<PlanTargets>()) == 1)

        // Every check-in carries the weight from the same curve, so the number
        // beside a photo agrees with the sparkline.
        let checkIns = try context.fetch(FetchDescriptor<CheckIn>())
        #expect(checkIns.allSatisfy { ($0.weightKilograms ?? 0) > 80 })
        #expect(checkIns.allSatisfy { !$0.photos.isEmpty })
    }

    @Test("Seeding never touches a store that already has data")
    func seedingIsIdempotent() throws {
        let context = try makeInMemoryContext()
        context.insert(WeightEntry(date: .now, kilograms: 84.3, source: .appleHealth))
        try context.save()

        SampleData.seedIfNeeded(in: context)
        SampleData.seedIfNeeded(in: context)

        let weights = try context.fetch(FetchDescriptor<WeightEntry>())
        #expect(weights.count == 1)
        #expect(weights.first?.source == .appleHealth)
        #expect(try context.fetchCount(FetchDescriptor<CheckIn>()) == 0)
    }

    @Test("The seeded curve is the one the trend maths reads")
    func seededHistoryProducesALosingTrend() throws {
        let context = try makeInMemoryContext()
        SampleData.seedIfNeeded(in: context)
        defer { try? removeSeededPhotos(in: context) }

        let trend = WeightTrend(entries: try context.fetch(FetchDescriptor<WeightEntry>()))

        let lastWeek = try #require(trend.lastWeek)
        let lastMonth = try #require(trend.lastMonth)
        // A cut of roughly 1.25 kg a month, so both deltas are losses.
        #expect(lastWeek < 0)
        #expect(lastMonth < lastWeek)
        #expect(trend.series.count == 30)
    }

    @Test("Nothing destructive happens without an explicit launch argument")
    func defaultsAreSafe() {
        // The arguments this test process was launched with contain none of the
        // switches, which is exactly the case a release build on a phone is in.
        #expect(!LaunchOptions.shouldResetData)
        #expect(!LaunchOptions.shouldOpenCompare)
        #expect(!LaunchOptions.shouldOpenEditor)
        #expect(LaunchOptions.startTab == nil)
    }

    @Test("Demo content is a simulator convenience, not a device default")
    func seedingFollowsTheEnvironment() {
        #expect(LaunchOptions.shouldSeedSampleData == LaunchOptions.isSimulator)
    }
}
