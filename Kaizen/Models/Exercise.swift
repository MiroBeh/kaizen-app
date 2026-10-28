import Foundation
import SwiftData

/// A named movement that can be trained — "Barbell Bench Press". Either seeded
/// from the bundled catalog or created by the user.
///
/// Nothing in the app ever hard-deletes one: removing an exercise is always a
/// soft hide, because a delete would reach logged history through the Set
/// Entries that point at it. See `docs/adr/0003-logged-history-is-never-reachable-by-a-delete.md`.
@Model
final class Exercise {
    var name: String
    /// Raw value of `MuscleGroup`; stored as a string so the schema stays
    /// stable if cases are added.
    var muscleGroupRaw: String
    /// The slug this row was seeded from, `nil` when the user created it.
    ///
    /// Deliberately *not* `@Attribute(.unique)`: for every user-created row the
    /// column is null, and many nulls collide. `ExerciseCatalog` enforces
    /// uniqueness as it seeds, and `CatalogTests` holds the bundled file to it.
    var catalogID: String?
    /// When the user hid this exercise. A soft hide with an unhide path, which
    /// is a different mechanism from `Routine.deletedAt` despite the identical
    /// shape: a hidden exercise is user-visible state behind `SHOW HIDDEN`, a
    /// deleted Routine is invisible and permanent.
    var hiddenAt: Date?

    init(
        name: String,
        muscleGroup: MuscleGroup,
        catalogID: String? = nil,
        hiddenAt: Date? = nil
    ) {
        self.name = name
        self.muscleGroupRaw = muscleGroup.rawValue
        self.catalogID = catalogID
        self.hiddenAt = hiddenAt
    }

    /// A store written by a later build could hold a group this one has never
    /// heard of. It lands in the last section rather than the first, so an
    /// unknown value is something you notice instead of something that quietly
    /// joins the top of the picker.
    var muscleGroup: MuscleGroup {
        get { MuscleGroup(rawValue: muscleGroupRaw) ?? .core }
        set { muscleGroupRaw = newValue.rawValue }
    }

    /// Custom-ness is derived, never stored: a user-created exercise is one with
    /// no catalog slug, and nothing else marks it.
    var isCustom: Bool { catalogID == nil }

    var isHidden: Bool { hiddenAt != nil }

    /// Shown in place of a name when a reference came back nil — which is a data
    /// error rather than a state, so the row renders it instead of vanishing.
    static var missingName: String { String(localized: "UNKNOWN EXERCISE") }
}

/// One of six fixed groups every Exercise belongs to. Calves count as legs.
///
/// It exists to give the exercise picker its sections; nothing else reads it.
enum MuscleGroup: String, CaseIterable, Hashable, Identifiable {
    case chest, back, shoulders, arms, legs, core

    /// Stable identity for a `ForEach`, off the raw value.
    var id: String { rawValue }

    var label: String {
        switch self {
        case .chest: String(localized: "CHEST")
        case .back: String(localized: "BACK")
        case .shoulders: String(localized: "SHOULDERS")
        case .arms: String(localized: "ARMS")
        case .legs: String(localized: "LEGS")
        case .core: String(localized: "CORE")
        }
    }
}
