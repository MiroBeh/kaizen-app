import SwiftData
import SwiftUI

/// The weight trend over a timeframe you pick, reached by tapping the sparkline
/// on the Weight tab. See `design/weight-chart.html`, variant B.
///
/// The line is the same smoothed series the tab draws, only taller and over a
/// chosen range; drag across it to read one day's 7-day average. The three
/// deltas stay on the tab and do not follow the range here — see `WeightTrend`.
/// The timeframe is view state and is not stored.
struct WeightTrendView: View {
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \WeightEntry.date, order: .reverse) private var weights: [WeightEntry]

    @State private var timeframe: Timeframe = .threeMonths
    /// The day being read off the line, as an index into the series.
    @State private var selection: Int?
    @ScaledMetric(relativeTo: .largeTitle) private var readoutSize: CGFloat = 56

    enum Timeframe: CaseIterable {
        case month, threeMonths, sixMonths, year, all

        var label: LocalizedStringResource {
            switch self {
            case .month: "1M"
            case .threeMonths: "3M"
            case .sixMonths: "6M"
            case .year: "1Y"
            case .all: "ALL"
            }
        }

        var accessibilityName: LocalizedStringResource {
            switch self {
            case .month: "1 month"
            case .threeMonths: "3 months"
            case .sixMonths: "6 months"
            case .year: "1 year"
            case .all: "All weigh-ins"
            }
        }

        /// `nil` for the whole history, whose length depends on the entries.
        var days: Int? {
            switch self {
            case .month: 30
            case .threeMonths: 90
            case .sixMonths: 182
            case .year: 365
            case .all: nil
            }
        }
    }

    var body: some View {
        let days = timeframe.days ?? WeightTrend.daysOfHistory(weights)
        let series = WeightTrend(entries: weights, seriesDays: days).series
        let sparkline = WeightSparkline(values: series, guides: 3, selection: selection)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HUDPanel {
                    VStack(alignment: .leading, spacing: 12) {
                        readout(series)

                        HStack(alignment: .top, spacing: 8) {
                            if let low = series.min(), let high = series.max() {
                                VStack(alignment: .leading) {
                                    Text(String(format: "%.1f", high)).hudRowLabel(10, color: HUD.tertiary)
                                    Spacer()
                                    Text(String(format: "%.1f", low)).hudRowLabel(10, color: HUD.tertiary)
                                }
                                .accessibilityHidden(true)
                            }
                            sparkline
                                .overlay { scrubArea(sparkline) }
                                .accessibilityAdjustableAction { direction in
                                    adjust(direction, count: series.count)
                                }
                        }
                        .frame(height: 260)

                        if let start = date(of: 0, in: series) {
                            HStack {
                                Text(start.hudDate()).hudRowLabel(10, color: HUD.tertiary)
                                Spacer()
                                Text("TODAY").hudRowLabel(10, color: HUD.tertiary)
                            }
                        }
                    }
                }

                timeframePicker

                Text("Drag across the line to read a day. Every point is a 7-day average, not a single weigh-in.")
                    .font(.footnote)
                    .foregroundStyle(HUD.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(HUD.screenPadding)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(HUD.background)
        .navigationBarHidden(true)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Button("‹  WEIGHT") { dismiss() }
                .font(.hudLabel(11))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
            Spacer(minLength: 0)
            Text("WEIGHT TREND").hudSectionLabel()
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    /// The range's end and how far the line travelled; while a day is being
    /// read, that day and how far it is from the range's start.
    @ViewBuilder
    private func readout(_ series: [Double]) -> some View {
        if let first = series.first, let last = series.last, let start = date(of: 0, in: series) {
            let index = selection.flatMap { series.indices.contains($0) ? $0 : nil }
            let value = index.map { series[$0] } ?? last

            HStack {
                if let index, let day = date(of: index, in: series) {
                    Text(day.hudDate()).hudSectionLabel()
                } else if timeframe == .all {
                    Text("ALL WEIGH-INS").hudSectionLabel()
                } else {
                    Text("LAST \(series.count) DAYS").hudSectionLabel()
                }
                Spacer()
                Text(verbatim: "\(change(value - first)) KG")
                    .font(.hudLabel(11))
                    .tracking(1.4)
                    .foregroundStyle(HUD.primary)
                    .monospacedDigit()
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(String(format: "%.1f", value)).hudReadout(readoutSize)
                Text("KG").hudUnit()
            }

            Text(verbatim: "\(String(format: "%.1f", first)) · \(start.hudDate())")
                .hudRowLabel(10, color: HUD.tertiary)
        } else {
            Text("NO HISTORY YET").hudSectionLabel()
        }
    }

    /// `▼ 1.2`, with no colour: the arrow carries the direction.
    private func change(_ kilograms: Double) -> String {
        guard abs(kilograms) >= 0.05 else { return "0.0" }
        return "\(kilograms < 0 ? "▼" : "▲") \(String(format: "%.1f", abs(kilograms)))"
    }

    /// The series ends today, one point per day.
    private func date(of index: Int, in series: [Double]) -> Date? {
        guard series.indices.contains(index) else { return nil }
        return Calendar.current.date(
            byAdding: .day, value: index - (series.count - 1), to: Calendar.current.startOfDay(for: .now)
        )
    }

    /// Letting go drops the reading, so the readout returns to the range.
    private func scrubArea(_ sparkline: WeightSparkline) -> some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(.rect)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { selection = sparkline.index(at: $0.location.x, width: proxy.size.width) }
                        .onEnded { _ in selection = nil }
                )
        }
    }

    /// VoiceOver's swipe up and down steps through the days, starting from today.
    private func adjust(_ direction: AccessibilityAdjustmentDirection, count: Int) {
        guard count > 1 else { return }
        let current = selection ?? count - 1
        switch direction {
        case .increment: selection = min(current + 1, count - 1)
        case .decrement: selection = max(current - 1, 0)
        @unknown default: break
        }
    }

    private var timeframePicker: some View {
        HStack(spacing: 0) {
            ForEach(Timeframe.allCases, id: \.self) { option in
                let isOn = option == timeframe
                Button {
                    timeframe = option
                    selection = nil
                } label: {
                    Text(option.label)
                        .font(.hudLabel(11, weight: isOn ? .semibold : .medium))
                        .tracking(1.4)
                        .foregroundStyle(isOn ? HUD.background : HUD.secondary)
                        .frame(maxWidth: .infinity, minHeight: HUD.tapTarget)
                        .background(isOn ? HUD.accent : .clear)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(option.accessibilityName))
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: HUD.controlRadius))
        .overlay {
            RoundedRectangle(cornerRadius: HUD.controlRadius).strokeBorder(HUD.border, lineWidth: 1)
        }
    }
}
