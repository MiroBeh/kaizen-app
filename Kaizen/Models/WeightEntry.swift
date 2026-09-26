import Foundation
import SwiftData

/// A single body-weight measurement, either imported from Apple Health or
/// entered by hand.
@Model
final class WeightEntry {
    var date: Date
    var kilograms: Double
    /// Raw value of `WeightSource`; stored as a string so the schema stays
    /// stable if cases are added.
    var sourceRaw: String
    /// `HKSample.uuid` for imported samples, used to avoid duplicates on
    /// re-sync. `nil` for manual entries.
    var healthKitIdentifier: String?

    init(
        date: Date,
        kilograms: Double,
        source: WeightSource = .manual,
        healthKitIdentifier: String? = nil
    ) {
        self.date = date
        self.kilograms = kilograms
        self.sourceRaw = source.rawValue
        self.healthKitIdentifier = healthKitIdentifier
    }

    var source: WeightSource {
        WeightSource(rawValue: sourceRaw) ?? .manual
    }
}

enum WeightSource: String {
    case appleHealth
    case manual
    /// Seeded on first launch so the prototype has something to show.
    case sample

    var label: String {
        switch self {
        case .appleHealth: "APPLE HEALTH"
        case .manual: "MANUAL"
        case .sample: "SAMPLE"
        }
    }
}
