import SwiftData
import SwiftUI

/// What `+ NEW ROUTINE` opens: building one from scratch on top, and the
/// Ready-made Routines below it.
struct NewRoutineView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Binding var path: [TrainRoute]

    @State private var groups: [ReadyMadeRoutines.Group] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                card(title: String(localized: "BUILD ONE"), caption: String(localized: "NAME IT, PICK THE EXERCISES, SET THE SETS")) {
                    let fresh = Routine(name: "", position: Routine.liveCount(in: context))
                    context.insert(fresh)
                    try? context.save()
                    // Swapped in for this screen rather than pushed over it, so
                    // the editor's back still lands on Train, as it always has.
                    path.removeLast()
                    path.append(.routine(fresh))
                }

                if !groups.isEmpty {
                    HStack(spacing: 8) {
                        Text("READY-MADE").hudSectionLabel()
                        HUDRule()
                    }
                    .padding(.top, 18)
                    .padding(.bottom, 2)

                    ForEach(groups, id: \.name) { group in
                        card(title: group.displayName.uppercased(), caption: Self.counts(of: group)) {
                            path.append(.readyMade(group))
                        }
                    }
                }
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.vertical, 14)
        }
        .scrollIndicators(.hidden)
        .background(HUD.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            ReadyMadeHeader(back: String(localized: "‹  TRAIN"), title: String(localized: "NEW ROUTINE")) { dismiss() }
        }
        .navigationBarHidden(true)
        .task { groups = (try? ReadyMadeRoutines.bundled().groups) ?? [] }
    }

    /// `3 ROUTINES · 15 EXERCISES`, the size of a group before you open it.
    private static func counts(of group: ReadyMadeRoutines.Group) -> String {
        let exercises = group.routines.reduce(0) { $0 + $1.exercises.count }
        return String(localized: "\(group.routines.count) ROUTINES") + " · " + String(localized: "\(exercises) EXERCISES")
    }

    private func card(title: String, caption: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.hudDisplay(17))
                        .foregroundStyle(HUD.accent)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(caption)
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(verbatim: "›")
                    .font(.hudDisplay(16))
                    .foregroundStyle(HUD.dim)
            }
            .frame(maxWidth: .infinity, minHeight: HUD.tapTarget, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .hudSurface(brackets: false, radius: 14)
    }
}

/// One ready-made group, read-only: every Routine in it with its exercises and
/// set counts. Nothing is saved until `ADD`.
struct ReadyMadeGroupView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let group: ReadyMadeRoutines.Group
    @Binding var path: [TrainRoute]

    /// The store's Exercises by slug, so the preview shows the user's names —
    /// and only the rows `add` will actually write.
    @State private var exercises: [String: Exercise] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(group.routines.enumerated()), id: \.offset) { _, routine in
                    routineCard(routine)
                }
            }
            .padding(.horizontal, HUD.screenPadding)
            .padding(.vertical, 14)
        }
        .scrollIndicators(.hidden)
        .background(HUD.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            ReadyMadeHeader(back: String(localized: "‹  NEW ROUTINE"), title: group.displayName.uppercased()) { dismiss() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(String(localized: "ADD \(group.routines.count) ROUTINES")) {
                ReadyMadeRoutines.add(group, in: context)
                path.removeAll()
            }
            .buttonStyle(HUDFilledButtonStyle())
            .padding(.horizontal, HUD.screenPadding)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(HUD.chrome)
            .overlay(alignment: .top) { HUDDivider() }
        }
        .navigationBarHidden(true)
        .task { exercises = ExerciseCatalog.exercisesBySlug(in: context) }
    }

    private func routineCard(_ routine: ReadyMadeRoutines.Routine) -> some View {
        let rows = routine.exercises.compactMap { row in exercises[row.catalogID].map { (name: $0.name, sets: row.sets) } }
        let sets = rows.reduce(0) { $0 + $1.sets }
        return HUDPanel(brackets: false, padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(routine.displayName.uppercased())
                        .font(.hudDisplay(17))
                        .foregroundStyle(HUD.accent)
                    // The same two numbers a Routine row on Train shows.
                    Text(String(localized: "\(rows.count) EXERCISES") + " · " + SessionCaption.setCount(sets))
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.secondary)
                }
                .accessibilityElement(children: .combine)

                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(row.name.uppercased())
                            .font(.hudLabel(12))
                            .foregroundStyle(HUD.primary)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        Text(SessionCaption.setCount(row.sets))
                            .font(.hudDisplay(13))
                            .foregroundStyle(HUD.accent)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// The back-and-title bar these two screens share, in the Routine editor's form.
private struct ReadyMadeHeader: View {
    let back: String
    let title: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Button(back, action: action)
                .font(.hudLabel(11))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
            Spacer(minLength: 12)
            Text(title)
                .font(.hudDisplay(22))
                .foregroundStyle(HUD.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }
}
