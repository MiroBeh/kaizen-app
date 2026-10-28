import SwiftUI

/// Line chart of the smoothed weight series, with dashed week markers and a
/// square cap on the most recent point.
///
/// Deliberately hand-drawn rather than built on Swift Charts: the HUD look needs
/// exact control over the grid, the cap and the 1.8pt stroke.
struct WeightSparkline: View {
    /// Oldest-first weights in kilograms.
    let values: [Double]
    /// Number of dashed vertical guides.
    var guides: Int = 2
    var lineWidth: CGFloat = 1.8
    /// Animates the line drawing on first appearance.
    var progress: Double = 1

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let points = points(in: size)

            ZStack {
                if guides > 0 {
                    Path { path in
                        for index in 1...guides {
                            let x = size.width * CGFloat(index) / CGFloat(guides + 1)
                            path.move(to: CGPoint(x: x, y: 0))
                            path.addLine(to: CGPoint(x: x, y: size.height))
                        }
                    }
                    .stroke(HUD.border, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }

                if points.count > 1 {
                    Path { path in
                        path.addLines(points)
                    }
                    .trim(from: 0, to: progress)
                    .stroke(HUD.accent, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))

                    if let last = points.last, progress > 0.99 {
                        Path(CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6))
                            .fill(HUD.accent)
                    }
                } else {
                    Text("NO WEIGHT DATA")
                        .hudSectionLabel()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Weight trend")
        .accessibilityValue(accessibilityValue)
    }

    /// Maps the series into the drawing rect, padded so the stroke and the end
    /// cap never clip.
    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
        let inset = lineWidth + 2
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 1
        // A flat series would divide by zero; centre it instead.
        let span = maxValue - minValue
        let usableHeight = size.height - inset * 2
        let usableWidth = size.width - inset * 2

        return values.enumerated().map { index, value in
            let x = inset + usableWidth * CGFloat(index) / CGFloat(values.count - 1)
            let normalised = span > 0.0001 ? (value - minValue) / span : 0.5
            // Higher weight draws higher on screen.
            let y = inset + usableHeight * (1 - normalised)
            return CGPoint(x: x, y: y)
        }
    }

    private var accessibilityValue: String {
        guard let first = values.first, let last = values.last else { return String(localized: "No data") }
        let from = String(format: "%.1f", first), to = String(format: "%.1f", last)
        return String(localized: "from \(from) to \(to) kilograms")
    }
}
