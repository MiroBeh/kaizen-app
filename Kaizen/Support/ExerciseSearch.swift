import Foundation

/// What the exercise picker's search field matches.
///
/// Matching is on **word starts**, never on any substring: `BENCH` finds
/// *Barbell Bench Press* and *Close-Grip Bench Press*, `ROW` finds every row,
/// and `ENCH` finds nothing. A substring match would make three letters hit half
/// the catalog, which is the frustration the field exists to end.
///
/// Every word typed has to match a word of its own, so typing more always
/// narrows: `INC DUMB` finds *Incline Dumbbell Bench Press* and nothing else.
/// A hyphen is a word break, because the catalog is full of them —
/// *Close-Grip*, *T-Bar*, *Push-Up* — and somebody typing `GRIP` means the
/// second half of one.
///
/// It is a value rather than a function so the query is split once per
/// keystroke instead of once per row.
struct ExerciseSearch {
    /// The words typed, lowercased, in the order they were typed.
    private let words: [String]

    init(_ typed: String) {
        words = Self.words(in: typed)
    }

    /// Nothing typed. The picker shows its usual sections rather than a list of
    /// everything, which is a different screen, not an empty result.
    var isEmpty: Bool { words.isEmpty }

    /// True when every word typed starts a word of `name`.
    func matches(_ name: String) -> Bool {
        guard !isEmpty else { return true }
        let candidates = Self.words(in: name)
        return words.allSatisfy { word in
            candidates.contains { $0.hasPrefix(word) }
        }
    }

    /// Lowercased and split on anything that is not a letter or a digit, which
    /// covers spaces, hyphens and the stray punctuation mark alike.
    private static func words(in text: String) -> [String] {
        text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}
