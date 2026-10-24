import Foundation
import SwiftData

/// A single body-weight measurement, typed in by hand.
///
/// By hand is the only way in. An earlier build read `bodyMass` from Apple
/// Health and this model carried the two fields that took — a `.appleHealth`
/// source and the `HKSample.uuid` that de-duplicated a re-sync. Both are gone
/// with the import: a weigh-in the user did not type is a number the app made
/// up on their behalf, and an import path is a whole permission flow,
/// entitlement and failure mode in service of saving them four taps a morning.
@Model
final class WeightEntry {
    var date: Date
    var kilograms: Double
    /// Raw value of `WeightSource`; stored as a string so the schema stays
    /// stable if cases are added.
    var sourceRaw: String

    init(
        date: Date,
        kilograms: Double,
        source: WeightSource = .manual
    ) {
        self.date = date
        self.kilograms = kilograms
        self.sourceRaw = source.rawValue
    }

    var source: WeightSource {
        WeightSource(rawValue: sourceRaw) ?? .manual
    }
}

extension [WeightEntry] {
    /// Whether any weigh-in falls on the same calendar day as `day`.
    func hasEntry(on day: Date, calendar: Calendar = .current) -> Bool {
        contains { calendar.isDate($0.date, inSameDayAs: day) }
    }
}

/// Where a weigh-in came from. Two cases, and one of them never reaches a real
/// device: the distinction exists so the simulator's fabricated history can be
/// told apart from something a person actually stood on a scale for.
enum WeightSource: String {
    case manual
    /// Seeded in the simulator so the screens have something to show.
    case sample
}
