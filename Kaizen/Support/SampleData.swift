import Foundation
import SwiftData

/// Seeds a plausible history on first launch so the prototype has something to
/// show before Apple Health is linked.
///
/// The shape mirrors the design mock: a slow cut from ~86 kg down to ~82 kg with
/// realistic daily noise, and four check-ins roughly a month apart.
@MainActor
enum SampleData {

    /// Inserts sample content if the store is empty. Safe to call on every launch.
    static func seedIfNeeded(in context: ModelContext) {
        let existingWeights = (try? context.fetchCount(FetchDescriptor<WeightEntry>())) ?? 0
        guard existingWeights == 0 else { return }

        seedWeights(in: context)
        seedCheckIns(in: context)
        _ = PlanTargets.current(in: context)
        try? context.save()
    }

    /// Removes everything and re-seeds. Wired to the debug reset action.
    static func reset(in context: ModelContext) {
        for photo in (try? context.fetch(FetchDescriptor<ProgressPhoto>())) ?? [] {
            PhotoStore.shared.delete(fileName: photo.fileName)
        }
        try? context.delete(model: ProgressPhoto.self)
        try? context.delete(model: CheckIn.self)
        try? context.delete(model: WeightEntry.self)
        try? context.delete(model: PlanTargets.self)
        try? context.save()

        seedWeights(in: context)
        seedCheckIns(in: context)
        _ = PlanTargets.current(in: context)
        try? context.save()
    }

    // MARK: - Weights

    private static func seedWeights(in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        for daysAgo in stride(from: historyDays, through: 0, by: -1) {
            // Roughly five weigh-ins a week, skipping a predictable couple of days.
            guard daysAgo % 7 != 3, daysAgo % 11 != 5 else { continue }
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }

            // Weigh-ins happen in the morning.
            let stamped = calendar.date(bySettingHour: 7, minute: 20, second: 0, of: date) ?? date
            context.insert(
                WeightEntry(
                    date: stamped,
                    kilograms: weight(daysAgo: daysAgo, withNoise: true),
                    source: .sample
                )
            )
        }
    }

    // MARK: - The demo weight curve

    private static let historyDays = 120
    /// Where the curve ends up today.
    private static let currentWeight = 82.4
    /// A steady cut of roughly 1.25 kg a month.
    private static let dailyDrift = 0.042

    /// One shared curve, so the sparkline, the trend deltas and the weights
    /// shown next to each check-in photo all tell the same story.
    ///
    /// - Parameter withNoise: adds deterministic day-to-day water-weight swing.
    ///   Check-ins read off the smooth curve instead, since they stand in for a
    ///   number the user would have recorded deliberately.
    private static func weight(daysAgo: Int, withNoise: Bool) -> Double {
        let trend = currentWeight + dailyDrift * Double(daysAgo)
        guard withNoise else { return (trend * 10).rounded() / 10 }

        // Two out-of-phase sine waves stand in for water weight: the series
        // wobbles like a real one without changing between launches.
        let elapsed = Double(historyDays - daysAgo)
        let noise = sin(elapsed * 0.9) * 0.35 + sin(elapsed * 0.31) * 0.28
        return ((trend + noise) * 10).rounded() / 10
    }

    // MARK: - Check-ins

    private static func seedCheckIns(in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        // Matches the mock: four check-ins, the two outer ones fully posed.
        let plan: [(daysAgo: Int, poses: [Pose])] = [
            (91, [.front, .side, .back]),
            (58, [.front, .side]),
            (28, [.front, .side, .back]),
            (2,  [.front, .side, .back]),
        ]

        for entry in plan {
            guard let date = calendar.date(byAdding: .day, value: -entry.daysAgo, to: today) else { continue }
            let checkIn = CheckIn(
                date: date,
                weightKilograms: weight(daysAgo: entry.daysAgo, withNoise: false)
            )
            context.insert(checkIn)

            for pose in entry.poses {
                guard
                    let image = PlaceholderPhoto.make(),
                    let fileName = PhotoStore.shared.save(image)
                else { continue }
                let photo = ProgressPhoto(pose: pose, fileName: fileName)
                context.insert(photo)
                photo.checkIn = checkIn
            }
        }
    }
}
