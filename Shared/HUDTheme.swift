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
    static let border = Color(hex: 0x2C2D30, increasedContrast: 0x4A4C51)
    /// Never text: an empty field's `—`, an idle status dot, a disabled fill.
    /// At 2.1:1 on a panel it is below what words need.
    static let placeholder = Color(hex: 0x4A4C51)
    /// The quietest text, and the one tone for anything not yet yours: a
    /// planned row on the logging screen that holds no set yet, hints, dates.
    /// 4.96:1 on a panel, 4.57:1 on `panelRaised` — the 4.5:1 floor for text.
    static let tertiary = Color(hex: 0x84868B, increasedContrast: 0xAEB0B5)
    /// Labels, units, de-emphasised values. 8.33:1 on a panel.
    static let secondary = Color(hex: 0xAEB0B5)
    /// Body text.
    static let primary = Color(hex: 0xE6E6E8)
    /// Primary values, active states, brackets — and a filled tick, which on
    /// the logging screen means **written**: a Set Entry exists.
    static let accent = Color.white

    // MARK: - Metrics

    static let panelRadius: CGFloat = 16
    static let controlRadius: CGFloat = 10
    static let screenPadding: CGFloat = 20
    /// Minimum hit target, per Apple's HIG.
    static let tapTarget: CGFloat = 44
    static let tabBarHeight: CGFloat = 60
}

// MARK: - Typography

extension Font {
    /// Big numeric readouts. Monospaced so digits don't jitter while ticking up.
    ///
    /// Up to 34pt the size picks a text style, so it follows Dynamic Type. Past
    /// it there is no style to follow and the size is used as given — pass a
    /// `@ScaledMetric` for those.
    static func hudDisplay(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        guard size <= 34 else { return .system(size: size, weight: weight, design: .monospaced) }
        return .system(Font.TextStyle(hud: size), design: .monospaced, weight: weight)
    }

    /// Labels, units and body copy. Follows Dynamic Type, never below 11pt.
    static func hudLabel(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(Font.TextStyle(hud: size), design: .monospaced, weight: weight)
    }
}

extension Font.TextStyle {
    /// The text style nearest a design size, at the default text size. Under
    /// 11pt rounds up to `caption2`: Apple's floor for text on iOS.
    init(hud size: CGFloat) {
        switch size {
        case ..<11.5: self = .caption2     // 11
        case ..<12.5: self = .caption      // 12
        case ..<14: self = .footnote       // 13
        case ..<15.5: self = .subheadline  // 15
        case ..<16.5: self = .callout      // 16
        case ..<18.5: self = .body         // 17
        case ..<21: self = .title3         // 20
        case ..<25: self = .title2         // 22
        case ..<31: self = .title          // 28
        default: self = .largeTitle        // 34
        }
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
