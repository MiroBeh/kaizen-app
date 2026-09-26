import SwiftUI

enum AppTab: String, CaseIterable, Hashable {
    case stats, plan, progress

    var title: String {
        switch self {
        case .stats: "STATS"
        case .plan: "PLAN"
        case .progress: "PROGRESS"
        }
    }
}

/// Three-tab bottom navigation. Custom rather than `TabView` so the active
/// indicator can be a 2pt rule along the top edge, as the design calls for.
struct HUDTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isActive = tab == selection
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 4) {
                        icon(for: tab)
                            .frame(width: 22, height: 22)
                        Text(tab.title)
                            .font(.hudLabel(10))
                            .tracking(1.6)
                    }
                    .foregroundStyle(isActive ? HUD.accent : HUD.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(isActive ? HUD.accent : .clear)
                            .frame(height: 2)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isActive ? [.isSelected] : [])
            }
        }
        .frame(height: HUD.tabBarHeight)
        .background(HUD.chrome)
        .overlay(alignment: .top) {
            Rectangle().fill(HUD.border).frame(height: 1)
        }
    }

    /// Line-art glyphs matching the design: a 2×2 grid, a signal/plan row, and
    /// an aperture for photos.
    @ViewBuilder
    private func icon(for tab: AppTab) -> some View {
        switch tab {
        case .stats:
            Canvas { context, size in
                let unit = size.width / 24
                let side = 7 * unit
                for (column, row) in [(4.0, 4.0), (13.0, 4.0), (4.0, 13.0), (13.0, 13.0)] {
                    let rect = CGRect(x: column * unit, y: row * unit, width: side, height: side)
                    context.stroke(
                        Path(roundedRect: rect, cornerRadius: 1.5 * unit),
                        with: .color(.white),
                        lineWidth: 1.6 * unit
                    )
                }
            }
            .foregroundStyle(.white)

        case .plan:
            Canvas { context, size in
                let unit = size.width / 24
                var lines = Path()
                lines.move(to: CGPoint(x: 3 * unit, y: 7 * unit))
                lines.addLine(to: CGPoint(x: 14 * unit, y: 7 * unit))
                lines.move(to: CGPoint(x: 18 * unit, y: 7 * unit))
                lines.addLine(to: CGPoint(x: 21 * unit, y: 7 * unit))
                lines.move(to: CGPoint(x: 3 * unit, y: 17 * unit))
                lines.addLine(to: CGPoint(x: 8 * unit, y: 17 * unit))
                lines.move(to: CGPoint(x: 12 * unit, y: 17 * unit))
                lines.addLine(to: CGPoint(x: 21 * unit, y: 17 * unit))
                context.stroke(lines, with: .color(.white), lineWidth: 1.6 * unit)

                for origin in [CGPoint(x: 14, y: 5), CGPoint(x: 8, y: 15)] {
                    let rect = CGRect(
                        x: origin.x * unit, y: origin.y * unit,
                        width: 4 * unit, height: 4 * unit
                    )
                    context.stroke(Path(rect), with: .color(.white), lineWidth: 1.6 * unit)
                }
            }
            .foregroundStyle(.white)

        case .progress:
            Canvas { context, size in
                let unit = size.width / 24
                var body = Path()
                body.move(to: CGPoint(x: 3 * unit, y: 8 * unit))
                body.addLine(to: CGPoint(x: 7 * unit, y: 8 * unit))
                body.addLine(to: CGPoint(x: 9 * unit, y: 5 * unit))
                body.addLine(to: CGPoint(x: 15 * unit, y: 5 * unit))
                body.addLine(to: CGPoint(x: 17 * unit, y: 8 * unit))
                body.addLine(to: CGPoint(x: 21 * unit, y: 8 * unit))
                body.addLine(to: CGPoint(x: 21 * unit, y: 19 * unit))
                body.addLine(to: CGPoint(x: 3 * unit, y: 19 * unit))
                body.closeSubpath()
                context.stroke(body, with: .color(.white), lineWidth: 1.6 * unit)

                let lens = CGRect(
                    x: 8.5 * unit, y: 9.5 * unit,
                    width: 7 * unit, height: 7 * unit
                )
                context.stroke(Path(ellipseIn: lens), with: .color(.white), lineWidth: 1.6 * unit)
            }
            .foregroundStyle(.white)
        }
    }
}
