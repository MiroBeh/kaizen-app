import Foundation
import SwiftData

/// The persisted schema, versioned.
///
/// Every model the app stores is listed here exactly once, so the container, the
/// migration plan and the tests cannot drift apart. The version is what lets an
/// existing store on the phone be opened by a newer build instead of being
/// rejected — see `KaizenMigrationPlan`.
enum KaizenSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [PlanTargets.self, WeightEntry.self, CheckIn.self, ProgressPhoto.self]
    }
}

/// The second version: the training models, all of them new.
///
/// Not one of the four V1 models changes — no property added, renamed or
/// retyped, and no relationship into them — which is what keeps the stage
/// lightweight. A link from a `Session` to a `CheckIn` or a `WeightEntry` is
/// the thing that would have broken that, and nothing asked for one.
enum KaizenSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            PlanTargets.self, WeightEntry.self, CheckIn.self, ProgressPhoto.self,
            Exercise.self, Routine.self, RoutineExercise.self,
            Session.self, SessionExercise.self, SetEntry.self,
            CatalogSeedState.self,
        ]
    }
}

/// The version this build reads and writes.
typealias CurrentSchema = KaizenSchemaV2

/// How an older store on disk is brought up to `CurrentSchema`.
///
/// V1 to V2 adds seven models and changes none of the four already there, so it
/// is a single `.lightweight` stage. When a model changes, the store on the
/// device already holds real weigh-ins, check-ins and Sessions, so the change
/// has to be declared here rather than discovered as a launch failure:
///
/// - **Additive** changes — a new model, or a new property that is optional or
///   has a default — are handled by a `.lightweight` stage. Add
///   `KaizenSchemaV3`, list it in `schemas`, and append
///   `.lightweight(fromVersion: KaizenSchemaV2.self, toVersion: KaizenSchemaV3.self)`.
/// - **Anything else** — renaming or retyping a property, changing a
///   relationship — needs a `.custom` stage that copies the values across.
///
/// A lightweight stage cannot see two shapes of the same class at once, so a
/// custom stage also means keeping the old shape around: nest the old models
/// inside the version that had them, as
/// `enum KaizenSchemaV2 { @Model final class SetEntry ... }`, and let the
/// top-level types be the new shape.
///
/// Seeding the exercise catalog is deliberately *not* a stage here: it is
/// launch-time work keyed on `CatalogSeedState`, so a later release can raise
/// the catalog version and have the new entries arrive. In a migration stage the
/// catalog could only ever arrive once.
enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [KaizenSchemaV1.self, KaizenSchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: KaizenSchemaV1.self, toVersion: KaizenSchemaV2.self)]
    }
}
