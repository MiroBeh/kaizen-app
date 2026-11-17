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
/// **Every weigh-in here was typed.** There is no Apple Health import and no
/// sync glyph — see `WeightEntry`. That makes the entry list the only record of
/// a weigh-in there is, which is why a row can be deleted and why deleting one
/// is the only way to correct it.
///
/// Every figure is still derived from 7-day averages — see `WeightTrend` — and
/// nothing here is a target.
struct WeightView: View {
    @Environment(\.modelContext) private var context

    @Query(sort: \WeightEntry.date, order: .reverse) private var weights: [WeightEntry]

    /// Drives the staggered boot-up reveal.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The intro plays on the first visit of a launch. `RootView` rebuilds this
    /// view on every tab switch, so the state alone would replay it each time.
    @MainActor private static var hasBooted = false
    @State private var bootPhase = WeightView.hasBooted ? 2 : 0
    /// The big readout's 56pt, grown with Dynamic Type past where any text
    /// style reaches.
    @ScaledMetric(relativeTo: .largeTitle) private var readoutSize: CGFloat = 56
    @State private var isLoggingWeight = false
    @State private var isShowingTrend = false

    /// The sparkline spans a quarter, where the old Stats panel showed a month.
    /// A cut is a three-month shape, and the three deltas under it already
    /// answer the short question — showing 30 days in both places made the
    /// chart a redrawing of the numbers beside it.
    private static let sparklineDays = 90

