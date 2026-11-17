import SwiftUI

/// The Personal Best's emblem: three stacked chevrons. Always three — one per
/// best would add bests up into a rank, and nothing is added up.
struct Chevrons: Shape {
    func path(in rect: CGRect) -> Path {
        // Drawn on a 24-point grid, as in design/badges.html.
        let x = rect.width / 24, y = rect.height / 24
        var path = Path()
        for top in [4.0, 9, 14] {
            path.move(to: CGPoint(x: rect.minX + 3 * x, y: rect.minY + (top + 6) * y))
            path.addLine(to: CGPoint(x: rect.minX + 12 * x, y: rect.minY + top * y))
            path.addLine(to: CGPoint(x: rect.minX + 21 * x, y: rect.minY + (top + 6) * y))
        }
        return path
    }
}

/// The image a Personal Best is shared as. 4:5, the shape a story or a chat
/// preview crops least. It is drawn on the phone and leaves only when the user
/// sends it: nothing about it is posted or stored anywhere.
///
/// Sizes are fixed rather than Dynamic Type: this is a picture of a fixed size,
/// read on someone else's screen.
struct PersonalBestCard: View {
    let exercise: String
    let set: String
    let date: Date

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(spacing: 8) {
            Chevrons()
                .stroke(HUD.accent, style: StrokeStyle(lineWidth: 5, lineCap: .square))
                .frame(width: 72, height: 72)
                .padding(.bottom, 8)
            // English in every language: the card is a badge, and its words are part of the emblem.
            Text(verbatim: "PERSONAL BEST")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .tracking(3.3)
                .foregroundStyle(HUD.secondary)
            Text(exercise.uppercased())
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .tracking(1.6)
                .foregroundStyle(HUD.accent)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(set)
                .font(.system(size: 52, weight: .bold, design: .monospaced))
                .foregroundStyle(HUD.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(24)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(
            RadialGradient(
                colors: [HUD.panelRaised, HUD.background],
                center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: 260
            )
        )
        .overlay(alignment: .bottom) {
            HStack {
                Text(date.hudDate())
                Spacer(minLength: 0)
                Text(verbatim: "KAIZEN")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .tracking(2)
            .foregroundStyle(HUD.tertiary)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
    }

    /// The card at 3× — 1080 × 1350, what a story takes at full width.
    @MainActor var uiImage: UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// What tapping a set's PB mark in Session detail opens: the card, and the
/// system share sheet behind one button. Who it goes to is the share sheet's
/// business — Messages, WhatsApp, a story — never the app's.
struct PersonalBestShareSheet: View {
    @Environment(\.dismiss) private var dismiss

    let card: PersonalBestCard

    /// Rendered once when the sheet appears, not on every redraw of it.
    @State private var image: Image?

    var body: some View {
        VStack(spacing: 14) {
            if let image {
                image
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(HUD.border, lineWidth: 1))
                    .accessibilityLabel(Text(verbatim: "\(card.exercise), \(card.set)"))

                ShareLink(item: image, preview: SharePreview(Text(verbatim: "Personal best"), image: image)) {
                    Text("SHARE")
                }
                .buttonStyle(HUDFilledButtonStyle())
            }

            Button("CANCEL") { dismiss() }
                .buttonStyle(HUDOutlineButtonStyle())
                .foregroundStyle(HUD.secondary)
        }
        .padding(HUD.screenPadding)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .background(HUD.background)
        .task { image = card.uiImage.map(Image.init(uiImage:)) }
    }
}
