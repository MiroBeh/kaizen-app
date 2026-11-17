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
    /// A day being read off the line: drawn as a vertical rule, and the cap
    /// moves to it.
    var selection: Int? = nil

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

                    if let selection, points.indices.contains(selection) {
                        Path { path in
                            path.move(to: CGPoint(x: points[selection].x, y: 0))
                            path.addLine(to: CGPoint(x: points[selection].x, y: size.height))
                        }
                        .stroke(HUD.secondary, lineWidth: 1)
                    }

                    if let cap = selection.flatMap({ points.indices.contains($0) ? points[$0] : nil }) ?? points.last, progress > 0.99 {
                        Path(CGRect(x: cap.x - 3, y: cap.y - 3, width: 6, height: 6))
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

    private var inset: CGFloat { lineWidth + 2 }

    /// The day under `x`, for a drag across a sparkline of `width` points: the
    /// inverse of the mapping in `points(in:)`, clamped to the series.
    func index(at x: CGFloat, width: CGFloat) -> Int? {
        guard values.count > 1, width > inset * 2 else { return nil }
        let fraction = (x - inset) / (width - inset * 2)
        let index = Int((fraction * CGFloat(values.count - 1)).rounded())
        return min(max(index, 0), values.count - 1)
    }

    /// Maps the series into the drawing rect, padded so the stroke and the end
    /// cap never clip.
    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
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
        if let selection, values.indices.contains(selection) {
            return String(localized: "\(String(format: "%.1f", values[selection])) kilograms")
        }
        guard let first = values.first, let last = values.last else { return String(localized: "No data") }
        let from = String(format: "%.1f", first), to = String(format: "%.1f", last)
        return String(localized: "from \(from) to \(to) kilograms")
    }
}
