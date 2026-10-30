import SwiftUI
import UIKit

extension Color {
    /// Builds a colour from a `0xRRGGBB` literal, so the design tokens read the
    /// same here as they do in the spec.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    /// A colour that swaps to a second literal when Increase Contrast is on.
    init(hex: UInt32, increasedContrast: UInt32) {
        let normal = UIColor(Color(hex: hex))
        let high = UIColor(Color(hex: increasedContrast))
        self.init(uiColor: UIColor { $0.accessibilityContrast == .high ? high : normal })
    }
}
