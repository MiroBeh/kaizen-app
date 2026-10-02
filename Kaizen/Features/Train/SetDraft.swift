import Foundation

/// What is in the open row's two fields, and what ticking it would write.
///
/// Two strings rather than two numbers, for the reason `SetWeightInput` reads
/// text: a field mid-type holds `8.` and `.5`, and neither is a number yet.
/// Empty is a first-class state, because every field starts there — the fields
/// are genuinely empty even when a Ghost is showing in them.
///
/// Nothing here is stored. A draft that is never ticked does not survive a
/// relaunch, which costs one tap and keeps the store free of unfilled rows.
struct SetDraft: Equatable {
    private(set) var reps = ""
    private(set) var weight = ""
    /// The user tapped `BW`: no external load, said out loud. An explicit act,
    /// so it is a claim of no load rather than an absence of one.
    private(set) var declaredNoLoad = false
    /// Whether the user has been in each field at all during this row.
    ///
    /// This is what separates "the Ghost went in untouched" from "I decided
    /// this, and what I decided happens to match the plan" — including the case
    /// where they cleared a field that had a Ghost in it and left it empty.
    private(set) var repsTouched = false
    private(set) var weightTouched = false

    init() {}

    /// Loads a written set back into the fields to correct it.
    ///
    /// Both fields count as touched: the numbers are now literally in the
    /// fields as text rather than hovering behind them as a Ghost, so re-ticking
    /// writes them as the user's own. That is also what makes re-opening a
    /// bodyweight set and saving it unchanged keep saying bodyweight, rather
    /// than quietly loading the bar from the plan.
    init(correcting entry: SetEntry) {
        reps = String(entry.reps)
        weight = entry.weightKilograms.map(\.hudSetWeight) ?? ""
        declaredNoLoad = entry.weightKilograms == nil
        repsTouched = true
        weightTouched = true
    }

    // MARK: - Typing

    mutating func type(reps typed: String) {
        reps = SetRepsInput.sanitized(typed)
        repsTouched = true
    }

    mutating func type(weight typed: String) {
        weight = SetWeightInput.sanitized(typed)
        weightTouched = true
        // Typing a weight is the opposite claim to `BW`, so it takes the
        // declaration off rather than fighting with it.
        if !weight.isEmpty { declaredNoLoad = false }
    }

    mutating func toggleNoLoad() {
        declaredNoLoad.toggle()
        weightTouched = true
        if declaredNoLoad { weight = "" }
    }

    // MARK: - What the tick writes

    /// Resolves the two fields against the Ghost — which is only ever the
    /// Prescription, and is `nil` for an exercise that was prescribed nothing.
    ///
    /// Reps gate the set: no rep count typed and none prescribed means there is
    /// nothing to write, which is the `blocked` tick.
    func resolved(against prescription: Prescription?) -> SetValues? {
        let typedReps = SetRepsInput(reps)
        if typedReps == .rejected { return nil }

        let reps: Int
        let repsFromPrescription: Bool
        if let typed = typedReps.value {
            reps = typed
            repsFromPrescription = false
        } else if let prescribed = prescription?.reps {
            reps = prescribed
            repsFromPrescription = !repsTouched
        } else {
            return nil
        }

        let weightKilograms: Double?
        let weightFromPrescription: Bool
        if declaredNoLoad {
            weightKilograms = nil
            weightFromPrescription = false
        } else if !weight.isEmpty {
            switch SetWeightInput(weight) {
            case .rejected:
                return nil
            case .noWeight:
                // A typed `0` is read as no external load rather than a stored
                // zero, so it is the cheapest bodyweight escape on the screen —
                // just not a discoverable one, which is why `BW` exists.
                weightKilograms = nil
                weightFromPrescription = false
            case .kilograms(let kilograms):
                weightKilograms = kilograms
                weightFromPrescription = false
            }
        } else if let prescription {
            // An empty field under a plan resolves to what the plan asked for,
            // including a plan that asked for no load at all. Untouched, that
            // number — or that absence — is the Prescription's rather than the
            // user's, and the flag says so.
            weightKilograms = prescription.weightKilograms
            weightFromPrescription = !weightTouched
        } else {
            // No plan, so no Ghost, so the old rule stands unchanged: an empty
            // weight field is a complete Set Entry meaning no external load.
            // Without a Ghost, not typing *is* the user's claim.
            weightKilograms = nil
            weightFromPrescription = false
        }

        return SetValues(
            reps: reps,
            weightKilograms: weightKilograms,
            repsFromPrescription: repsFromPrescription,
            weightFromPrescription: weightFromPrescription
        )
    }

    /// What the tick would write, for the readout on the tick itself.
    func preview(against prescription: Prescription?) -> String {
        resolved(against: prescription)?.summary ?? "—"
    }

    func isReady(against prescription: Prescription?) -> Bool {
        resolved(against: prescription) != nil
    }

    /// Whether `BW` is offered: only when the Ghost carries a weight. With a
    /// prescribed load behind an empty field, this is the only way to say "no
    /// load today". An exercise prescribed `BW × 8` correctly never shows it,
    /// and neither does one with no plan, where an empty field already says it.
    static func offersNoLoad(for prescription: Prescription?) -> Bool {
        prescription?.weightKilograms != nil
    }
}

/// How many rows one panel lays out.
///
/// Exactly as many as the Prescription asked for, with **no spare row waiting**,
/// which is what makes "this exercise is done" readable at a glance — plus any
/// `+ SET` the user has tapped, and never fewer than the sets already written,
/// because a plan is a plan and never a cap.
///
/// An exercise with no plan has no finished state to read, so it opens with one
/// empty row and grows by `+ SET` from there, exactly as it would under a plan.
enum SessionRows {
    static func count(for node: SessionExercise, extra: Int = 0) -> Int {
        guard let prescription = node.prescription else {
            return max(node.sets.count + extra, 1)
        }
        return max(node.rowCount, prescription.sets + extra)
    }
}
