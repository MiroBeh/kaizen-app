import SwiftUI

/// The L-shaped brackets that hug a panel's top-leading and bottom-trailing
/// corners. Drawn as one path so a single stroke renders both.
struct CornerBracketShape: Shape {
    var radius: CGFloat = HUD.panelRadius
    /// Straight run past the corner arc, on each leg.
    var arm: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()

        // Top-leading: up the left edge, around the corner, along the top edge.
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + radius + arm))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(
            center: CGPoint(x: rect.minX + radius, y: rect.minY + radius),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + radius + arm, y: rect.minY))

        // Bottom-trailing: mirror of the above.
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - radius - arm))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addArc(
            center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.maxX - radius - arm, y: rect.maxY))

        return path
    }
}

/// Bordered, bracketed surface used for every readout block in the app.
struct HUDPanel<Content: View>: View {
    var fill: Color = HUD.panel
    var stroke: Color = HUD.border
    var brackets: Bool = true
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hudSurface(fill: fill, stroke: stroke, brackets: brackets)
    }
}

extension View {
    /// Panel chrome without the padding, for cases where the content manages its
    /// own insets (photo wells, selectable cards).
    func hudSurface(
        fill: Color = HUD.panel,
        stroke: Color = HUD.border,
        brackets: Bool = true,
        radius: CGFloat = HUD.panelRadius
    ) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(stroke, lineWidth: 1)
            }
            .overlay {
                if brackets {
                    CornerBracketShape(radius: radius - 1)
                        .stroke(HUD.accent, style: StrokeStyle(lineWidth: 2, lineCap: .butt))
                        .padding(1)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    /// A `List` row that keeps the HUD's own surfaces: no system background, no
    /// separator, no inset. `List` is used only where rows drag to reorder.
    func hudRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 2, leading: HUD.screenPadding, bottom: 2, trailing: HUD.screenPadding))
    }
}

/// Hairline that eats the remaining horizontal space in a status row.
struct HUDRule: View {
    var body: some View {
        Rectangle()
            .fill(HUD.border)
            .frame(height: 1)
    }
}

/// Full-width divider between blocks inside a panel.
struct HUDDivider: View {
    var body: some View {
        Rectangle()
            .fill(HUD.border)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }
}

/// The small "live" dot in status rows.
struct HUDStatusDot: View {
    var active: Bool = true

    var body: some View {
        Circle()
            .fill(active ? HUD.accent : HUD.dim)
            .frame(width: 6, height: 6)
    }
}

/// Very subtle horizontal scanline texture, layered over the whole screen.
///
/// Kept at a low opacity on purpose: it should read as screen grain, not as
/// stripes. Set `HUDScanlines.enabled` to `false` to switch it off globally.
struct HUDScanlines: View {
    static var enabled = true

    var body: some View {
        if Self.enabled {
            GeometryReader { proxy in
                Canvas { context, size in
                    let spacing: CGFloat = 3
                    var y: CGFloat = 0
                    while y < size.height {
                        context.fill(
                            Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                            with: .color(.white.opacity(0.012))
                        )
                        y += spacing
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()
        }
    }
}
