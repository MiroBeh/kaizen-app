/// The widget's half of the intents' writer. `LiveActivityIntent.perform` runs
/// in the app's process, so these are never called; the app's `WorkoutActivity`
/// is the real one. They exist so the shared intents compile here.
enum WorkoutActivity {
    static func step(weight: Bool, up: Bool) async {}
    static func log() async {}
    static func undo() async {}
}
