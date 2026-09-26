#if DEBUG
import SwiftData
import SwiftUI

/// Renders `CompareView` as a tab root for `-openCompare`, so the screen can be
/// inspected without tapping through the gallery.
struct DebugCompareRoot: View {
    @Query(sort: \CheckIn.date, order: .reverse) private var checkIns: [CheckIn]

    var body: some View {
        if let first = checkIns.last, let last = checkIns.first, checkIns.count >= 2 {
            CompareView(earlier: first, later: last)
        } else {
            Text("NEED TWO CHECK-INS").hudSectionLabel()
        }
    }
}
#endif
