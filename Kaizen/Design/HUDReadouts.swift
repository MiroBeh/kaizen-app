import SwiftUI

/// Weight delta with a ▲ / ▼ / — glyph. Direction is carried by the glyph, not
/// by colour, per the monochrome rule.
struct HUDDeltaCell: View {
    let label: LocalizedStringResource
    /// Change in kilograms; negative means weight went down.
    let delta: Double?

    private var glyph: String {
        guard let delta, abs(delta) >= 0.05 else { return "—" }
        return delta < 0 ? "▼" : "▲"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.hudLabel(10))
                .tracking(1.4)
                .foregroundStyle(HUD.secondary)
            HStack(spacing: 4) {
                Text(glyph)
                    .font(.hudDisplay(16, weight: .semibold))
                    .foregroundStyle(HUD.accent)
                Text(delta.map { String(format: "%.1f", abs($0)) } ?? "–")
                    .font(.hudDisplay(20, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(HUD.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let label = String(localized: label)
        guard let delta, abs(delta) >= 0.05 else { return String(localized: "\(label): no change") }
        let amount = String(format: "%.1f", abs(delta))
        return delta < 0
            ? String(localized: "\(label): down \(amount) kilograms")
            : String(localized: "\(label): up \(amount) kilograms")
    }
}

/// Number that counts up to its target when it appears, then tracks changes.
/// With `countsUp` off, or Reduce Motion on, it simply shows the value.
struct HUDTickingNumber: View {
    let value: Double
    var format: (Double) -> String
    var size: CGFloat = 34
    var color: Color = HUD.accent
    var duration: Double = 0.7
    var countsUp = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayed: Double?

    var body: some View {
        Text(format(displayed ?? (countsUp ? 0 : value)))
            .hudReadout(size, color: color)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .onAppear {
                guard countsUp, !reduceMotion else { displayed = value; return }
                displayed = 0
                withAnimation(.easeOut(duration: duration)) { displayed = value }
            }
            .onChange(of: value) { _, newValue in
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { displayed = newValue }
            }
    }
}
