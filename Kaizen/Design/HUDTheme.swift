import SwiftUI

/// Monochrome dark-HUD design tokens.
///
/// The palette is deliberately colourless: emphasis comes from weight, size and
/// typographic tracking, never from hue. Anything that needs to "pop" uses
/// `HUD.accent` (pure white) against `HUD.panel`.
enum HUD {

    // MARK: - Palette

    /// App canvas.
    static let background = Color(hex: 0x0C0C0D)
    /// Tab bar / chrome, one step up from the canvas.
    static let chrome = Color(hex: 0x111113)
    /// Standard readout panel.
    static let panel = Color(hex: 0x161618)
    /// Photo wells and other inset surfaces.
    static let panelRaised = Color(hex: 0x1D1E21)
    /// Unfilled portion of a progress bar.
    static let track = Color(hex: 0x26272A)
    /// Hairline borders and dividers.
    static let border = Color(hex: 0x2C2D30)
    /// Placeholder glyphs — and, on the logging screen, **a number nobody
    /// typed**: a Ghost is the Prescription's figure shown dim inside a field
    /// that is genuinely empty. That is a second meaning for one token, and it
    /// is deliberate: the two readings never appear in the same place, and both
    /// say "not yours yet" at arm's length in a gym.
    static let dim = Color(hex: 0x4A4C51)
    /// Labels, units, de-emphasised values.
    static let secondary = Color(hex: 0x909297)
    /// Body text.
    static let primary = Color(hex: 0xE6E6E8)
    /// Primary values, active states, brackets — and a filled tick, which on
    /// the logging screen means **written**: a Set Entry exists.
    static let accent = Color.white

    // MARK: - Metrics

    static let panelRadius: CGFloat = 16
    static let controlRadius: CGFloat = 10
    static let screenPadding: CGFloat = 20
    static let panelSpacing: CGFloat = 16
    /// Minimum hit target, per Apple's HIG.
    static let tapTarget: CGFloat = 44
    static let tabBarHeight: CGFloat = 72
}

// MARK: - Typography

extension Font {
    /// Big numeric readouts. Monospaced so digits don't jitter while ticking up.
    static func hudDisplay(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Labels, units and body copy.
    static func hudLabel(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

extension Text {
    /// Tracking expressed in ems, the way the design spec states it.
    fileprivate func tracking(em: CGFloat, at size: CGFloat) -> Text {
        tracking(size * em)
    }

    /// Small caps-style kicker above a screen title, e.g. `THIS WEEK`.
    func hudEyebrow() -> Text {
        font(.hudLabel(11)).tracking(em: 0.20, at: 11).foregroundColor(HUD.secondary)
    }

    /// Panel section header, e.g. `WEIGHT TREND`.
    func hudSectionLabel(_ color: Color = HUD.secondary) -> Text {
        font(.hudLabel(11)).tracking(em: 0.18, at: 11).foregroundColor(color)
    }

    /// Row label inside a panel, e.g. `PROTEIN`.
    func hudRowLabel(_ size: CGFloat = 12, color: Color = HUD.primary) -> Text {
        font(.hudLabel(size)).tracking(em: 0.14, at: size).foregroundColor(color)
    }

    /// Numeric readout.
    func hudReadout(_ size: CGFloat, color: Color = HUD.accent) -> Text {
        font(.hudDisplay(size)).foregroundColor(color)
    }

    /// Unit caption below a readout, e.g. `KCAL / DAY`.
    func hudUnit() -> Text {
        font(.hudLabel(11, weight: .regular)).foregroundColor(HUD.secondary)
    }

    /// Screen title, e.g. `OVERVIEW`.
    func hudTitle() -> Text {
        font(.hudDisplay(32)).tracking(em: 0.08, at: 32).foregroundColor(HUD.accent)
    }
}
