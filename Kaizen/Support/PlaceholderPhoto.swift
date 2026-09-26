import SwiftUI
import UIKit

/// Renders the silhouette placeholder to a real JPEG.
///
/// Used only by `SampleData`: seeding actual files means the prototype exercises
/// the same `PhotoStore` → `CheckInPhotoView` path as a real capture, instead of
/// special-casing demo content in the UI.
@MainActor
enum PlaceholderPhoto {

    static func make() -> UIImage? {
        let size = CGSize(width: 900, height: 1200)

        let renderer = ImageRenderer(
            content: canvas().frame(width: size.width, height: size.height)
        )
        renderer.scale = 1
        return renderer.uiImage
    }

    private static func canvas() -> some View {
        ZStack {
            HUD.panelRaised

            BodySilhouette(lineWidth: 18, color: HUD.dim)
                .padding(.horizontal, 200)
                .padding(.vertical, 160)
        }
    }
}
