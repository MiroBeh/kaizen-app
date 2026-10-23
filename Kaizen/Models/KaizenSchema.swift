import Foundation
import SwiftData

/// The persisted schema, versioned.
///
/// Every model the app stores is listed here exactly once, so the container, the
/// migration plan and the tests cannot drift apart. The version is what will let
/// an existing store on a phone be opened by a newer build instead of being
/// rejected — see `KaizenMigrationPlan`.
///
/// **There is one version, and nothing to migrate from.** The app has not
/// shipped: no phone holds a Kaizen store, so there is no older shape in the
/// world for a stage to read. Earlier branches carried three versions and two
/// lightweight stages, built around check-ins and plan targets that the MVP cut
/// removed before any of it ever ran against real data. Keeping that would have
/// meant maintaining the shapes of models nobody has, to migrate stores nobody
/// has written.
///
/// The versioning machinery stays, because the first release is what makes it
/// load-bearing and a schema is far harder to add a version to after the fact
/// than before.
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
/// Empty, and it stays empty until the day the app ships. **From the first
/// release onwards, a store on somebody's phone holds the only copy of their
/// weigh-ins and their logged Sessions** — there is no backend and no iCloud —
/// so from then on a model change has to be declared here rather than
/// discovered as a launch failure:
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
/// Until the app ships, a model change needs none of this. A simulator store
/// that no longer opens is `make sim RESET=1`, and that is the whole cost.
///
/// Seeding the exercise catalog is deliberately *not* a stage here: it is
/// launch-time work keyed on `CatalogSeedState`, so a later release can raise
/// the catalog version and have the new entries arrive. In a migration stage the
/// catalog could only ever arrive once.
enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [KaizenSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
