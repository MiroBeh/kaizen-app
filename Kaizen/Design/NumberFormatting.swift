import Foundation

extension Int {
    /// Groups thousands with a comma regardless of device locale.
    ///
    /// The HUD is English throughout, and a locale that groups with a period
    /// turns `2450` into `2.450`, which reads as two-point-four-five.
    /// (`en_US_POSIX` is not an option here — it has no grouping separator.)
    var hudGrouped: String {
        formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US")))
    }
}

extension Date {
    /// `24 SEP 2026`, independent of device locale.
    ///
    /// `en_GB` gives day-month-year with no trailing period. A German locale
    /// would render `24. Sep 2026`, whose period reads as a typo in an all-caps
    /// HUD row, and `en_US` would reorder it to `SEP 24, 2026`.
    var hudDate: String {
        formatted(
            .dateTime.day().month(.abbreviated).year()
                .locale(Locale(identifier: "en_GB"))
        ).uppercased()
    }
}

extension Double {
    /// The weight on a Set Entry, in kilograms: `80`, `77.5`, `82.25`.
    ///
    /// Trailing zeros are trimmed, unlike the `%.1f` that body weight uses
    /// throughout. The two are different kinds of number: a body weight is a
    /// measurement off a scale that always has a tenth, so `80.0` is honest
    /// precision, whereas the weight on a set is a discrete number the user
    /// chose, where `.0` is noise on every row of a set grid. Named for the Set
    /// Entry rather than for weight in general so it cannot be reached for on a
    /// body weight, which wants the other convention.
    ///
    /// `en_US_POSIX` for the opposite reason `hudGrouped` needs `en_US`: this
    /// wants a guaranteed decimal *point*, where a locale using a decimal comma
    /// would render `77.5` as `77,5`, and it wants no grouping separator at all.
    ///
    /// Two decimals is where this rounds, so a value that never came through
    /// `SetWeightInput` can still display shorter than it is.
    var hudSetWeight: String {
        formatted(
            .number
                .precision(.fractionLength(0...2))
                .locale(Locale(identifier: "en_US_POSIX"))
        )
    }
}

/// What the user typed into a Set Entry's weight field, read as one of the three
/// things it can mean.
///
/// A bare `Double?` cannot express this: it would collapse "no external load"
/// and "that isn't a weight" into the same nil, and those want opposite
/// responses — one is a complete Set Entry, the other is a keystroke to refuse.
///
/// Nothing here asserts what the weight *means*. Whether it counts the bar, or
/// one dumbbell or the pair, is the user's own convention — see **Set Entry** in
/// `CONTEXT.md`. These are only the rules that keep a non-weight out of the
/// store.
enum SetWeightInput: Equatable {

    /// The field is empty, or the number is zero. Both are the same claim, and
    /// both mean a nil weight on the Set Entry rather than a stored zero.
    case noWeight

    /// A weight, in kilograms.
    case kilograms(Double)

    /// Not a weight. The field should keep whatever it held before.
    case rejected

    init(_ typed: String) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            self = .noWeight
            return
        }
        // iOS's decimal pad shows whichever separator the device locale uses, so
        // on a comma locale `77,5` is the same keystroke as `77.5`, not a typo.
        // Display stays point-only; only input is forgiving.
        let pointed = trimmed.replacingOccurrences(of: ",", with: ".")
        guard Self.isPlainDecimal(pointed), let value = Double(pointed), value.isFinite else {
            self = .rejected
            return
        }
        self = value == 0 ? .noWeight : .kilograms(value)
    }

    /// ASCII digits around at most one point, with at most two after it — `80`,
    /// `77.5`, `82.25`, and the half-typed `80.` and `.5` that a live field has
    /// to pass through on the way to them.
    ///
    /// Checked against the text rather than the parsed `Double`, which settles
    /// two things at once. Binary floating point has no exact `82.25` whose
    /// decimals could be counted; and `Double(_:)` accepts spellings that are not
    /// weights but parse anyway — `1e3` as a thousand kilograms, `nan`, `inf`,
    /// `0x1p3` — none of which survive a digits-only check. A leading `-` fails
    /// it too, so negatives need no rule of their own.
    ///
    /// It is not sufficient on its own: enough digits overflow to infinity, which
    /// is why the caller still tests `isFinite`.
    private static func isPlainDecimal(_ typed: String) -> Bool {
        let parts = typed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return false }
        let digits = parts.joined()
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        return parts.count < 2 || parts[1].count <= 2
    }
}
