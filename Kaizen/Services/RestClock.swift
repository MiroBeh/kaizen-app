import Foundation
import Observation

/// When the latest set of the Session in progress was ticked, from the logging
/// screen or the lock screen. Both surfaces count up from it: a reading, never a
/// target — no countdown, no alert, the same tone at 0:40 as at 9:00.
///
/// Held in memory, not in the store: `SetEntry` has no timestamp, and a rest
/// that is never shown again is not worth a schema version. The Live Activity
/// carries it too, which is how it survives the app being killed mid-Session.
@MainActor
@Observable
final class RestClock {
    static let shared = RestClock()

    private(set) var since: Date?
    @ObservationIgnored private var restored = false

    func ticked(at date: Date = .now) { since = date }

    /// A deleted set may be the one the clock counts from, and there is no
    /// timestamp to fall back to, so the clock stops until the next tick.
    func reset() { since = nil }

    /// Adopts the activity's time once per launch, when this process has none:
    /// after that the activity is only ever written from here.
    func restore(_ date: Date?) {
        guard !restored else { return }
        restored = true
        if since == nil { since = date }
    }
}
