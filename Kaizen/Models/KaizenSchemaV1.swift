import Foundation
import SwiftData

/// The first schema — and the only place three of its four models still exist.
///
/// `PlanTargets`, `CheckIn` and `ProgressPhoto` are gone from the app: the MVP
/// cut dropped the Plan tab and photo check-ins, and `KaizenSchemaV3` no longer
/// stores them. They stay declared here, nested, for one reason: a phone that
/// has not been updated since V1 or V2 holds a store whose tables they describe,
/// and SwiftData cannot migrate a shape it has never been told about. Delete
/// them and that store stops opening — which, by `ModelStore`'s design, means
/// quarantining somebody's real weigh-ins rather than reading them.
///
/// Nesting is what keeps the entity names (`CheckIn`, not
/// `KaizenSchemaV1.CheckIn`) matching the tables on disk, and it is the pattern
/// `KaizenSchema.swift` prescribes for a shape that has been superseded. Nothing
/// outside the migration plan may reference these: they have no screens, no
/// helpers and no tests beyond the migration's own.
enum KaizenSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [PlanTargets.self, WeightEntry.self, CheckIn.self, ProgressPhoto.self]
    }

    /// The planned values for a normal week. Dropped in V3: nothing was ever
    /// logged against them, so the tab was a form feeding a readout of itself.
    @Model
    final class PlanTargets {
        var calories: Int
        var proteinGrams: Int
        var fatGrams: Int
        var carbsGrams: Int
        var stepsPerDay: Int
        var cardioSessionsPerWeek: Int
        var cardioMinutesPerSession: Int
        var updatedAt: Date

        init(
            calories: Int = 2450,
            proteinGrams: Int = 180,
            fatGrams: Int = 70,
            carbsGrams: Int = 275,
            stepsPerDay: Int = 10_000,
            cardioSessionsPerWeek: Int = 3,
            cardioMinutesPerSession: Int = 30,
            updatedAt: Date = .now
        ) {
            self.calories = calories
            self.proteinGrams = proteinGrams
            self.fatGrams = fatGrams
            self.carbsGrams = carbsGrams
            self.stepsPerDay = stepsPerDay
            self.cardioSessionsPerWeek = cardioSessionsPerWeek
            self.cardioMinutesPerSession = cardioMinutesPerSession
            self.updatedAt = updatedAt
        }
    }

    /// A dated record of body progress: photos in fixed poses, and the body
    /// weight at the time. Dropped in V3 along with the camera.
    @Model
    final class CheckIn {
        var date: Date
        var weightKilograms: Double?
        var note: String?

        @Relationship(deleteRule: .cascade, inverse: \ProgressPhoto.checkIn)
        var photos: [ProgressPhoto]

        init(
            date: Date = .now,
            weightKilograms: Double? = nil,
            note: String? = nil,
            photos: [ProgressPhoto] = []
        ) {
            self.date = date
            self.weightKilograms = weightKilograms
            self.note = note
            self.photos = photos
        }
    }

    /// A photo in the app's own sandbox. The files themselves are not the
    /// store's business and are left where they are; see the V3 note in
    /// `KaizenMigrationPlan`.
    @Model
    final class ProgressPhoto {
        var poseRaw: String
        var fileName: String
        var checkIn: CheckIn?

        init(poseRaw: String, fileName: String) {
            self.poseRaw = poseRaw
            self.fileName = fileName
        }
    }
}
