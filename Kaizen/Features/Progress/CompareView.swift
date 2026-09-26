import SwiftUI

/// Side-by-side comparison of two check-ins for one pose.
///
/// `earlier` is always slot A and `later` slot B, so "change A → B" always reads
/// forwards in time.
struct CompareView: View {
    let earlier: CheckIn
    let later: CheckIn

    @Environment(\.dismiss) private var dismiss
    @State private var pose: Pose = .front

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HUDSegmentedControl(
                    options: Pose.allCases.map { (value: $0, label: $0.label) },
                    selection: $pose
                )
                .accessibilityLabel("Pose")

                HStack(alignment: .top, spacing: 10) {
                    photoColumn(checkIn: earlier, slot: "A", caption: "THEN")
                    photoColumn(checkIn: later, slot: "B", caption: "NOW")
                }

                changePanel
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(HUD.background)
        .navigationBarHidden(true)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                    Text("PROGRESS")
                        .font(.hudLabel(12))
                        .tracking(12 * 0.16)
                }
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to progress")

            Text("COMPARE").hudTitle()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, HUD.screenPadding)
        .padding(.bottom, 12)
        .background(HUD.background)
    }

    private func photoColumn(checkIn: CheckIn, slot: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            CheckInPhotoWell(fileName: checkIn.photo(for: pose)?.fileName, height: 300)
                .background(HUD.panelRaised)
                .overlay(alignment: .topLeading) {
                    Text(slot)
                        .font(.hudDisplay(14))
                        .foregroundStyle(HUD.background)
                        .frame(width: 26, height: 26)
                        .background(HUD.accent, in: .circle)
                        .padding(8)
                }
                .overlay(alignment: .bottomLeading) {
                    Text("\(pose.label) · \(caption)")
                        .font(.hudLabel(10))
                        .tracking(1.4)
                        .foregroundStyle(HUD.secondary)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)
                }
                .hudSurface(fill: HUD.panelRaised)

            VStack(alignment: .leading, spacing: 2) {
                Text(checkIn.date.hudDate)
                    .font(.hudLabel(12))
                    .tracking(1)
                    .foregroundStyle(HUD.primary)
                Text(checkIn.weightKilograms.map { String(format: "%.1f KG", $0) } ?? "NO WEIGHT")
                    .font(.hudLabel(11, weight: .regular))
                    .foregroundStyle(HUD.secondary)
            }
        }
    }

    private var changePanel: some View {
        HUDPanel(padding: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text("CHANGE A → B").hudSectionLabel()

                HUDStatPair {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Δ WEIGHT")
                            .font(.hudLabel(10))
                            .tracking(1.4)
                            .foregroundStyle(HUD.secondary)
                        Text(weightDeltaText)
                            .font(.hudDisplay(26))
                            .monospacedDigit()
                            .foregroundStyle(HUD.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } trailing: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Δ TIME")
                            .font(.hudLabel(10))
                            .tracking(1.4)
                            .foregroundStyle(HUD.secondary)
                        Text("\(dayCount) DAYS")
                            .font(.hudDisplay(26))
                            .monospacedDigit()
                            .foregroundStyle(HUD.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if missingPoseNote != nil {
                    HStack(spacing: 8) {
                        HUDStatusDot(active: false)
                        Text(missingPoseNote ?? "")
                            .hudRowLabel(11, color: HUD.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }

    // MARK: - Derived

    private var weightDeltaText: String {
        guard
            let from = earlier.weightKilograms,
            let to = later.weightKilograms
        else { return "––" }

        let delta = to - from
        // Typographic minus, matching the design.
        let sign = delta < 0 ? "−" : "+"
        return "\(sign)\(String(format: "%.1f", abs(delta))) KG"
    }

    private var dayCount: Int {
        Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: earlier.date),
            to: Calendar.current.startOfDay(for: later.date)
        ).day ?? 0
    }

    /// Tells the user why a side is a silhouette instead of a photo.
    private var missingPoseNote: String? {
        let missing = [("A", earlier), ("B", later)]
            .filter { $0.1.photo(for: pose) == nil }
            .map(\.0)
        guard !missing.isEmpty else { return nil }
        return "NO \(pose.label) PHOTO FOR \(missing.joined(separator: " AND "))"
    }
}
