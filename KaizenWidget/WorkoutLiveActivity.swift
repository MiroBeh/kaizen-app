import ActivityKit
import SwiftUI
import WidgetKit

@main
struct KaizenWidgets: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
    }
}

/// The Session in progress on the lock screen, the Always-On Display and the
/// Dynamic Island. Draws `WorkoutActivityAttributes.ContentState` and nothing
/// else; the buttons are intents the app carries out.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            // Pinned at the default text size: a Live Activity has a fixed
            // height, and the app's fonts now follow Dynamic Type.
            LockScreenView(routine: context.attributes.routineName, state: context.state)
                .dynamicTypeSize(.large)
                .activityBackgroundTint(HUD.panel)
                .activitySystemActionForegroundColor(HUD.accent)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(state.exerciseName).hudRowLabel(13, color: HUD.accent).lineLimit(1)
                        .dynamicTypeSize(.large)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.setLabel).hudRowLabel(11, color: HUD.secondary)
                        .dynamicTypeSize(.large)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !state.isComplete { SetControls(state: state).dynamicTypeSize(.large) }
                }
            } compactLeading: {
                // The number alone: `SET 2/4` and `SATZ 2/4` both end in it.
                Text(state.setLabel.split(separator: " ").last.map(String.init) ?? state.setLabel).hudReadout(13)
                    .dynamicTypeSize(.large)
            } compactTrailing: {
                Text(state.summary).hudReadout(13).dynamicTypeSize(.large)
            } minimal: {
                Text(verbatim: state.row.map { "\($0.set)" } ?? "✓").hudReadout(13).dynamicTypeSize(.large)
            }
        }
    }
}

private struct LockScreenView: View {
    let routine: String
    let state: WorkoutActivityAttributes.ContentState
    /// The Always-On Display: buttons need a wake first, so it is a readout.
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("KAIZEN · \(routine.uppercased())").hudSectionLabel()
                Spacer()
                if let since = state.restSince {
                    Text("REST ").hudSectionLabel() + Text(since, style: .timer).hudSectionLabel(HUD.primary)
                } else {
                    Text(state.setLabel).hudSectionLabel()
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(state.exerciseName).hudRowLabel(16, color: HUD.accent).lineLimit(1)
                Spacer()
                if let lastTime = state.lastTime {
                    Text("LAST \(lastTime)").hudRowLabel(11, color: HUD.secondary)
                }
            }
            if state.isComplete {
                Text("Open Kaizen to finish the session.").hudRowLabel(11, color: HUD.secondary)
            } else if isLuminanceReduced {
                Text(state.summary).hudReadout(30, color: HUD.primary)
            } else {
                SetControls(state: state)
            }
            if let logged = state.logged, !isLuminanceReduced {
                HStack {
                    Text("LOGGED \(logged.summary)").hudRowLabel(11, color: HUD.secondary)
                    Spacer()
                    Button(intent: UndoSetIntent()) {
                        Text("UNDO").hudRowLabel(11, color: HUD.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
    }
}

/// Two steppers and the tick, as on the logging screen's open row.
private struct SetControls: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            stepper(weight: true, value: state.weightText, unit: "KG", touched: state.weightTouched)
            stepper(weight: false, value: state.reps.map(String.init) ?? "—", unit: "REPS", touched: state.repsTouched)
            Button(intent: LogSetIntent()) {
                Text(verbatim: "✓").font(.hudDisplay(20)).foregroundStyle(HUD.background)
                    .frame(width: 52, height: 48)
                    .background(state.reps == nil ? HUD.placeholder : HUD.accent, in: RoundedRectangle(cornerRadius: HUD.controlRadius))
            }
            .buttonStyle(.plain)
            .disabled(state.reps == nil)
            .accessibilityLabel("Log \(state.summary)")
        }
    }

    private func stepper(weight: Bool, value: String, unit: LocalizedStringResource, touched: Bool) -> some View {
        HStack(spacing: 0) {
            Button(intent: StepSetIntent(weight: weight, up: false)) { glyph("−") }
                .buttonStyle(.plain)
                .accessibilityLabel(weight ? "Less weight" : "Fewer reps")
            VStack(spacing: 2) {
                Text(value).hudReadout(19, color: touched ? HUD.accent : HUD.secondary)
                Text(unit).hudRowLabel(8, color: HUD.secondary)
            }
            .frame(maxWidth: .infinity)
            Button(intent: StepSetIntent(weight: weight, up: true)) { glyph("+") }
                .buttonStyle(.plain)
                .accessibilityLabel(weight ? "More weight" : "More reps")
        }
        .frame(height: 48)
        .background(HUD.panelRaised, in: RoundedRectangle(cornerRadius: HUD.controlRadius))
    }

    private func glyph(_ text: String) -> some View {
        Text(text).font(.hudDisplay(20)).foregroundStyle(HUD.secondary)
            .frame(width: 34, height: 48)
            .contentShape(.rect)
    }
}

private extension WorkoutActivityAttributes.ContentState {
    /// `BW` only for a real bodyweight set: one stepped down to zero, or a
    /// start taken from a logged set. With nothing to start from it is empty.
    var weightText: String {
        weightKilograms?.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")))
            ?? (weightTouched || reps != nil ? String(localized: "BW", comment: "Body weight: a set with no external load") : "—")
    }

    /// `80 × 8`, in the words a written set uses.
    var summary: String { isComplete ? "✓" : "\(weightText) × \(reps.map(String.init) ?? "—")" }
}
