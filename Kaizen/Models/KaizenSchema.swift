import Foundation
import SwiftData

/// The persisted schema, versioned.
///
/// Every model the app stores is listed here exactly once, so the container, the
/// migration plan and the tests cannot drift apart. The version is what will let
/// an existing store on a phone be opened by a newer build instead of being
/// rejected — see `KaizenMigrationPlan`.
///
/// **There is one version, and nothing to migrate from yet.** Earlier branches
/// carried three versions and two lightweight stages, built around check-ins
/// and plan targets that the MVP cut removed before any of it ever ran against
/// real data.
///
/// **V1 is frozen.** The app is not in the App Store, but it runs on the
/// owner's iPhone with real weigh-ins and Sessions (`scripts/device.sh`), and
/// that store was written in this shape. `StoreTests.storedShapeIsPinned` holds
/// the shape fixed, because the version number alone cannot see a model change.
enum KaizenSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            WeightEntry.self,
            Exercise.self, Routine.self, RoutineExercise.self,
            Session.self, SessionExercise.self, SetEntry.self,
            CatalogSeedState.self,
        ]
    }
}

/// The version this build reads and writes.
typealias CurrentSchema = KaizenSchemaV1

/// How an older store on disk is brought up to `CurrentSchema`.
///
/// Empty until the first model change. **A store on a phone already holds the
/// only copy of its owner's weigh-ins and logged Sessions** — there is no
/// backend and no iCloud — so a model change has to be declared here rather
/// than discovered as a launch failure, which quarantines the store and starts
/// the app empty:
///
/// - **Additive** changes — a new model, or a new property that is optional or
///   has a default — are handled by a `.lightweight` stage. Add
///   `KaizenSchemaV2`, list it in `schemas`, and append
///   `.lightweight(fromVersion: KaizenSchemaV1.self, toVersion: KaizenSchemaV2.self)`.
/// - **Removing** a model is lightweight too: no row that survives has to be
///   rewritten.
/// - **Anything else** — renaming or retyping a property, changing a
///   relationship — needs a `.custom` stage that copies the values across.
///
/// A lightweight stage cannot see two shapes of the same class at once, so a
/// custom stage also means keeping the old shape around: nest the old models
/// inside the version that had them, as
/// `enum KaizenSchemaV1 { @Model final class SetEntry ... }`, and let the
/// top-level types be the new shape.
///
/// Either way, update the pinned shape in `StoreTests` in the same change.
///
/// Seeding the exercise catalog is deliberately *not* a stage here: it is
/// launch-time work keyed on `CatalogSeedState`, so a later release can raise
/// the catalog version and have the new entries arrive. In a migration stage the
/// catalog could only ever arrive once.
enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [KaizenSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
