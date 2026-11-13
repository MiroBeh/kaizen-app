import ActivityKit
import Foundation
import SwiftData

/// Keeps the lock-screen Live Activity in step with the Session in progress, and
/// carries out its buttons.
///
/// The store stays the only truth: `sync` derives the activity from it, and the
/// buttons write through `SessionLifecycle` like the logging screen does. The
/// one thing held only in the activity is the stepper values for the row on
/// screen — a draft, which the store never holds either — and `RestClock`'s
/// time, which it gives back after the app is killed.
@MainActor
enum WorkoutActivity {
    typealias State = WorkoutActivityAttributes.ContentState

    private static var current: Activity<WorkoutActivityAttributes>? {
        Activity<WorkoutActivityAttributes>.activities.first
    }

    /// Nonisolated so the non-`Sendable` activity is read where it is updated
    /// and never crosses an actor.
    private nonisolated static func push(_ state: State) async {
        await Activity<WorkoutActivityAttributes>.activities.first?.update(ActivityContent(state: state, staleDate: nil))
    }

    /// Starts, updates or ends the activity to match the store. Starting only
    /// works with the app in the foreground, which is where a Session starts.
    ///
    /// `keepingUndo: false` after the exercises are reordered or removed: the
    /// undo finds its set by position, which may now be another exercise's.
    static func sync(in context: ModelContext, keepingUndo: Bool = true) async {
        guard let session = SessionLifecycle.inProgress(in: context) else {
            for activity in Activity<WorkoutActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return
        }
        if let old = current?.content.state { RestClock.shared.restore(old.restSince) }
        let history = TrainingHistory(context: context)
        if let activity = current {
            var state = state(for: session, history: history, keeping: activity.content.state)
            if !keepingUndo { state.logged = nil }
            await push(state)
        } else {
            let attributes = WorkoutActivityAttributes(routineName: session.routine?.name ?? String(localized: "SESSION"))
            let state = state(for: session, history: history, keeping: nil)
            // Throws when Live Activities are off in Settings: then there is none.
            _ = try? Activity.request(attributes: attributes, content: ActivityContent(state: state, staleDate: nil))
        }
    }

    /// The activity's state for a Session: its Open Row, starting where
    /// `LastTime.start` says, as the logging screen does.
    static func state(for session: Session, history: TrainingHistory, keeping old: State?) -> State {
        guard let node = session.orderedExercises.first(where: { $0.sets.count < SessionRows.count(for: $0) }) else {
            return State(row: nil, exerciseName: String(localized: "ALL SETS LOGGED"), setLabel: String(localized: "DONE"), logged: old?.row == nil ? old?.logged : nil, restSince: RestClock.shared.since)
        }
        let row = WorkoutActivityAttributes.Row(exercise: node.position, set: node.sets.count + 1)
        let lastTime = node.exercise.flatMap { history.lastTime(for: $0, in: session.routine) }
        let lined = lastTime?.set(lining: row.set)
        let exerciseName = node.exerciseName.uppercased()
        // Positions renumber when an exercise is removed, so the same row can
        // now be a different exercise: then nothing on screen carries over.
        let sameRow = old.map { $0.row == row && $0.exerciseName == exerciseName } ?? false

        var state = State(
            row: row,
            exerciseName: exerciseName,
            setLabel: node.prescribedSets.map { String(localized: "SET \(row.set)/\($0)") } ?? String(localized: "SET \(row.set)"),
            lastTime: lined?.summary,
            // A row the app moved on to was not logged here: nothing to undo.
            logged: sameRow ? old?.logged : nil,
            restSince: RestClock.shared.since
        )
        if let old, sameRow {
            state.weightKilograms = old.weightKilograms
            state.reps = old.reps
            state.weightTouched = old.weightTouched
            state.repsTouched = old.repsTouched
        } else if let start = TrainingHistory.LastTime.start(row: row.set, lastTime: lastTime, done: node.orderedSets) {
            state.weightKilograms = start.weightKilograms
            state.reps = start.reps
        }
        return state
    }

    // MARK: - The buttons

    static func step(weight: Bool, up: Bool) async {
        guard let activity = current else { return }
        var state = activity.content.state
        if weight {
            let kilograms = max(0, (state.weightKilograms ?? 0) + (up ? 2.5 : -2.5))
            // Zero is no external load, the same as the logging screen's field.
            state.weightKilograms = kilograms == 0 ? nil : kilograms
            state.weightTouched = true
        } else {
            state.reps = max(1, (state.reps ?? 0) + (up ? 1 : -1))
            state.repsTouched = true
        }
        await push(state)
    }

    static func log() async {
        let context = ModelStore.shared.container.mainContext
        guard
            let activity = current,
            let row = activity.content.state.row,
            let reps = activity.content.state.reps,
            let session = SessionLifecycle.inProgress(in: context),
            // The row on screen must still be the Open Row: the app may have
            // moved on since the lock screen was last drawn.
            let node = session.orderedExercises.first(where: { $0.position == row.exercise }),
            node.sets.count + 1 == row.set
        else {
            await sync(in: context)
            return
        }
        let values = SetValues(reps: reps, weightKilograms: activity.content.state.weightKilograms)
        SessionLifecycle.log(values, to: node, in: context)

        var state = state(for: session, history: TrainingHistory(context: context), keeping: activity.content.state)
        state.logged = WorkoutActivityAttributes.Logged(summary: values.summary, exercise: node.position)
        await push(state)
    }

    /// Deletes the set the lock screen just logged and hands its numbers back,
    /// as un-ticking does on the logging screen.
    static func undo() async {
        let context = ModelStore.shared.container.mainContext
        guard
            let activity = current,
            let logged = activity.content.state.logged,
            let session = SessionLifecycle.inProgress(in: context),
            let node = session.orderedExercises.first(where: { $0.position == logged.exercise }),
            let entry = node.orderedSets.last
        else { return }
        let returned = SetValues(reps: entry.reps, weightKilograms: entry.weightKilograms)
        SessionLifecycle.delete(entry, in: context)

        var state = state(for: session, history: TrainingHistory(context: context), keeping: nil)
        state.weightKilograms = returned.weightKilograms
        state.reps = returned.reps
        state.weightTouched = true
        state.repsTouched = true
        state.logged = nil
        await push(state)
    }
}
