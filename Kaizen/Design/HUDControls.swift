import SwiftUI

/// Solid white call-to-action, e.g. `SAVE TARGETS`.
struct HUDFilledButtonStyle: ButtonStyle {
    var height: CGFloat = 52
    var fontSize: CGFloat = 17

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hudDisplay(fontSize))
            .tracking(fontSize * 0.18)
            .foregroundStyle(HUD.background)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(configuration.isPressed ? HUD.primary : HUD.accent)
            .clipShape(RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous))
    }
}

/// Outlined action. `emphasised` uses a white border for the primary of two.
struct HUDOutlineButtonStyle: ButtonStyle {
    var height: CGFloat = HUD.tapTarget
    var fontSize: CGFloat = 12
    var emphasised: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hudLabel(fontSize, weight: emphasised ? .semibold : .medium))
            .tracking(fontSize * 0.12)
            .foregroundStyle(emphasised ? HUD.accent : HUD.primary)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(configuration.isPressed ? HUD.track : .clear)
            .clipShape(RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous)
                    .strokeBorder(emphasised ? HUD.accent : HUD.border, lineWidth: 1)
            }
    }
}

/// Square 44×44 icon button used in headers.
struct HUDIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(HUD.accent)
            .frame(width: HUD.tapTarget, height: HUD.tapTarget)
            .background(configuration.isPressed ? HUD.track : .clear)
            .clipShape(RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous)
                    .strokeBorder(HUD.border, lineWidth: 1)
            }
    }
}

/// `LABEL  [−] [value] [+]` row used throughout the Plan screen.
struct HUDStepperRow: View {
    let label: String
    @Binding var value: Int
    var step: Int = 1
    var range: ClosedRange<Int> = 0...100_000
    /// Shown inside the field; defaults to the plain number.
    var format: (Int) -> String = { String($0) }

    var body: some View {
        HStack(spacing: 8) {
            Text(label).hudRowLabel(12)
                .frame(maxWidth: .infinity, alignment: .leading)

            stepButton("−", enabled: value - step >= range.lowerBound) {
                value = max(range.lowerBound, value - step)
            }
            .accessibilityLabel("Decrease \(label)")

            Text(format(value))
                .font(.hudLabel(15))
                .monospacedDigit()
                .foregroundStyle(HUD.primary)
                .frame(width: 84, height: 40)
                .background(HUD.background)
                .clipShape(RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous)
                        .strokeBorder(HUD.border, lineWidth: 1)
                }
                .accessibilityLabel("\(label): \(value)")

            stepButton("+", enabled: value + step <= range.upperBound) {
                value = min(range.upperBound, value + step)
            }
            .accessibilityLabel("Increase \(label)")
        }
        .frame(minHeight: HUD.tapTarget)
    }

    private func stepButton(
        _ glyph: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(glyph).font(.hudLabel(18))
        }
        .buttonStyle(HUDIconButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
    }
}

/// Placeholder body outline, shown wherever a check-in has no photo for the
/// selected pose. Traced from the design's silhouette glyph (100×140 space).
struct BodySilhouette: View {
    var lineWidth: CGFloat = 3
    var color: Color = HUD.dim

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / 100, proxy.size.height / 140)
            let offsetX = (proxy.size.width - 100 * scale) / 2
            let offsetY = (proxy.size.height - 140 * scale) / 2

            Path { path in
                // Head
                path.addEllipse(in: CGRect(x: 37, y: 11, width: 26, height: 26))
                // Torso and legs
                path.move(to: CGPoint(x: 26, y: 132))
                path.addLine(to: CGPoint(x: 26, y: 70))
                path.addCurve(
                    to: CGPoint(x: 50, y: 46),
                    control1: CGPoint(x: 26, y: 56),
                    control2: CGPoint(x: 36, y: 46)
                )
                path.addCurve(
                    to: CGPoint(x: 74, y: 70),
                    control1: CGPoint(x: 64, y: 46),
                    control2: CGPoint(x: 74, y: 56)
                )
                path.addLine(to: CGPoint(x: 74, y: 132))
                // Arms
                path.move(to: CGPoint(x: 26, y: 72))
                path.addLine(to: CGPoint(x: 14, y: 110))
                path.move(to: CGPoint(x: 74, y: 72))
                path.addLine(to: CGPoint(x: 86, y: 110))
            }
            .applying(CGAffineTransform(scaleX: scale, y: scale))
            .offsetBy(dx: offsetX, dy: offsetY)
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
        }
        .accessibilityHidden(true)
    }
}
