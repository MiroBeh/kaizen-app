import SwiftData
import SwiftUI

/// Tab 1 — the planned week at a glance, plus the body-weight trend.
///
/// Every number here is either a *target* the user set on the Plan screen or a
/// figure derived from weight history. Nothing on this screen is a logged actual.
struct StatsView: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthKitService.self) private var health

    @Query private var plans: [PlanTargets]
    @Query(sort: \WeightEntry.date, order: .reverse) private var weights: [WeightEntry]

    /// Drives the staggered boot-up reveal.
    @State private var bootPhase = 0

    private var plan: PlanTargets { plans.first ?? PlanTargets.current(in: context) }
    private var trend: WeightTrend { WeightTrend(entries: weights) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HUD.panelSpacing) {
                statsPanel
                    .hudBootReveal(step: 1, phase: bootPhase)
                trendPanel
                    .hudBootReveal(step: 2, phase: bootPhase)
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(HUD.background)
        .task { await runBootSequence() }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("THIS WEEK").hudEyebrow()
                    Text("OVERVIEW").hudTitle()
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

            HStack(spacing: 8) {
                HUDStatusDot(active: health.status == .authorised)
                Text(syncStatusText)
                    .hudRowLabel(11, color: HUD.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                HUDRule()
                Text(weekLabel).hudRowLabel(11, color: HUD.secondary)
            }
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .background(HUD.background)
        .hudBootReveal(step: 0, phase: bootPhase)
    }

    // MARK: - Panels

    private var statsPanel: some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("STATS").hudSectionLabel()
                    Spacer()
                    Text(weekLabel).hudSectionLabel()
                }

                HUDStatPair {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("CALORIES").hudRowLabel(11, color: HUD.secondary)
                        HUDTickingNumber(
                            value: Double(plan.calories),
                            format: { Int($0).hudGrouped }
                        )
                        Text("KCAL / DAY").hudUnit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } trailing: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("AVG WEIGHT").hudRowLabel(11, color: HUD.secondary)
                        if let average = trend.currentAverage {
                            HUDTickingNumber(
                                value: average,
                                format: { String(format: "%.1f", $0) }
                            )
                        } else {
                            Text("--").hudReadout(34)
                        }
                        Text("KG · 7-DAY AVG").hudUnit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                HUDDivider()

                VStack(alignment: .leading, spacing: 10) {
                    HUDMacroBar(
                        label: "PROTEIN",
                        value: "\(plan.proteinGrams) G",
                        share: plan.proteinShare,
                        revealed: bootPhase >= 2
                    )
                    HUDMacroBar(
                        label: "FAT",
                        value: "\(plan.fatGrams) G",
                        share: plan.fatShare,
                        revealed: bootPhase >= 2
                    )
                    HUDMacroBar(
                        label: "CARBS",
                        value: "\(plan.carbsGrams) G",
                        share: plan.carbsShare,
                        revealed: bootPhase >= 2
                    )
                }

                HUDDivider()

                HUDStatPair {
                    HUDStatCell(
                        label: "STEPS",
                        value: plan.stepsPerDay.hudGrouped,
                        unit: "PER DAY",
                        valueSize: 24
                    )
                } trailing: {
                    HUDStatCell(
                        label: "CARDIO",
                        value: "\(plan.cardioSessionsPerWeek) × \(plan.cardioMinutesPerSession)",
                        unit: "MIN / WEEK",
                        valueSize: 24
                    )
                }
            }
        }
    }

    private var trendPanel: some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("WEIGHT TREND").hudSectionLabel()
                    Spacer()
                    Text("LAST 30 DAYS").hudSectionLabel()
                }

                WeightSparkline(
                    values: trend.series,
                    progress: bootPhase >= 2 ? 1 : 0
                )
                .frame(height: 50)
                .animation(.easeInOut(duration: 0.9), value: bootPhase)

                HUDDivider()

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

    // MARK: - Text

    private var syncStatusText: String {
        if health.isSyncing { return "SYNCING…" }
        if let lastSync = health.lastSync {
            return "HEALTH SYNC \(lastSync.formatted(.dateTime.hour().minute()))"
        }
        return "HEALTH · \(health.isAvailable ? health.status.label : "UNAVAILABLE")"
    }

    private var weekLabel: String {
        let week = Calendar.current.component(.weekOfYear, from: .now)
        return "WK \(week)"
    }

    // MARK: - Actions

    private func syncHealth() async {
        if health.status != .authorised {
            await health.requestAuthorization()
        }
        await health.importWeights(since: nil, into: context)
    }

    /// Short boot-up: header, then panels, then bars and the trend line draw in.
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
    /// `step` only stagger the delay, so every block is guaranteed to appear.
    func hudBootReveal(step: Int, phase: Int) -> some View {
        let shown = phase >= 1
        return opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 8)
            .animation(.easeOut(duration: 0.35).delay(Double(step) * 0.08), value: phase)
    }
}
