import Foundation
import SwiftData

/// One progress check-in: a date, up to one photo per pose, and the body weight
/// at that time.
@Model
final class CheckIn {
    var date: Date
    /// Copied from the nearest weight entry when the check-in is created, so the
    /// number shown next to a photo never shifts afterwards.
    var weightKilograms: Double?
    var note: String?

    @Relationship(deleteRule: .cascade, inverse: \ProgressPhoto.checkIn)
    var photos: [ProgressPhoto]

    init(
        date: Date = .now,
        weightKilograms: Double? = nil,
        note: String? = nil,
        photos: [ProgressPhoto] = []
    ) {
        self.date = date
        self.weightKilograms = weightKilograms
        self.note = note
        self.photos = photos
    }

    func photo(for pose: Pose) -> ProgressPhoto? {
        photos.first { $0.pose == pose }
    }

    /// Poses that actually have an image, in canonical order.
    var capturedPoses: [Pose] {
        Pose.allCases.filter { photo(for: $0) != nil }
    }
}

/// Fixed poses, so two check-ins are always comparable like-for-like.
enum Pose: String, CaseIterable, Hashable, Identifiable {
    case front, side, back

    var id: String { rawValue }

    var label: String {
        switch self {
        case .front: "FRONT"
        case .side: "SIDE"
        case .back: "BACK"
        }
    }
}

/// A photo stored in the app's own sandbox — never written to the system photo
/// library.
@Model
final class ProgressPhoto {
    /// Raw value of `Pose`.
    var poseRaw: String
    /// File name inside `PhotoStore`'s directory.
    var fileName: String
    var checkIn: CheckIn?

    init(pose: Pose, fileName: String) {
        self.poseRaw = pose.rawValue
        self.fileName = fileName
    }

    var pose: Pose {
        Pose(rawValue: poseRaw) ?? .front
    }
}
