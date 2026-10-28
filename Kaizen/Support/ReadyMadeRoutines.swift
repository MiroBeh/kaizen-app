import Foundation
import SwiftData

/// The Routines the app ships, offered in named groups behind `+ NEW ROUTINE`.
///
/// A group is bundled content and is never stored: adding one copies its
/// Routines into the store as ordinary Routines, and nothing records where they
/// came from. So a later release that changes a group can never touch a Routine
/// the user has edited or trained from.
///
/// Read on demand rather than seeded, which is why the file has no version.
@MainActor
enum ReadyMadeRoutines {

    /// The bundled file, decoded.
    struct Bundled: Decodable {
        var groups: [Group]
    }

    struct Group: Decodable, Hashable {
        var name: String
        var routines: [Routine]
    }

    struct Routine: Decodable, Hashable {
        var name: String
        var exercises: [Row]
    }

    struct Row: Decodable, Hashable {
        /// A slug from the exercise catalog, so a rename cannot break it.
        var catalogID: String
        var sets: Int
    }

    static let resourceName = "ready-made-routines"

    static func bundled() throws -> Bundled {
        guard let url = ExerciseCatalog.bundledJSONURL(resourceName) else { throw ExerciseCatalog.CatalogError.notBundled }
        return try JSONDecoder().decode(Bundled.self, from: try Data(contentsOf: url))
    }

    /// Copies every Routine in `group` to the end of the live Routines, in the
    /// group's order, and saves once — an interrupted add leaves all or none.
    ///
    /// A row whose slug is not in the store is left out. `ReadyMadeRoutinesTests`
    /// stops such a file from shipping; this only keeps a store missing a
    /// catalog entry from producing rows with no exercise.
    static func add(_ group: Group, in context: ModelContext) {
        var position = Kaizen.Routine.liveCount(in: context)
        // Hidden ones included: a ready-made Routine that uses one still gets it.
        let exercises = ExerciseCatalog.exercisesBySlug(in: context)

        for entry in group.routines {
            // Uppercased to match what the editor's field produces when a user
            // types a name themselves.
            let routine = Kaizen.Routine(name: entry.name.uppercased(), position: position)
            context.insert(routine)
            position += 1
            for row in entry.exercises {
                guard let exercise = exercises[row.catalogID] else { continue }
                routine.append(exercise, in: context).prescribedSets = row.sets
            }
        }
        try? context.save()
    }
}
