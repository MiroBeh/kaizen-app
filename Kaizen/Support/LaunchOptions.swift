import Foundation

/// Debug-only launch switches, for jumping straight to a screen while
/// iterating on it (`-startTab progress`) or re-seeding demo content
/// (`-resetData`). Compiled out of release builds.
enum LaunchOptions {
    static var startTab: AppTab? {
        #if DEBUG
        guard let raw = value(for: "-startTab") else { return nil }
        return AppTab(rawValue: raw.lowercased())
        #else
        return nil
        #endif
    }

    /// Opens Compare on the oldest and newest check-ins, so the screen can be
    /// reached without tapping through the gallery.
    static var shouldOpenCompare: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-openCompare")
        #else
        return false
        #endif
    }

    /// Opens the new-check-in sheet straight away.
    static var shouldOpenEditor: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-openEditor")
        #else
        return false
        #endif
    }

    static var shouldResetData: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-resetData")
        #else
        return false
        #endif
    }

    private static func value(for flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard
            let index = arguments.firstIndex(of: flag),
            index + 1 < arguments.count
        else { return nil }
        return arguments[index + 1]
    }
}
