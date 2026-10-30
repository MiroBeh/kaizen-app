import SwiftUI

/// Solid white call-to-action, e.g. `+  LOG WEIGHT` or a set's tick.
struct HUDFilledButtonStyle: ButtonStyle {
    var height: CGFloat = 52
    var fontSize: CGFloat = 17

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hudDisplay(fontSize))
            .tracking(fontSize * 0.18)
            .foregroundStyle(HUD.background)
            .frame(maxWidth: .infinity)
            .frame(minHeight: height)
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
            .frame(minHeight: height)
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
