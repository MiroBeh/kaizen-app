import Foundation
import SwiftData

/// Opens the app's SwiftData store, and survives a store it cannot read.
///
/// The store on the phone holds the only copy of the weigh-ins and the logged
/// Sessions: there is no backend and no iCloud sync. So the one thing
/// this must never do is crash on launch, because the only way a user can clear
/// a crash-on-launch is deleting the app — which takes the data with it.
///
/// If the file cannot be opened (an incompatible model change with no migration
/// stage, or a truncated write), it is moved aside into `Quarantine/` and a fresh
/// store is opened. The app launches, says what happened, and the old file is
/// still on disk to be pulled off with `scripts/device.sh backup`.
enum ModelStore {

    struct Opened {
        let container: ModelContainer
        /// Non-nil when the previous store could not be read and was set aside.
        let quarantine: Quarantine?
    }

    struct Quarantine: Equatable {
        /// Where the unreadable store was moved to.
        let directory: URL
        /// The error SwiftData reported, for the banner and the log.
        let reason: String
    }

    /// The app's one store. Shared because the lock screen's buttons write from
    /// the app's process too, and two containers on one file would race.
    static let shared = open()

    /// `default.store` is what SwiftData itself picks when given no URL. Naming
    /// it explicitly means the path is a fact of this file rather than an
    /// implementation detail that could move under an existing install.
    static var defaultStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: "default.store")
    }

    /// Opens the store at `url`, quarantining it first if it cannot be read.
    ///
    /// - Parameter url: the store file. Injectable so tests can exercise the
    ///   recovery path without touching the real one.
    static func open(at url: URL = defaultStoreURL) -> Opened {
        createDirectoryIfNeeded(for: url)

        do {
            return Opened(container: try container(at: url), quarantine: nil)
        } catch {
            let reason = String(describing: error)
            // Nothing to move aside on a first launch: the failure is then in
            // the schema itself, and a fresh store would fail the same way.
            guard FileManager.default.fileExists(atPath: url.path) else {
                return Opened(container: inMemoryFallback(), quarantine: Quarantine(directory: url, reason: reason))
            }

            let moved = quarantine(url)
            do {
                return Opened(
                    container: try container(at: url),
                    quarantine: moved.map { Quarantine(directory: $0, reason: reason) }
                )
            } catch {
                return Opened(
                    container: inMemoryFallback(),
                    quarantine: Quarantine(directory: moved ?? url, reason: String(describing: error))
                )
            }
        }
    }

    /// On-device only. No CloudKit, no backend — see the README.
    private static func container(at url: URL) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(CurrentSchema.models, version: CurrentSchema.versionIdentifier),
            migrationPlan: KaizenMigrationPlan.self,
            configurations: ModelConfiguration(url: url)
        )
    }

    /// An empty store that lives only for this launch. Reached only when even a
    /// brand-new file cannot be opened, which means the schema is broken — the
    /// app stays usable enough to show the banner explaining that.
    private static func inMemoryFallback() -> ModelContainer {
        do {
            return try ModelContainer(
                for: Schema(CurrentSchema.models, version: CurrentSchema.versionIdentifier),
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        } catch {
            // The schema itself is unloadable; there is no app without it.
            fatalError("Could not create the Kaizen model container: \(error)")
        }
    }

    /// Moves the store and its sidecar files into a timestamped directory.
    /// Returns where they went, or nil if even that failed.
    private static func quarantine(_ url: URL) -> URL? {
        // Sortable, and free of the colons that make a path awkward to type
        // into a shell — this is a directory a person has to go and find.
        let stamp = Date.now.formatted(
            .iso8601
                .year().month().day()
                .dateSeparator(.omitted)
                .time(includingFractionalSeconds: false)
                .timeSeparator(.omitted)
        )
        let directory = url
            .deletingLastPathComponent()
            .appending(path: "Quarantine/\(stamp)", directoryHint: .isDirectory)

        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            return nil
        }

        // SQLite keeps the write-ahead log and shared memory next to the store;
        // leaving them behind would corrupt the fresh store.
        var movedAnything = false
        for suffix in ["", "-wal", "-shm"] {
            let source = URL(filePath: url.path + suffix)
            guard FileManager.default.fileExists(atPath: source.path) else { continue }
            do {
                try FileManager.default.moveItem(
                    at: source,
                    to: directory.appending(path: source.lastPathComponent)
                )
                movedAnything = true
            } catch {
                continue
            }
        }

        return movedAnything ? directory : nil
    }

    private static func createDirectoryIfNeeded(for url: URL) {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
    }
}
