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
