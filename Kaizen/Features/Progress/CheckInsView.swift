import SwiftData
import SwiftUI

/// Tab 3 — the check-in gallery, and the entry point to Compare.
///
/// Named `CheckInsView` rather than `ProgressView` to stay clear of SwiftUI's own
/// `ProgressView`.
struct CheckInsView: View {
    @Environment(\.modelContext) private var context

    @Query(sort: \CheckIn.date, order: .reverse) private var checkIns: [CheckIn]

    /// Persistent IDs of the two check-ins picked for comparison.
    @State private var selection: [PersistentIdentifier] = []
    @State private var showEditor = false
    @State private var pendingDeletion: CheckIn?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                selectionStatus

                if checkIns.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(checkIns) { checkIn in
                            CheckInCard(
                                checkIn: checkIn,
                                slot: slot(for: checkIn),
                                isLatest: checkIn == checkIns.first
                            ) {
                                toggle(checkIn)
                            }
                            .contextMenu {
                                Button("Delete check-in", systemImage: "trash", role: .destructive) {
                                    pendingDeletion = checkIn
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) { compareBar }
        .background(HUD.background)
        .navigationBarHidden(true)
        .onAppear {
            if LaunchOptions.shouldOpenEditor { showEditor = true }
        }
        .sheet(isPresented: $showEditor) {
            CheckInEditorView()
        }
        .confirmationDialog(
            "Delete this check-in?",
            isPresented: .init(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let pendingDeletion { delete(pendingDeletion) }
            }
            Button("Cancel", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("Its photos are removed from the app as well.")
        }
    }

    // MARK: - Header and bars

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("CHECK-INS").hudEyebrow()
                Text("PROGRESS").hudTitle()
            }
            Spacer()
            Button("+ CHECK-IN") { showEditor = true }
                .buttonStyle(HUDCompactFilledButtonStyle())
        }
        .padding(.horizontal, HUD.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(HUD.background)
    }

    private var selectionStatus: some View {
        HStack(spacing: 8) {
            Text(selection.count == 2 ? "READY TO COMPARE" : "SELECT 2 TO COMPARE")
                .hudRowLabel(11, color: HUD.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            HUDRule()
            Text("\(checkIns.count) \(checkIns.count == 1 ? "ENTRY" : "ENTRIES")")
                .hudRowLabel(11, color: HUD.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    @ViewBuilder
    private var compareBar: some View {
        if checkIns.count >= 2 {
            VStack(spacing: 0) {
                NavigationLink {
                    if let pair = selectedPair {
                        CompareView(earlier: pair.earlier, later: pair.later)
                    }
                } label: {
                    Text("COMPARE A / B")
                        .font(.hudDisplay(16))
                        .tracking(16 * 0.18)
                        .foregroundStyle(selection.count == 2 ? HUD.accent : HUD.dim)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .overlay {
                            RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous)
                                .strokeBorder(selection.count == 2 ? HUD.accent : HUD.border, lineWidth: 1)
                        }
                }
                .disabled(selection.count != 2)
                .padding(.horizontal, HUD.screenPadding)
                .padding(.vertical, 12)
            }
            .background(HUD.background)
        }
    }

    private var emptyState: some View {
        HUDPanel(padding: 28) {
            VStack(alignment: .leading, spacing: 10) {
                Text("NO CHECK-INS YET").hudRowLabel(13)
                Text("Add your first check-in to start a timeline. Photos stay in the app, never in your photo library.")
                    .font(.hudLabel(11, weight: .regular))
                    .foregroundStyle(HUD.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Selection

    /// `A` is always the earlier of the two, so Compare reads left-to-right in
    /// time regardless of tap order.
    private func slot(for checkIn: CheckIn) -> String? {
        guard let pair = selectedPair else {
            return selection.contains(checkIn.persistentModelID) ? "A" : nil
        }
        if checkIn == pair.earlier { return "A" }
        if checkIn == pair.later { return "B" }
        return nil
    }

    private var selectedPair: (earlier: CheckIn, later: CheckIn)? {
        guard selection.count == 2 else { return nil }
        let picked = checkIns.filter { selection.contains($0.persistentModelID) }
        guard picked.count == 2 else { return nil }
        let sorted = picked.sorted { $0.date < $1.date }
        return (sorted[0], sorted[1])
    }

    private func toggle(_ checkIn: CheckIn) {
        let id = checkIn.persistentModelID
        withAnimation(.easeOut(duration: 0.15)) {
            if let index = selection.firstIndex(of: id) {
                selection.remove(at: index)
            } else {
                // Keep at most two; the oldest pick drops out.
                if selection.count == 2 { selection.removeFirst() }
                selection.append(id)
            }
        }
    }

    private func delete(_ checkIn: CheckIn) {
        selection.removeAll { $0 == checkIn.persistentModelID }
        for photo in checkIn.photos {
            PhotoStore.shared.delete(fileName: photo.fileName)
        }
        context.delete(checkIn)
        try? context.save()
        pendingDeletion = nil
    }
}

/// One tile in the gallery.
private struct CheckInCard: View {
    let checkIn: CheckIn
    /// `"A"`, `"B"`, or `nil` when unselected.
    let slot: String?
    let isLatest: Bool
    let onTap: () -> Void

    private var isSelected: Bool { slot != nil }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                CheckInPhotoWell(fileName: checkIn.photo(for: .front)?.fileName, height: 176)
                    .background(HUD.panelRaised)
                .overlay(alignment: .bottomLeading) {
                    Text(posesLabel)
                        .font(.hudLabel(10))
                        .tracking(1.4)
                        .foregroundStyle(HUD.secondary)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)
                }
                .overlay(alignment: .topTrailing) {
                    if let slot {
                        Text(slot)
                            .font(.hudDisplay(14))
                            .foregroundStyle(HUD.background)
                            .frame(width: 26, height: 26)
                            .background(HUD.accent, in: .circle)
                            .padding(8)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(checkIn.date.hudDate)
                        .font(.hudLabel(12))
                        .tracking(1)
                        .foregroundStyle(HUD.primary)
                    Text(subtitle)
                        .font(.hudLabel(11, weight: .regular))
                        .foregroundStyle(HUD.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }
            .hudSurface(stroke: isSelected ? HUD.accent : HUD.border, brackets: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Check-in \(checkIn.date.formatted(date: .abbreviated, time: .omitted))")
        .accessibilityValue(slot.map { "selected as \($0)" } ?? "not selected")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var posesLabel: String {
        let poses = checkIn.capturedPoses
        guard !poses.isEmpty else { return "NO PHOTOS" }
        return poses.map(\.label).joined(separator: " · ")
    }

    private var subtitle: String {
        let weight = checkIn.weightKilograms.map { String(format: "%.1f KG", $0) } ?? "NO WEIGHT"
        return isLatest ? "\(weight) · LATEST" : weight
    }
}

/// Shorter filled button for the header, where 52pt would dominate.
struct HUDCompactFilledButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hudLabel(12, weight: .semibold))
            .tracking(12 * 0.14)
            .foregroundStyle(HUD.background)
            .padding(.horizontal, 14)
            .frame(height: HUD.tapTarget)
            .background(configuration.isPressed ? HUD.primary : HUD.accent)
            .clipShape(RoundedRectangle(cornerRadius: HUD.controlRadius, style: .continuous))
    }
}
