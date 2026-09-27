import Foundation

/// Debug-only launch switches, for jumping straight to a screen while
/// iterating on it (`-startTab progress`) or re-seeding demo content
/// (`-seedSampleData`). Compiled out of release builds.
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
        flag("-openCompare")
    }

    /// Opens the new-check-in sheet straight away.
    static var shouldOpenEditor: Bool {
        flag("-openEditor")
    }

    /// Whether to seed the 120-day demo history into an empty store.
    ///
    /// Off on a real device. The whole point of running this on a phone is to
    /// see one's *own* weigh-ins and photos, and fabricated entries would sit in
    /// the same store as the real ones, drag every trend and average with them,
    /// and be indistinguishable a month later. The simulator still seeds, so
    /// design work keeps its content, and `-seedSampleData` asks for it
    /// explicitly anywhere.
    static var shouldSeedSampleData: Bool {
        #if DEBUG
        if flag("-seedSampleData") { return true }
        if flag("-noSampleData") { return false }
        return isSimulator
        #else
        return false
        #endif
    }

    /// Wipes the store and re-seeds.
    ///
    /// On a device this is the one switch that can destroy real data, and a
    /// leftover argument in an Xcode scheme is easy to forget about — so on a
    /// device it also demands `-resetDataForce`.
    static var shouldResetData: Bool {
        #if DEBUG
        guard flag("-resetData") else { return false }
        return isSimulator || flag("-resetDataForce")
        #else
        return false
        #endif
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    private static func flag(_ name: String) -> Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(name)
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
