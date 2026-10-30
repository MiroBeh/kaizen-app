import SwiftUI

enum AppTab: String, CaseIterable, Hashable {
    /// Two, and the app has exactly two things in it: what you weigh, and what
    /// you lift. `TRAIN` stays last, as it was at four, so the muscle memory of
    /// reaching right for it survives the cut.
    case weight, train

    var title: String {
        switch self {
        case .weight: String(localized: "WEIGHT")
        case .train: String(localized: "TRAIN")
        }
    }
}

/// Two-tab bottom navigation. Custom rather than `TabView` so the active
/// indicator can be a 2pt rule along the top edge, as the design calls for.
///
/// A bar was kept rather than dropped. Two tabs is the one count where the
/// question is live — a rejected redesign put both features on one screen with
/// no bar at all — and the bar won on the logging screen: a Session is a long
/// stay on `TRAIN` and a weigh-in is a ten-second visit, so the way back has to
/// be visible rather than remembered. At 187.5pt a
/// column the labels are also the widest they have ever been.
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
        // Tab titles stay put as text grows, as Apple's own do: people enlarge
        // text to read content, not to find the two tabs.
        .dynamicTypeSize(.large)
        .background(HUD.chrome)
        .overlay(alignment: .top) {
            Rectangle().fill(HUD.border).frame(height: 1)
        }
    }

    /// Line-art glyphs in the same 24-unit `Canvas` idiom the four-tab bar used:
    /// a trend line, and the barbell kept unchanged.
    @ViewBuilder
    private func icon(for tab: AppTab) -> some View {
        switch tab {
        case .weight:
            Canvas { context, size in
                let unit = size.width / 24
                // A line that falls and rises, which is what a weigh-in series
                // looks like. The 2×2 grid the STATS tab carried said
                // "dashboard", and there is no dashboard any more.
                var line = Path()
                line.move(to: CGPoint(x: 3 * unit, y: 16 * unit))
                line.addLine(to: CGPoint(x: 8 * unit, y: 10 * unit))
                line.addLine(to: CGPoint(x: 12 * unit, y: 13 * unit))
                line.addLine(to: CGPoint(x: 17 * unit, y: 6 * unit))
                line.addLine(to: CGPoint(x: 21 * unit, y: 10 * unit))
                context.stroke(
                    line,
                    with: .color(.white),
                    style: StrokeStyle(lineWidth: 1.6 * unit, lineJoin: .round)
                )
            }
            .foregroundStyle(.white)

        case .train:
            Canvas { context, size in
                let unit = size.width / 24
                let stroke = 1.6 * unit
                let white = GraphicsContext.Shading.color(.white)

                // A barbell: bar, two collars, two plates. It reads at 22pt,
                // which is the whole reason it is five rectangles and no more.
                var bar = Path()
                bar.move(to: CGPoint(x: 7 * unit, y: 12 * unit))
                bar.addLine(to: CGPoint(x: 17 * unit, y: 12 * unit))
                context.stroke(bar, with: white, lineWidth: stroke)

                for x in [4.0, 19.0] {
                    let plate = CGRect(x: (x - 1) * unit, y: 6 * unit, width: 2 * unit, height: 12 * unit)
                    context.stroke(Path(plate), with: white, lineWidth: stroke)
                }
                for x in [7.0, 17.0] {
                    let collar = CGRect(x: (x - 0.75) * unit, y: 9 * unit, width: 1.5 * unit, height: 6 * unit)
                    context.stroke(Path(collar), with: white, lineWidth: stroke)
                }
            }
            .foregroundStyle(.white)
        }
    }
}
