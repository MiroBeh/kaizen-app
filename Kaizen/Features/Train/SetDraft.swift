import Foundation

/// What is in the open row's two fields, and what ticking it would write.
///
/// Two strings rather than two numbers, for the reason `SetWeightInput` reads
/// text: a field mid-type holds `8.` and `.5`, and neither is a number yet.
/// Empty is a first-class state: an exercise never done before starts there,
/// and an empty weight is a set with no external load.
///
/// Nothing here is stored. A draft that is never ticked does not survive a
/// relaunch, which costs one tap and keeps the store free of unfilled rows.
struct SetDraft: Equatable {
    private(set) var reps = ""
    private(set) var weight = ""

    init() {}

    /// Loads a set into the fields — a written one to correct it, or a past one
    /// to start the open row from. Re-ticking it
    /// unchanged writes exactly what was there, bodyweight included: an empty
    /// weight field means no external load, here as everywhere.
    init(correcting entry: SetEntry) {
        reps = String(entry.reps)
        weight = entry.weightKilograms.map(\.hudSetWeight) ?? ""
    }

    // MARK: - Typing

    mutating func type(reps typed: String) {
        reps = SetRepsInput.sanitized(typed)
    }

    mutating func type(weight typed: String) {
        weight = SetWeightInput.sanitized(typed)
    }

    // MARK: - What the tick writes

    /// Resolves the two fields into the set that would be written.
    ///
    /// Reps gate the set: a Routine prescribes a number of sets and nothing
    /// else, so there is no rep count anywhere but this field, and an empty one
    /// means there is nothing to write — the `blocked` tick.
    ///
    /// An empty weight field is a complete answer rather than a missing one: no
    /// external load, which is a pull-up. So is a typed `0`.
    func resolved() -> SetValues? {
        guard let reps = SetRepsInput(self.reps).value else { return nil }

        let weightKilograms: Double?
        switch SetWeightInput(weight) {
        case .rejected:
            return nil
        case .noWeight:
            weightKilograms = nil
        case .kilograms(let kilograms):
            weightKilograms = kilograms
        }

        return SetValues(reps: reps, weightKilograms: weightKilograms)
    }

    /// What the tick would write, for the readout on the tick itself.
    var preview: String { resolved()?.summary ?? "—" }

    var isReady: Bool { resolved() != nil }
}

/// How many rows one panel lays out.
///
/// Exactly as many sets as the Routine asked for, with **no spare row waiting**,
/// which is what makes "this exercise is done" readable at a glance — plus any
/// `+ SET` the user has tapped, and never fewer than the sets already written,
/// because a plan is a plan and never a cap.
///
/// An exercise with no plan has no finished state to read, so it opens with one
/// empty row and grows by `+ SET` from there, exactly as it would under a plan.
enum SessionRows {
    static func count(for node: SessionExercise, extra: Int = 0) -> Int {
        // No plan counts as a plan of one, so `+ SET` rows sit on a fixed base
        // either way rather than riding on the sets already written.
        max(node.sets.count, (node.prescribedSets ?? 1) + extra)
    }
}
