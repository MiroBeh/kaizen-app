import SwiftData
import SwiftUI

/// Tab 1 — body weight: the trend, and every weigh-in behind it.
///
/// What this replaced is worth saying, because the screen is smaller than the
/// sum of its parts. `STATS` showed a planned week — calories, macros, steps,
/// cardio — beside the weight trend, and `PLAN` was the form that set those
/// numbers. Nothing was ever logged against any of them, so the pair amounted
/// to a form feeding a readout of itself. Both are gone; the weight trend they
/// were wrapped around is the whole tab now, and it finally has room for the
/// one thing it never had: the entries themselves.
///
/// Every figure is still derived from 7-day averages — see `WeightTrend` — and
/// nothing here is a target.
struct WeightView: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthKitService.self) private var health

    @Query(sort: \WeightEntry.date, order: .reverse) private var weights: [WeightEntry]

    /// Drives the staggered boot-up reveal.
    @State private var bootPhase = 0
    @State private var isLoggingWeight = false

    /// The sparkline spans a quarter, where the old Stats panel showed a month.
    /// A cut is a three-month shape, and the three deltas under it already
    /// answer the short question — showing 30 days in both places made the
    /// chart a redrawing of the numbers beside it.
    private static let sparklineDays = 90

    private var trend: WeightTrend {
        WeightTrend(entries: weights, seriesDays: Self.sparklineDays)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HUD.panelSpacing) {
                trendPanel
                    .hudBootReveal(step: 1, phase: bootPhase)
                entriesPanel
                    .hudBootReveal(step: 2, phase: bootPhase)
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) { logAction }
        .background(HUD.background)
        .sheet(isPresented: $isLoggingWeight) { ManualWeightEntryView() }
        .task { await runBootSequence() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("TODAY · \(Date.now.hudDate)").hudEyebrow()
                Text("WEIGHT").hudTitle()
            }
            Spacer()
            Button {
                Task { await syncHealth() }
            } label: {
                SyncGlyph()
                    .frame(width: 20, height: 20)
                    .rotationEffect(.degrees(health.isSyncing ? 360 : 0))
                    .animation(
                        health.isSyncing
                            ? .linear(duration: 1).repeatForever(autoreverses: false)
                            : .default,
                        value: health.isSyncing
                    )
            }
            .buttonStyle(HUDIconButtonStyle())
            .accessibilityLabel("Sync Apple Health")
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(HUD.background)
        .hudBootReveal(step: 0, phase: bootPhase)
    }

    /// Pinned rather than scrolled past. Logging by hand is the one thing this
    /// tab *does*, and on a device with no Health permission it is the only way
    /// a weight ever gets in.
    private var logAction: some View {
        Button("+  LOG WEIGHT") { isLoggingWeight = true }
            .buttonStyle(HUDFilledButtonStyle())
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 10)
            .padding(.bottom, 6)
            .background(HUD.background)
            .overlay(alignment: .top) { HUDDivider() }
    }

    // MARK: - The trend

    private var trendPanel: some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("7-DAY AVERAGE").hudSectionLabel()
                    Spacer()
                    weeklyDelta
                }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let average = trend.currentAverage {
                        HUDTickingNumber(
                            value: average,
                            format: { String(format: "%.1f", $0) },
                            size: 56
                        )
                    } else {
                        Text("--").hudReadout(56)
                    }
                    Text("KG").hudUnit()
                }

                WeightSparkline(
                    values: trend.series,
                    progress: bootPhase >= 2 ? 1 : 0
                )
                .frame(height: 64)
                .animation(.easeInOut(duration: 0.9), value: bootPhase)

                HStack {
                    Text(seriesStartLabel).hudRowLabel(10, color: HUD.dim)
                    Spacer()
                    Text("LAST \(Self.sparklineDays) DAYS").hudRowLabel(10, color: HUD.dim)
                }

                HUDDivider()

                // The three change indicators the README promises, unchanged by
                // the cut: a week, the week before it, and a month.
                HStack(alignment: .top, spacing: 8) {
                    HUDDeltaCell(label: "LAST WEEK", delta: trend.lastWeek)
                    HUDDeltaCell(label: "WEEK BEFORE", delta: trend.weekBefore)
                    HUDDeltaCell(label: "30 DAYS", delta: trend.lastMonth)
                }

                Text("CHANGES FROM 7-DAY AVERAGES · KG")
                    .font(.hudLabel(10))
                    .tracking(1.4)
                    .foregroundStyle(HUD.dim)
            }
        }
    }

    /// `▼ 0.6 / WK`, the one delta that earns a place beside the big number.
    @ViewBuilder
    private var weeklyDelta: some View {
        if let lastWeek = trend.lastWeek, abs(lastWeek) >= 0.05 {
            Text("\(lastWeek < 0 ? "▼" : "▲") \(String(format: "%.1f", abs(lastWeek))) / WK")
                .font(.hudLabel(11))
                .tracking(1.4)
                .foregroundStyle(HUD.primary)
                .monospacedDigit()
        } else {
            Text("—").hudSectionLabel()
        }
    }

    private var seriesStartLabel: String {
        guard let start = trend.seriesStart else { return "NO HISTORY YET" }
        return "\(String(format: "%.1f", start)) · \(Self.sparklineDays) DAYS AGO"
    }

    // MARK: - The entries

    /// Every weigh-in, newest first, with what it moved. This is the screen's
    /// one addition rather than a survival: the four-tab app derived averages
    /// from these rows and never showed them, so a reading that looked wrong
    /// could not be checked against the number behind it.
    private var entriesPanel: some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("ENTRIES").hudSectionLabel()
                    Spacer()
                    Text(syncStatusText)
                        .hudSectionLabel()
                        .lineLimit(1)
                }

                if weights.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(weights.enumerated()), id: \.element.persistentModelID) { index, entry in
                            entryRow(entry, previous: weights.indices.contains(index + 1) ? weights[index + 1] : nil)
                            if index < weights.count - 1 {
                                HUDDivider().opacity(0.6)
                            }
                        }
                    }
                }
            }
        }
    }

    /// The delta is against the weigh-in before it, not against an average: on
    /// one row, next to one number, that is the only comparison the number
    /// itself supports.
    private func entryRow(_ entry: WeightEntry, previous: WeightEntry?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(entry.date.hudDayLabel())
                .hudRowLabel(11, color: HUD.secondary)
                .lineLimit(1)

            if entry.source == .appleHealth {
                Text("H")
                    .font(.hudLabel(8))
                    .foregroundStyle(HUD.dim)
                    .accessibilityLabel("from Apple Health")
            }

            Spacer(minLength: 8)

            Text(String(format: "%.1f", entry.kilograms))
                .font(.hudDisplay(17, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(HUD.primary)

            Text(deltaText(entry, previous: previous))
                .font(.hudLabel(11))
                .monospacedDigit()
                .foregroundStyle(HUD.dim)
                .frame(width: 44, alignment: .trailing)
        }
        .frame(minHeight: 38)
        .accessibilityElement(children: .combine)
    }

    private func deltaText(_ entry: WeightEntry, previous: WeightEntry?) -> String {
        guard let previous else { return "—" }
        let change = entry.kilograms - previous.kilograms
        guard abs(change) >= 0.05 else { return "0.0" }
        return String(format: "%+.1f", change)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NO WEIGH-INS YET").hudSectionLabel(HUD.primary)
            Text("LOG ONE BY HAND, OR TAP SYNC TO IMPORT FROM APPLE HEALTH. EVERY FIGURE ON THIS SCREEN COMES FROM 7-DAY AVERAGES, SO IT TAKES A WEEK BEFORE THE TREND SAYS ANYTHING.")
                .font(.hudLabel(10))
                .foregroundStyle(HUD.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
    }

    // MARK: - Text

    private var syncStatusText: String {
        if health.isSyncing { return "SYNCING…" }
        if let lastSync = health.lastSync {
            return "SYNC \(lastSync.formatted(.dateTime.hour().minute()))"
        }
        return "HEALTH · \(health.isAvailable ? health.status.label : "UNAVAILABLE")"
    }

    // MARK: - Actions

    private func syncHealth() async {
        if health.status != .authorised {
            await health.requestAuthorization()
        }
        await health.importWeights(since: nil, into: context)
    }

    /// Short boot-up: header, then the panels, then the trend line draws in.
    private func runBootSequence() async {
        guard bootPhase == 0 else { return }
        withAnimation(.easeOut(duration: 0.25)) { bootPhase = 1 }
        try? await Task.sleep(for: .milliseconds(180))
        withAnimation(.easeOut(duration: 0.45)) { bootPhase = 2 }
    }
}

/// The circular-arrows sync glyph from the design.
private struct SyncGlyph: View {
    var body: some View {
        Canvas { context, size in
            let unit = size.width / 24
            var arcs = Path()
            arcs.addArc(
                center: CGPoint(x: 12 * unit, y: 12 * unit),
                radius: 8 * unit,
                startAngle: .degrees(0),
                endAngle: .degrees(120),
                clockwise: false
            )
            arcs.move(to: CGPoint(x: 4 * unit, y: 12 * unit))
            arcs.addArc(
                center: CGPoint(x: 12 * unit, y: 12 * unit),
                radius: 8 * unit,
                startAngle: .degrees(180),
                endAngle: .degrees(300),
                clockwise: false
            )
            context.stroke(arcs, with: .color(.white), lineWidth: 1.8 * unit)

            var ticks = Path()
            ticks.move(to: CGPoint(x: 18.5 * unit, y: 3 * unit))
            ticks.addLine(to: CGPoint(x: 18.5 * unit, y: 7.5 * unit))
            ticks.addLine(to: CGPoint(x: 14 * unit, y: 7.5 * unit))
            ticks.move(to: CGPoint(x: 5.5 * unit, y: 21 * unit))
            ticks.addLine(to: CGPoint(x: 5.5 * unit, y: 16.5 * unit))
            ticks.addLine(to: CGPoint(x: 10 * unit, y: 16.5 * unit))
            context.stroke(ticks, with: .color(.white), lineWidth: 1.8 * unit)
        }
    }
}

extension View {
    /// Fades and lifts a block into place once the boot sequence starts.
    /// `step` only staggers the delay, so every block is guaranteed to appear.
    func hudBootReveal(step: Int, phase: Int) -> some View {
        let shown = phase >= 1
        return opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 8)
            .animation(.easeOut(duration: 0.35).delay(Double(step) * 0.08), value: phase)
    }
}
