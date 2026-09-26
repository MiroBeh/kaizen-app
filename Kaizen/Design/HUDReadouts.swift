import SwiftUI

/// Label / value / unit stack — the basic stat cell.
struct HUDStatCell: View {
    let label: String
    let value: String
    let unit: String
    var valueSize: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).hudRowLabel(11, color: HUD.secondary)
            Text(value)
                .hudReadout(valueSize)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(unit).hudUnit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Two stat cells with a vertical hairline between them.
struct HUDStatPair<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            leading()
            trailing()
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    Rectangle().fill(HUD.border).frame(width: 1)
                }
        }
    }
}

/// Macro bar: name, absolute value, share of the calorie target, and the bar.
struct HUDMacroBar: View {
    let label: String
    let value: String
    let share: Double
    /// Drives the fill-in animation on first appearance.
    var revealed: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(label).hudRowLabel()
                Spacer(minLength: 8)
                Text(value).hudRowLabel()
                Text("· \(Int((share * 100).rounded()))%").hudRowLabel(12, color: HUD.secondary)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous).fill(HUD.track)
                    Capsule(style: .continuous)
                        .fill(HUD.primary)
                        .frame(width: proxy.size.width * (revealed ? min(max(share, 0), 1) : 0))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Weight delta with a ▲ / ▼ / — glyph. Direction is carried by the glyph, not
/// by colour, per the monochrome rule.
struct HUDDeltaCell: View {
    let label: String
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
        guard let delta, abs(delta) >= 0.05 else { return "\(label): no change" }
        let direction = delta < 0 ? "down" : "up"
        return "\(label): \(direction) \(String(format: "%.1f", abs(delta))) kilograms"
    }
}

/// Number that counts up to its target when it appears, then tracks changes.
struct HUDTickingNumber: View {
    let value: Double
    var format: (Double) -> String
    var size: CGFloat = 34
    var color: Color = HUD.accent
    var duration: Double = 0.7

    @State private var displayed: Double = 0

    var body: some View {
        Text(format(displayed))
            .hudReadout(size, color: color)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .onAppear {
                withAnimation(.easeOut(duration: duration)) { displayed = value }
            }
            .onChange(of: value) { _, newValue in
                withAnimation(.easeOut(duration: 0.3)) { displayed = newValue }
            }
    }
}

/// Segmented control in HUD dress: filled white for the active segment.
struct HUDSegmentedControl<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let isActive = option.value == selection
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { selection = option.value }
                } label: {
                    Text(option.label)
                        .font(.hudLabel(12, weight: isActive ? .semibold : .medium))
                        .tracking(1.9)
                        .foregroundStyle(isActive ? HUD.background : HUD.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: HUD.tapTarget)
                        .background(isActive ? HUD.accent : .clear)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? [.isSelected] : [])

                if index < options.count - 1 {
                    Rectangle().fill(HUD.border).frame(width: 1)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(HUD.border, lineWidth: 1)
        }
    }
}
