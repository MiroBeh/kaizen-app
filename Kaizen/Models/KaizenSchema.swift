import Foundation
import SwiftData

/// The persisted schema, versioned.
///
/// Every model the app stores is listed here exactly once, so the container, the
/// migration plan and the tests cannot drift apart. The version is what will let
/// an existing store on a phone be opened by a newer build instead of being
/// rejected — see `KaizenMigrationPlan`.
///
/// **V2 is V1 plus `SessionExercise.note`** (#57). 0.3.0 went to TestFlight
/// writing V1, so V1 stores are on real phones. They are carried up by
/// SwiftData's automatic lightweight migration, not a declared stage: a stage
/// needs V1's shape as nested `@Model` classes named `Session`,
/// `SessionExercise` and `SetEntry`, and with those in the process every
/// relationship write on the real models traps. `Fixtures/V1.store`, written by
/// the 0.3.0 code, is what proves the upgrade — see
/// `StoreTests.aV1StoreOpensUnderTheCurrentVersion`. `StoreTests.storedShapeIsPinned`
/// holds V2's shape fixed, because the version number alone cannot see a model
/// change.
enum KaizenSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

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
typealias CurrentSchema = KaizenSchemaV2

/// How an older store on disk is brought up to `CurrentSchema`.
///
/// No stages: V1 to V2 is inferred (see `KaizenSchemaV2`). **A store on a
/// phone already holds the only copy of its owner's weigh-ins and logged
/// Sessions** — there is no backend and no iCloud — so a model change has to
/// be planned and proven against a real old store rather than discovered as a
/// launch failure, which quarantines the store and starts the app empty:
///
/// - **Additive** changes — a new model, or a new property that is optional or
///   has a default — are inferred by SwiftData's automatic lightweight
///   migration. Raise the version and add a fixture store the old build wrote,
///   as V2 did; a test opening that file is the proof.
/// - **Removing** a model is lightweight too: no row that survives has to be
///   rewritten.
/// - **Anything else** — renaming or retyping a property, changing a
///   relationship — needs a `.custom` stage that copies the values across.
///
/// A custom stage needs the old shape too, and nesting old models beside
/// same-named current ones is what crashed V2's attempt; the next one will have
/// to nest every model in every version, as Apple's samples do.
///
/// Either way, update the pinned shape in `StoreTests` in the same change.
///
/// Seeding the exercise catalog is deliberately *not* a stage here: it is
/// launch-time work keyed on `CatalogSeedState`, so a later release can raise
/// the catalog version and have the new entries arrive. In a migration stage the
/// catalog could only ever arrive once.
enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [KaizenSchemaV2.self] }
    static var stages: [MigrationStage] { [] }
}