    var body: some View {
        // Once per render: it sorts every weigh-in and walks the whole window,
        // and the panel reads half a dozen figures off it.
        let trend = WeightTrend(entries: weights, seriesDays: Self.sparklineDays)

        // A `List` rather than a `ScrollView`, for one reason: `onDelete`.
        // Swipe-to-delete is what makes a mistyped weigh-in correctable, and it
        // is not worth hand-rolling on a stack of rows.
        NavigationStack {
            List {
                Section {
                    trendPanel(trend)
                        .hudRow()
                        .hudBootReveal(step: 1, phase: bootPhase)
                }

                Section {
                    if weights.isEmpty {
                        emptyState.hudRow()
                    } else {
                        ForEach(weights, id: \.persistentModelID) { entry in
                            entryRow(entry, previous: previousEntry(before: entry))
                                .hudRow()
                        }
                        .onDelete(perform: delete)
                    }
                } header: {
                    // The swipe hint belongs above the rows, not in a footer: it
                    // is the only way to correct a weigh-in, and a footer under a
                    // hundred entries is a hint nobody scrolls far enough to read.
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("ENTRIES").hudSectionLabel()
                            HUDRule()
                            Text(countLabel).hudSectionLabel()
                        }

                        if !weights.isEmpty {
                            Text("Swipe a row to delete it.")
                                .font(.footnote)
                                .foregroundStyle(HUD.tertiary)
                        }
                    }
                    .padding(.horizontal, HUD.screenPadding)
                    .padding(.bottom, 6)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .background(HUD.background)
                }
                .hudBootReveal(step: 2, phase: bootPhase)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) { logAction }
            .background(HUD.background)
            .sheet(isPresented: $isLoggingWeight) { ManualWeightEntryView() }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: $isShowingTrend) { WeightTrendView() }
        }
        .task { await runBootSequence() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("TODAY · \(Date.now.hudDate())").hudEyebrow()
                Text("WEIGHT").hudTitle()
            }
            Spacer()
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(HUD.background)
        .hudBootReveal(step: 0, phase: bootPhase)
    }

    /// Pinned rather than scrolled past. Typing a weigh-in is the only way one
    /// ever gets into the app, so the action that does it is never off-screen.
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

    private func trendPanel(_ trend: WeightTrend) -> some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 12) {
                // Side by side until large text makes them crowd: then stacked.
                ViewThatFits {
                    HStack {
                        Text("7-DAY AVERAGE").hudSectionLabel().fixedSize()
                        Spacer()
                        weeklyDelta(trend).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("7-DAY AVERAGE").hudSectionLabel()
                        weeklyDelta(trend)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let average = trend.currentAverage {
                        HUDTickingNumber(
                            value: average,
                            format: { String(format: "%.1f", $0) },
                            size: readoutSize,
                            countsUp: bootPhase < 2
                        )
                    } else {
                        Text(verbatim: "--").hudReadout(readoutSize)
                    }
                    Text("KG").hudUnit()
                }

                // The way into other timeframes; the tab itself always shows 90 days.
                Button { isShowingTrend = true } label: {
                    VStack(spacing: 12) {
                        WeightSparkline(
                            values: trend.series,
                            progress: bootPhase >= 2 ? 1 : 0
                        )
                        .frame(height: 64)
                        .animation(.easeInOut(duration: 0.9), value: bootPhase)

                        HStack {
                            Text(seriesStartLabel(trend)).hudRowLabel(10, color: HUD.tertiary)
                            Spacer()
                            Text("LAST \(Self.sparklineDays) DAYS").hudRowLabel(10, color: HUD.tertiary)
                            Text(verbatim: "›").hudRowLabel(10, color: HUD.tertiary)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the weight trend, where you can pick a timeframe")

                HUDDivider()

                // The three change indicators the README promises.
                HStack(alignment: .top, spacing: 8) {
                    HUDDeltaCell(label: "LAST WEEK", delta: trend.lastWeek)
                    HUDDeltaCell(label: "WEEK BEFORE", delta: trend.weekBefore)
                    HUDDeltaCell(label: "30 DAYS", delta: trend.lastMonth)
                }

                Text("CHANGES FROM 7-DAY AVERAGES · KG")
                    .font(.hudLabel(10))
                    .tracking(1.4)
                    .foregroundStyle(HUD.tertiary)
            }
        }
    }

    /// `▼ 0.6 / WK`, the one delta that earns a place beside the big number.
    @ViewBuilder
    private func weeklyDelta(_ trend: WeightTrend) -> some View {
        if let lastWeek = trend.lastWeek, abs(lastWeek) >= 0.05 {
            Text("\(lastWeek < 0 ? "▼" : "▲") \(String(format: "%.1f", abs(lastWeek))) / WK")
                .font(.hudLabel(11))
                .tracking(1.4)
                .foregroundStyle(HUD.primary)
                .monospacedDigit()
        } else {
            Text(verbatim: "—").hudSectionLabel()
        }
    }

    private func seriesStartLabel(_ trend: WeightTrend) -> String {
        guard let start = trend.seriesStart else { return String(localized: "NO HISTORY YET") }
        // The series starts with the history, so a young one is shorter than the
        // window and its first point is that many days back, not 90.
        return "\(String(format: "%.1f", start)) · " + String(localized: "\(trend.series.count - 1) DAYS AGO")
    }

    private var countLabel: String {
        String(localized: "\(weights.count) WEIGH-INS")
    }

    // MARK: - The entries

    /// The delta is against the weigh-in before it, not against an average: on
    /// one row, next to one number, that is the only comparison the number
    /// itself supports.
    private func entryRow(_ entry: WeightEntry, previous: WeightEntry?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(entry.date.hudDayLabel())
                .hudRowLabel(11, color: HUD.secondary)
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(String(format: "%.1f", entry.kilograms))
                .font(.hudDisplay(17, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(HUD.primary)

            Text(deltaText(entry, previous: previous))
                .font(.hudLabel(11))
                .monospacedDigit()
                .foregroundStyle(HUD.tertiary)
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.vertical, 11)
        .overlay(alignment: .bottom) { HUDDivider().opacity(0.6) }
        .accessibilityElement(children: .combine)
    }

    private func deltaText(_ entry: WeightEntry, previous: WeightEntry?) -> String {
        guard let previous else { return "—" }
        let change = entry.kilograms - previous.kilograms
        guard abs(change) >= 0.05 else { return "0.0" }
        return String(format: "%+.1f", change)
    }

    /// The next entry down the list, which is the older one — `weights` is
    /// newest-first.
    private func previousEntry(before entry: WeightEntry) -> WeightEntry? {
        guard
            let index = weights.firstIndex(where: { $0.persistentModelID == entry.persistentModelID }),
            weights.indices.contains(index + 1)
        else { return nil }
        return weights[index + 1]
    }

    /// No confirmation, deliberately. The repo confirms a delete that takes
    /// something *else* with it — a Session's every set, a Routine's name on
    /// past Sessions. A weigh-in is one number that owns nothing, and the swipe
    /// is already the deliberate act; a dialog on top of it would be friction
    /// on the only way there is to fix a typo.
    private func delete(at offsets: IndexSet) {
        for index in offsets where weights.indices.contains(index) {
            context.delete(weights[index])
        }
        try? context.save()
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NO WEIGH-INS YET").hudSectionLabel(HUD.primary)
            Text("Tap LOG WEIGHT and type one. Every figure on this screen comes from 7-day averages, so it takes a week before the trend says anything.")
                .font(.footnote)
                .foregroundStyle(HUD.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 12)
    }

    // MARK: - Actions

    /// Short boot-up: header, then the panels, then the trend line draws in.
    private func runBootSequence() async {
        guard bootPhase == 0 else { return }
        Self.hasBooted = true
        if reduceMotion {
            // Also stops the implicit animations the reveal and sparkline carry.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { bootPhase = 2 }
            return
        }
        withAnimation(.easeOut(duration: 0.25)) { bootPhase = 1 }
        try? await Task.sleep(for: .milliseconds(180))
        withAnimation(.easeOut(duration: 0.45)) { bootPhase = 2 }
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
