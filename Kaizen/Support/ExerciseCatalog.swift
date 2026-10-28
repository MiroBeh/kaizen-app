import Foundation
import SwiftData

/// Seeds the bundled exercise catalog into the store.
///
/// This is the app's own content, not demo content: it runs on a real device as
/// well as in the simulator, which is what separates it from `SampleData`. It is
/// also launch-time work rather than a migration stage, so raising
/// `catalogVersion` in a later release is how new entries arrive — in a stage
/// the catalog could only ever land once.
///
/// Called from `RootView.bootstrap()` on every launch, and idempotent, so a
/// relaunch cannot double-seed.
@MainActor
enum ExerciseCatalog {

    /// The bundled file, decoded.
    struct Bundled: Decodable {
        var catalogVersion: Int
        var exercises: [Entry]
    }

    struct Entry: Decodable {
        /// A Kaizen-minted slug, stable forever: the join key for re-seeding.
        var id: String
        var name: String
        /// One of the six `MuscleGroup` raw values.
        var muscleGroup: String
    }

    static let resourceName = "exercise-catalog"

    /// Where the bundled file is. `Bundle(for:)` rather than `.main` so it
    /// resolves the same way under the test host as it does in the app.
    static var bundledURL: URL? { bundledJSONURL(resourceName) }

    /// A bundled JSON resource, resolved the way `bundledURL` is.
    static func bundledJSONURL(_ name: String) -> URL? {
        Foundation.Bundle(for: CatalogBundleToken.self)
            .url(forResource: name, withExtension: "json")
            ?? Foundation.Bundle.main.url(forResource: name, withExtension: "json")
    }

    static func bundled() throws -> Bundled {
        guard let url = bundledURL else { throw CatalogError.notBundled }
        return try JSONDecoder().decode(Bundled.self, from: try Data(contentsOf: url))
    }

    enum CatalogError: Error { case notBundled }

    /// Every Exercise in the store by slug, **hidden ones included**, so a
    /// reference by slug lands on the user's row — renamed or not.
    static func exercisesBySlug(in context: ModelContext) -> [String: Exercise] {
        Dictionary(
            ((try? context.fetch(FetchDescriptor<Exercise>())) ?? [])
                .compactMap { exercise in exercise.catalogID.map { ($0, exercise) } },
            uniquingKeysWith: { first, _ in first }
        )
    }

    /// Inserts the entries this store has never seen, and nothing else.
    ///
    /// The steps are in this order for a reason:
    ///
    /// 1. Read the seed state, creating it at version `0` on first access.
    /// 2. Stop when the bundled version has already been seeded.
    /// 3. Collect the `catalogID`s already present **including hidden rows** —
    ///    that is what makes a hidden row block its own reinsertion, so a
    ///    catalog bump can never resurrect something the user hid.
    /// 4. Insert only the ids that are absent.
    /// 5. Record the version.
    ///
    /// An already-seeded row's `name` and `muscleGroup` are **never rewritten**:
    /// the user may have renamed it, and a bump adds — it does not reconcile.
    /// Correcting a shipped entry is an explicit migration, not this.
    static func seedIfNeeded(in context: ModelContext, catalog: Bundled? = nil) {
        guard let catalog = catalog ?? (try? bundled()) else { return }

        let state = CatalogSeedState.current(in: context)
        guard catalog.catalogVersion > state.seededCatalogVersion else { return }

        let existing = ((try? context.fetch(FetchDescriptor<Exercise>())) ?? [])
            .compactMap(\.catalogID)
        var seeded = Set(existing)

        for entry in catalog.exercises {
            // A duplicate id in the bundled file is a build-time mistake, and
            // `CatalogTests` is what catches it — this is only here so the
            // seeder cannot be the thing that silently picks one of the two.
            guard !seeded.contains(entry.id) else { continue }
            guard let group = MuscleGroup(rawValue: entry.muscleGroup) else { continue }
            seeded.insert(entry.id)
            context.insert(Exercise(name: entry.name, muscleGroup: group, catalogID: entry.id))
        }

        state.seededCatalogVersion = catalog.catalogVersion
        try? context.save()
    }
}

/// Resolves the bundle the app's code was loaded from.
private final class CatalogBundleToken {}
