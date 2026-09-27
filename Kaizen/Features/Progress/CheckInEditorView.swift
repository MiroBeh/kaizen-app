import PhotosUI
import SwiftData
import SwiftUI

/// Creates a check-in: a date, a photo per pose, and the weight at that time.
struct CheckInEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var date: Date = .now
    @State private var images: [Pose: UIImage] = [:]
    @State private var weightKilograms: Double?
    /// Drives the library picker's presentation only. SwiftUI clears it as the
    /// picker dismisses, which happens before the selection arrives.
    @State private var pickerPose: Pose?
    /// Where the picked image is headed. Kept apart from `pickerPose` so the
    /// destination outlives the dismissal that clears it.
    @State private var posePendingPhoto: Pose?
    @State private var pickedItem: PhotosPickerItem?
    @State private var cameraPose: Pose?

    var body: some View {
        NavigationStack {
            ZStack {
                HUD.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        posesPanel
                        detailsPanel

                        Button("SAVE CHECK-IN") { save() }
                            .buttonStyle(HUDFilledButtonStyle())
                            .disabled(images.isEmpty)
                            .opacity(images.isEmpty ? 0.4 : 1)

                        if images.isEmpty {
                            Text("ADD AT LEAST ONE PHOTO")
                                .hudRowLabel(11, color: HUD.secondary)
                        }
                    }
                    .padding(HUD.screenPadding)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("NEW CHECK-IN").hudSectionLabel(HUD.primary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("CANCEL") { dismiss() }
                        .font(.hudLabel(12))
                        .foregroundStyle(HUD.secondary)
                }
            }
            .toolbarBackground(HUD.chrome, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .onAppear { weightKilograms = nearestWeight(to: date) }
        // The label promises the nearest entry *to this date*, so it has to
        // follow the date picker rather than stay on the value from onAppear.
        .onChange(of: date) { _, newDate in
            weightKilograms = nearestWeight(to: newDate)
        }
        .photosPicker(
            isPresented: .init(
                get: { pickerPose != nil },
                set: { if !$0 { pickerPose = nil } }
            ),
            selection: $pickedItem,
            matching: .images
        )
        .onChange(of: pickedItem) { _, item in
            guard let item, let pose = posePendingPhoto else { return }
            pickedItem = nil
            posePendingPhoto = nil
            load(item, into: pose)
        }
        .fullScreenCover(item: $cameraPose) { pose in
            CameraPicker { image in
                if let image { images[pose] = image }
                cameraPose = nil
            }
            .ignoresSafeArea()
        }
    }

    // MARK: - Panels

    private var posesPanel: some View {
        HUDPanel(padding: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text("PHOTOS").hudSectionLabel()

                HStack(spacing: 10) {
                    ForEach(Pose.allCases) { pose in
                        poseWell(pose)
                    }
                }

                Text("STORED IN THE APP ONLY · NOT IN YOUR PHOTO LIBRARY")
                    .font(.hudLabel(10))
                    .tracking(1.2)
                    .foregroundStyle(HUD.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }

    private func poseWell(_ pose: Pose) -> some View {
        VStack(spacing: 6) {
            Color.clear
                .frame(height: 130)
                .frame(maxWidth: .infinity)
                .overlay {
                    if let image = images[pose] {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        BodySilhouette().padding(12)
                    }
                }
                .clipped()
                .background(HUD.panelRaised)
            .hudSurface(
                fill: HUD.panelRaised,
                stroke: images[pose] == nil ? HUD.border : HUD.accent,
                brackets: images[pose] != nil,
                radius: 12
            )

            Text(pose.label)
                .font(.hudLabel(10))
                .tracking(1.4)
                .foregroundStyle(images[pose] == nil ? HUD.secondary : HUD.primary)

            HStack(spacing: 4) {
                Button {
                    posePendingPhoto = pose
                    pickerPose = pose
                } label: {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 13))
                }
                .buttonStyle(HUDSmallIconButtonStyle())
                .accessibilityLabel("Pick \(pose.label) photo from library")

                Button {
                    cameraPose = pose
                } label: {
                    Image(systemName: "camera")
                        .font(.system(size: 13))
                }
                .buttonStyle(HUDSmallIconButtonStyle())
                .accessibilityLabel("Take \(pose.label) photo")

                if images[pose] != nil {
                    Button {
                        images[pose] = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(HUDSmallIconButtonStyle())
                    .accessibilityLabel("Remove \(pose.label) photo")
                }
            }
        }
    }

    private var detailsPanel: some View {
        HUDPanel(padding: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text("DETAILS").hudSectionLabel()

                HStack {
                    Text("DATE").hudRowLabel(12)
                    Spacer()
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
                .frame(minHeight: HUD.tapTarget)

                HUDDivider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WEIGHT").hudRowLabel(12)
                        Text(weightSourceNote).hudUnit()
                    }
                    Spacer()
                    Text(weightKilograms.map { String(format: "%.1f KG", $0) } ?? "NONE")
                        .font(.hudDisplay(20))
                        .monospacedDigit()
                        .foregroundStyle(HUD.accent)
                }
                .frame(minHeight: HUD.tapTarget)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }

    private var weightSourceNote: String {
        weightKilograms == nil ? "NO WEIGHT ON RECORD" : "NEAREST ENTRY TO THIS DATE"
    }

    // MARK: - Data

    /// Weight closest to the chosen check-in date, so the photo and the number
    /// describe the same day.
    private func nearestWeight(to target: Date) -> Double? {
        let entries = (try? context.fetch(FetchDescriptor<WeightEntry>())) ?? []
        return entries
            .min { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) }?
            .kilograms
    }

    private func load(_ item: PhotosPickerItem, into pose: Pose) {
        Task {
            guard
                let data = try? await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data)
            else { return }
            images[pose] = image
        }
    }

    private func save() {
        let checkIn = CheckIn(date: date, weightKilograms: weightKilograms)
        context.insert(checkIn)

        for pose in Pose.allCases {
            guard
                let image = images[pose],
                let fileName = PhotoStore.shared.save(image)
            else { continue }
            let photo = ProgressPhoto(pose: pose, fileName: fileName)
            context.insert(photo)
            photo.checkIn = checkIn
        }

        try? context.save()
        dismiss()
    }
}

/// Icon button sized for the pose wells, where 44pt would not fit three across.
private struct HUDSmallIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(HUD.primary)
            .frame(width: 34, height: 34)
            .background(configuration.isPressed ? HUD.track : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(HUD.border, lineWidth: 1)
            }
            // Full height for the tap target, but the width has to flex: a well
            // is only about a third of the screen, so three 44pt-wide buttons
            // would set a minimum the row cannot meet and would push the whole
            // panel — labels, details and all — off both edges. `contentShape`
            // comes after the frame so the grown area is what actually taps.
            .frame(maxWidth: .infinity, minHeight: HUD.tapTarget)
            .contentShape(.rect)
    }
}

/// `UIImagePickerController` wrapper — the camera has no SwiftUI equivalent.
///
/// Note the camera is unavailable in the simulator; the library picker is the
/// path that works there.
private struct CameraPicker: UIViewControllerRepresentable {
    let completion: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera)
            ? .camera
            : .photoLibrary
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let completion: (UIImage?) -> Void

        init(completion: @escaping (UIImage?) -> Void) {
            self.completion = completion
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            completion(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            completion(nil)
        }
    }
}
