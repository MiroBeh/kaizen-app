import Foundation

/// Weight statistics derived from raw entries.
///
/// Every figure is based on **7-day averages**, not single weigh-ins: day-to-day
/// body weight swings by a kilo or more on water alone, so a raw
/// today-vs-last-week difference mostly measures noise.
struct WeightTrend: Sendable {

    /// Change over the last 7 days (week 0 average − week 1 average).
    let lastWeek: Double?
    /// Change over the 7 days before that (week 1 average − week 2 average).
    let weekBefore: Double?
    /// Change over the last 30 days.
    let lastMonth: Double?
    /// Average weight across the last 7 days.
    let currentAverage: Double?
    /// Daily smoothed series for the sparkline, oldest first. Its length is
    /// `seriesDays` at most, and shorter while the history is younger than that.
    let series: [Double]
    /// Weight at the far end of the series — the number the sparkline's left
    /// edge sits at, which is what makes the line readable as a distance
    /// travelled rather than a shape.
    var seriesStart: Double? { series.first }

    static let empty = WeightTrend()

    /// Memberwise init, kept private so callers go through the deriving one below.
    private init(
        lastWeek: Double? = nil,
        weekBefore: Double? = nil,
        lastMonth: Double? = nil,
        currentAverage: Double? = nil,
        series: [Double] = []
    ) {
        self.lastWeek = lastWeek
        self.weekBefore = weekBefore
        self.lastMonth = lastMonth
        self.currentAverage = currentAverage
        self.series = series
    }

    /// - Parameters:
    ///   - entries: Weight entries in any order.
    ///   - seriesDays: How many days the sparkline spans. The three deltas are
    ///     fixed at a week, the week before and a month whatever this is — they
    ///     are what the README promises and they do not follow the chart.
    ///   - referenceDate: "Now"; injectable so the maths is testable.
    ///   - calendar: Injectable for the same reason.
    init(
        entries: [WeightEntry],
        seriesDays: Int = 30,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) {
        guard !entries.isEmpty else {
            self = .empty
            return
        }

        let sorted = entries.sorted { $0.date < $1.date }

        let today = calendar.startOfDay(for: referenceDate)

        /// Mean of every entry in a window counted in whole days, where
        /// `0..<7` means today and the six days before it.
        func average(daysAgo range: Range<Int>) -> Double? {
            guard
                let start = calendar.date(byAdding: .day, value: -(range.upperBound - 1), to: today),
                let lastDay = calendar.date(byAdding: .day, value: -range.lowerBound, to: today),
                let end = calendar.date(byAdding: .day, value: 1, to: lastDay)
            else { return nil }
            // Both ends sit on midnight and the interval is half-open, so
            // neighbouring windows never share a day. Overlapping them would
            // count a weigh-in on the boundary twice and pull both deltas
            // towards zero. The end runs to midnight *after* the last day, so a
            // weigh-in from this morning counts.
            let window = sorted.filter { $0.date >= start && $0.date < end }
            guard !window.isEmpty else { return nil }
            return window.reduce(0) { $0 + $1.kilograms } / Double(window.count)
        }

        let week0 = average(daysAgo: 0..<7)
        let week1 = average(daysAgo: 7..<14)
        let week2 = average(daysAgo: 14..<21)
        // 30 days centre to centre: this week's middle is 3 days back, so the
        // older week's middle has to be 33.
        let monthAgo = average(daysAgo: 30..<37)

        currentAverage = week0
        lastWeek = Self.difference(week0, week1)
        weekBefore = Self.difference(week1, week2)
        lastMonth = Self.difference(week0, monthAgo)

        series = Self.smoothedSeries(
            from: sorted, days: seriesDays, today: today, calendar: calendar
        )
    }

    /// Days from the oldest weigh-in to today, both counted: the `seriesDays`
    /// that draws the whole history. Zero with no entries.
    static func daysOfHistory(
        _ entries: [WeightEntry],
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard let oldest = entries.map(\.date).min() else { return 0 }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: oldest), to: calendar.startOfDay(for: referenceDate)
        ).day ?? 0
        return max(days, 0) + 1
    }

    private static func difference(_ newer: Double?, _ older: Double?) -> Double? {
        guard let newer, let older else { return nil }
        return newer - older
    }

    /// One point per day over the window, each the mean of a centred 7-day
    /// window, with gaps carried forward from the previous known value.
    private static func smoothedSeries(
        from sorted: [WeightEntry],
        days: Int,
        today: Date,
        calendar: Calendar
    ) -> [Double] {
        var result: [Double] = []
        var lastKnown: Double?

        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let windowStart = calendar.date(byAdding: .day, value: -3, to: day) ?? day
            let windowEnd = calendar.date(byAdding: .day, value: 4, to: day) ?? day

            let window = sorted.filter { $0.date >= windowStart && $0.date < windowEnd }
            if window.isEmpty {
                // Hold the previous value so the line stays continuous.
                if let lastKnown { result.append(lastKnown) }
            } else {
                let mean = window.reduce(0) { $0 + $1.kilograms } / Double(window.count)
                lastKnown = mean
                result.append(mean)
            }
        }

        return result
    }
}
