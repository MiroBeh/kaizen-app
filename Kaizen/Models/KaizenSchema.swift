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

/// The version this build reads and writes.
typealias CurrentSchema = KaizenSchemaV1

/// How an older store on disk is brought up to `CurrentSchema`.
///
/// There is one version so far, so there is nothing to migrate yet. When a model
/// changes, the store on the device already holds real weigh-ins and check-ins,
/// so the change has to be declared here rather than discovered as a launch
/// failure:
///
/// - **Additive** changes — a new model, or a new property that is optional or
///   has a default — are handled by a `.lightweight` stage. Add
///   `KaizenSchemaV2`, list it in `schemas`, and append
///   `.lightweight(fromVersion: KaizenSchemaV1.self, toVersion: KaizenSchemaV2.self)`.
/// - **Anything else** — renaming or retyping a property, changing a
///   relationship — needs a `.custom` stage that copies the values across.
///
/// A lightweight stage cannot see two shapes of the same class at once, so a
/// custom stage also means keeping the old shape around: nest the old models
/// inside `KaizenSchemaV1` as `enum KaizenSchemaV1 { @Model final class WeightEntry ... }`
/// and let the top-level types be the new shape.
enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [KaizenSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
