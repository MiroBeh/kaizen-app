import Foundation
import SwiftData

/// How far the bundled exercise catalog has been seeded into *this* store.
///
/// In the store rather than in `UserDefaults`, and that is load-bearing: when
/// the store cannot be read, `ModelStore` moves it aside and opens a fresh empty
/// one, without touching `Library/Preferences`. With the version in
/// `UserDefaults` the fresh store would hold no Exercises while the flag still
/// claimed the catalog was seeded, and the app would come up with an empty
/// picker and no way back short of deleting the app. The state has to travel
/// with the store it describes.
@Model
final class CatalogSeedState {
    var seededCatalogVersion: Int

    init(seededCatalogVersion: Int = 0) {
        self.seededCatalogVersion = seededCatalogVersion
    }

    /// Fetches the stored seed state, creating it at version `0` on first
    /// access. The one single-row model left in the store.
    static func current(in context: ModelContext) -> CatalogSeedState {
        let descriptor = FetchDescriptor<CatalogSeedState>()
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let fresh = CatalogSeedState()
        context.insert(fresh)
        return fresh
    }
}
