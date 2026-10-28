import Foundation

extension Locale {
    /// The language the app is running in: German if iOS picked it for Kaizen,
    /// otherwise English. Words follow it; numbers never do.
    static var app: Locale {
        Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
    }
}

extension Int {
    /// Groups thousands with a comma regardless of device locale.
    ///
    /// Numbers are pinned while words follow the language: a locale that groups
    /// with a period turns `2450` into `2.450`, which reads as two-point-four-five.
    /// (`en_US_POSIX` is not an option here — it has no grouping separator.)
    var hudGrouped: String {
        formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US")))
    }
}

extension Date {
    /// `24 SEP 2026` / `24 OKT 2026`: day, abbreviated month, year, in that
    /// order in every language.
    ///
    /// Only the month name follows the language. Built from parts because no
    /// locale's own pattern fits: German renders `24. Okt. 2026`, whose periods
    /// read as typos in an all-caps HUD row, and `en_US` reorders to `SEP 24`.
    /// The standalone symbols are the ones without periods (`Mär`, not `März`).
    func hudDate(locale: Locale = .app, calendar: Calendar = .current) -> String {
        var calendar = calendar
        calendar.locale = locale
        let parts = calendar.dateComponents([.day, .month, .year], from: self)
        let month = calendar.shortStandaloneMonthSymbols[(parts.month ?? 1) - 1]
            .replacingOccurrences(of: ".", with: "")
        return "\(parts.day ?? 1) \(month) \(parts.year ?? 0)".uppercased(with: locale)
    }
}

extension Date {
    /// `18:30`, 24-hour and locale-independent.
    ///
    /// The time of day is the one thing a Session's timestamp is read for
    /// besides its day — it answers "was that the morning one". There is no
    /// duration anywhere to pair it with: a Session has a single timestamp, so
    /// there is nothing to subtract.
    var hudTime: String {
        formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().locale(Locale(identifier: "en_GB")))
    }

    /// `TODAY`, `YESTERDAY`, or `24 SEP 2026` — the heading a day of training
    /// sits under, and the date a resume card shows when it is not today's.
    func hudDayLabel(relativeTo now: Date = .now, calendar: Calendar = .current, locale: Locale = .app) -> String {
        let day = calendar.startOfDay(for: self)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        switch days {
        case 0: return String(localized: LocalizedStringResource("TODAY", locale: locale))
        case 1: return String(localized: LocalizedStringResource("YESTERDAY", locale: locale))
        default: return hudDate(locale: locale, calendar: calendar)
        }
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

/// `80 × 8`, or `BW × 8` when there is no external load.
///
/// The one place a weight-and-reps pair is spelled, so what a tick is about to
/// write, what a written row shows and what Last Time reads cannot drift apart.
func hudSetSummary(weightKilograms: Double?, reps: Int) -> String {
    "\(weightKilograms.map(\.hudSetWeight) ?? String(localized: "BW", comment: "Body weight: a set with no external load")) × \(reps)"
}

/// What the user typed into a Set Entry's rep field.
///
/// The counterpart to `SetWeightInput`, and deliberately a different shape in
/// one place: there is no "no reps" reading. A Set Entry cannot exist unfilled,
/// so an empty rep field is incomplete rather than a statement, where an empty
/// weight field is a complete set carrying no external load.
enum SetRepsInput: Equatable {
    /// A usable rep count.
    case reps(Int)
    /// Nothing typed yet. Not a value — the set cannot be written on this.
    case empty
    /// Not a rep count, and the keystroke that produced it should not land.
    case rejected

    init(_ typed: String) {
        let trimmed = typed.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            self = .empty
        } else if trimmed.count <= Self.maximumDigits,
                  trimmed.allSatisfy(Self.isDigit),
                  let value = Int(trimmed),
                  value > 0 {
            self = .reps(value)
        } else {
            self = .rejected
        }
    }

    var value: Int? {
        switch self {
        case .reps(let reps): reps
        case .empty, .rejected: nil
        }
    }

    /// Three digits: 1 to 999 covers a plank held in seconds, which is the
    /// longest honest rep count there is.
    static let maximumDigits = 3

    /// Keeps what is still typeable and drops the keystroke that is not, so a
    /// field cannot be left holding something this type would reject.
    static func sanitized(_ typed: String) -> String {
        String(typed.filter(isDigit).prefix(maximumDigits))
    }

    /// ASCII only, as the weight field holds it: `isNumber` alone passes `½` and
    /// `٣`, which `Int(_:)` cannot read, and the tick would stay blocked.
    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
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

extension SetWeightInput {
    /// Six characters is the widest sensible load — `1000.5` — and anything
    /// `SetWeightInput` would reject loses its last keystroke instead of
    /// landing, so "80." on the way to "80.5" is kept and "8..5" never appears.
    static func sanitized(_ typed: String) -> String {
        var candidate = String(typed.prefix(6))
        while !candidate.isEmpty, SetWeightInput(candidate) == .rejected {
            candidate.removeLast()
        }
        return candidate
    }
}
