import ActivityKit
import AppIntents
import Foundation

/// The lock-screen Live Activity for the Session in progress: its Open Row, with
/// steppers and a tick, so a set can be logged without unlocking the phone.
///
/// Compiled into the app and the widget extension. The widget only draws this
/// state; every write happens in the app, see `WorkoutActivity`.
///
/// A deliberate exception to "every number in a field was typed": the steppers
/// start from a set already lifted and the tick logs them as shown. See
/// [ADR 0005](../docs/adr/0005-the-lock-screen-logs-from-a-suggestion.md).
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// The Open Row this state is about, so a sync from the app keeps the
        /// stepper values while the row stays the same.
        var row: Row?
        var exerciseName: String
        /// `SET 3/4`, or `SET 2` for an exercise with no plan.
        var setLabel: String
        /// `nil` is no external load, as on a Set Entry.
        var weightKilograms: Double?
        /// `nil` only when there is nothing to start from; the tick is then off.
        var reps: Int?
        /// Untouched values are drawn dim: a suggestion, not yet the user's.
        var weightTouched = false
        var repsTouched = false
        /// The Last Time set the row lines up with, e.g. `80 × 8`.
        var lastTime: String?
        /// The set logged from the lock screen, for `UNDO`.
        var logged: Logged?
        /// `RestClock.since`: the latest tick on either surface. Also where the
        /// clock survives the app being killed.
        var restSince: Date?

        /// `nil` row: every planned set is written.
        var isComplete: Bool { row == nil }
    }

    struct Row: Codable, Hashable {
        /// The Session Exercise's position, and the 1-based row in it.
        var exercise: Int
        var set: Int
    }

    struct Logged: Codable, Hashable {
        var summary: String
        var exercise: Int
    }

    var routineName: String
}

// MARK: - The buttons

// `LiveActivityIntent.perform` runs in the app's process, never the widget's,
// so `WorkoutActivity` is the app's writer there and a no-op stub in the widget.

struct StepSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Adjust set"
    static let isDiscoverable = false

    @Parameter(title: "Weight") var weight: Bool
    @Parameter(title: "Up") var up: Bool

    init() {}

    init(weight: Bool, up: Bool) {
        self.weight = weight
        self.up = up
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await WorkoutActivity.step(weight: weight, up: up)
        return .result()
    }
}

struct LogSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log set"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await WorkoutActivity.log()
        return .result()
    }
}

struct UndoSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Undo set"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await WorkoutActivity.undo()
        return .result()
    }
}
