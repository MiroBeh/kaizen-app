import SwiftData
import SwiftUI

/// One exercise's own history, reached by tapping it inside a Session detail and
/// **nowhere else** — not the catalog, not the picker. If you want to know about
/// bench, you go and read your bench days.
///
/// It carries the sparkline of the top set per Session and the Personal Best,
/// and those two readouts live only here: never on the history list and never on
/// the logging screen. Neither suggests what to lift next — a Personal Best is a
/// readout of what happened, and the moment it recommends it has become the
/// progression this app does not do.
struct ExerciseHistoryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let exercise: Exercise

    var body: some View {
        let record = TrainingHistory(context: context).record(for: exercise)
        let series = record.topSets
        let best = record.personalBest
        let sessions = record.sessions

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name.uppercased())
                        .font(.hudDisplay(22))
                        .foregroundStyle(HUD.accent)
                    Text(exercise.muscleGroup.label)
                        .font(.hudLabel(9))
                        .foregroundStyle(HUD.secondary)
                }

                if sessions.isEmpty {
                    Text("Never performed. Nothing to read yet.")
                        .font(.footnote)
                        .foregroundStyle(HUD.secondary)
                } else {
                    readouts(best: best, series: series)
                    sessionList(sessions)
                }
            }
            .padding(HUD.screenPadding)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .background(HUD.background)
        .navigationBarHidden(true)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Button("‹  SESSION") { dismiss() }
                .font(.hudLabel(11))
                .foregroundStyle(HUD.secondary)
                .frame(minHeight: HUD.tapTarget)
            Spacer(minLength: 0)
            Text("EXERCISE HISTORY").hudSectionLabel()
        }
        .padding(.horizontal, HUD.screenPadding)
        .background(HUD.background)
        .overlay(alignment: .bottom) { HUDDivider() }
    }

    @ViewBuilder
    private func readouts(best: SetEntry?, series: [TrainingHistory.TopSet]) -> some View {
        HUDPanel {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("PERSONAL BEST").hudSectionLabel()
                        Text(best?.summary ?? "—").hudReadout(24)
                    }
                    Spacer(minLength: 0)
                    if let date = best?.sessionExercise?.session?.date {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("SET ON").hudSectionLabel()
                            Text(date.hudDate()).font(.hudLabel(11)).foregroundStyle(HUD.primary)
                        }
                    }
                }

                // The top set of each Session, oldest first. Loads only: an
                // exercise trained at bodyweight has no weight curve to draw,
                // and inventing one out of rep counts would plot two different
                // units on one line.
                let weights = series.compactMap { $0.entry.weightKilograms }
                if weights.count > 1 {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("TOP SET PER SESSION").hudSectionLabel()
                            HUDRule()
                        }
                        WeightSparkline(values: weights)
                            .frame(height: 48)
                    }
                } else {
                    Text(
                        weights.isEmpty
                            ? "No loaded sets — nothing to plot."
                            : "One session so far — a curve needs two."
                    )
                    .font(.footnote)
                    .foregroundStyle(HUD.tertiary)
                }
            }
        }
    }

    private func sessionList(_ sessions: [(session: Session, nodes: [SessionExercise])]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("EVERY SESSION").hudSectionLabel()
                HUDRule()
            }

            ForEach(sessions, id: \.session.persistentModelID) { row in
                HUDPanel(brackets: false, padding: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(row.session.date.hudDate())
                                .font(.hudLabel(11))
                                .foregroundStyle(HUD.primary)
                            Spacer(minLength: 0)
                            Text(SessionCaption.title(for: row.session))
                                .font(.hudLabel(9))
                                .foregroundStyle(HUD.secondary)
                                .lineLimit(1)
                        }

                        // One line per Session Exercise, so an exercise that
                        // appeared twice in one Session reads as two lines
                        // rather than as one long run of sets.
                        ForEach(Array(row.nodes.enumerated()), id: \.element.persistentModelID) { _, node in
                            Text(node.orderedSets.map(\.summary).joined(separator: "   "))
                                .font(.hudDisplay(14))
                                .foregroundStyle(HUD.accent)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                            if let note = node.note {
                                NoteLine(note: note)
                            }
                        }
                    }
                }
            }
        }
    }
}
