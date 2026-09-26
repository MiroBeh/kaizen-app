import SwiftUI
import UIKit

/// Stores check-in photos in the app's own sandbox.
///
/// Photos live in Application Support, which is excluded from the user's photo
/// library entirely and, unlike Caches, is never reclaimed by the system.
@MainActor
final class PhotoStore {
    static let shared = PhotoStore()

    /// Decoded images, keyed by file name. Progress grids re-render often and
    /// decoding a JPEG per cell per frame is far too slow.
    private var cache: [String: UIImage] = [:]

    private lazy var directory: URL = {
        let base = URL.applicationSupportDirectory.appending(path: "CheckInPhotos", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    /// Writes `image` as a JPEG and returns its file name.
    ///
    /// Images are downscaled first: a full-resolution capture is ~10× larger
    /// than anything this UI displays.
    func save(_ image: UIImage) -> String? {
        let resized = image.downscaled(toMaxDimension: 2048)
        guard let data = resized.jpegData(compressionQuality: 0.85) else { return nil }

        let fileName = "\(UUID().uuidString).jpg"
        do {
            try data.write(to: directory.appending(path: fileName), options: .atomic)
            cache[fileName] = resized
            return fileName
        } catch {
            assertionFailure("Could not write check-in photo: \(error)")
            return nil
        }
    }

    func image(named fileName: String) -> UIImage? {
        if let cached = cache[fileName] { return cached }
        guard let image = UIImage(contentsOfFile: directory.appending(path: fileName).path) else {
            return nil
        }
        cache[fileName] = image
        return image
    }

    func delete(fileName: String) {
        cache[fileName] = nil
        try? FileManager.default.removeItem(at: directory.appending(path: fileName))
    }
}

extension UIImage {
    /// Aspect-preserving downscale. Returns `self` when already small enough.
    func downscaled(toMaxDimension limit: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > limit else { return self }

        let scale = limit / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

/// Fixed-height photo area that crops its image to fill.
///
/// The image sits in an `overlay` so it can never drive layout. A `.fill` image
/// given no definite width reports its full pixel width, which pushes any
/// flexible container (an `HStack` of two equal columns, say) far past the
/// screen edge. An overlay is sized by its parent and never the other way
/// round, so the well stays exactly as wide as the space it is given.
struct CheckInPhotoWell: View {
    let fileName: String?
    var height: CGFloat

    var body: some View {
        Color.clear
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .overlay { CheckInPhotoView(fileName: fileName) }
            .clipped()
    }
}

/// Loads a stored check-in photo, falling back to the silhouette placeholder.
struct CheckInPhotoView: View {
    let fileName: String?
    var contentMode: ContentMode = .fill

    var body: some View {
        if let fileName, let image = PhotoStore.shared.image(named: fileName) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .accessibilityLabel("Check-in photo")
        } else {
            BodySilhouette()
                .padding(24)
        }
    }
}
