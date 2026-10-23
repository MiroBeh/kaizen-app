import Foundation
import SwiftData

/// The persisted schema, versioned.
///
/// Every model the app stores is listed here exactly once, so the container, the
/// migration plan and the tests cannot drift apart. The version is what lets an
/// existing store on the phone be opened by a newer build instead of being
/// rejected — see `KaizenMigrationPlan`.
///
/// `KaizenSchemaV1` lives in its own file, because three of its four models
/// survive only inside it.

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
            KaizenSchemaV1.PlanTargets.self, WeightEntry.self,
            KaizenSchemaV1.CheckIn.self, KaizenSchemaV1.ProgressPhoto.self,
            Exercise.self, Routine.self, RoutineExercise.self,
            Session.self, SessionExercise.self, SetEntry.self,
            CatalogSeedState.self,
        ]
    }
}

/// The third version: the MVP cut. Three models **leave**.
///
/// `PlanTargets`, `CheckIn` and `ProgressPhoto` are no longer stored, because
/// the app no longer has a Plan tab or photo check-ins. Nothing is added, and
/// nothing that stays changes shape — `WeightEntry` and all seven training
/// models are byte-for-byte what V2 declared.
///
/// Dropping an entity is additive in the only sense that matters to SwiftData:
/// no row that survives has to be rewritten, so the stage is `.lightweight`
/// like the one before it. `StoreTests.theShippedV2StoreMigrates` is what
/// proves that against a store a V2 build actually wrote, rather than against
/// this build's own idea of V2.
enum KaizenSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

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
typealias CurrentSchema = KaizenSchemaV3

/// How an older store on disk is brought up to `CurrentSchema`.
///
/// Two stages, both lightweight: V1→V2 adds the seven training models and
/// changes none of the four already there; V2→V3 drops three and changes none
/// of the eight that remain. When a model changes, the store on the device
/// already holds real weigh-ins and Sessions, so the change has to be declared
/// here rather than discovered as a launch failure:
///
/// - **Additive** changes — a new model, or a new property that is optional or
///   has a default — are handled by a `.lightweight` stage. Add
///   `KaizenSchemaV4`, list it in `schemas`, and append
///   `.lightweight(fromVersion: KaizenSchemaV3.self, toVersion: KaizenSchemaV4.self)`.
/// - **Anything else** — renaming or retyping a property, changing a
///   relationship — needs a `.custom` stage that copies the values across.
///
/// A lightweight stage cannot see two shapes of the same class at once, so a
/// custom stage also means keeping the old shape around: nest the old models
/// inside the version that had them, as
/// `enum KaizenSchemaV3 { @Model final class SetEntry ... }`, and let the
/// top-level types be the new shape. `KaizenSchemaV1` is the worked example —
/// it carries the three models V3 dropped.
///
/// **The check-in photos are not deleted by this.** They were never in the
/// store, only their file names were, and V3 drops the rows that held them. The
/// JPEGs stay in `Application Support/Photos/` until someone removes them by
/// hand, which is the conservative half of a one-way cut: a store migration
/// that deleted a user's photographs would have no way back.
///
/// Seeding the exercise catalog is deliberately *not* a stage here: it is
/// launch-time work keyed on `CatalogSeedState`, so a later release can raise
/// the catalog version and have the new entries arrive. In a migration stage the
/// catalog could only ever arrive once.
enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [KaizenSchemaV1.self, KaizenSchemaV2.self, KaizenSchemaV3.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: KaizenSchemaV1.self, toVersion: KaizenSchemaV2.self),
            .lightweight(fromVersion: KaizenSchemaV2.self, toVersion: KaizenSchemaV3.self),
        ]
    }
}
