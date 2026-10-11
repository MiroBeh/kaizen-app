import Foundation

/// A row that holds its own place in a hand-made order.
///
/// Four models carry a `position`: `Routine`, `RoutineExercise`,
/// `SessionExercise` and `SetEntry`. All four follow the same rule — the values
/// are contiguous from zero, the only thing that sets them on a Routine or a
/// Routine Exercise is drag-to-reorder, and a delete renumbers the survivors so
/// no gap is ever stored.
protocol Positioned: AnyObject {
    var position: Int { get set }
}

extension Array where Element: Positioned {
    /// The rows in the user's order. SwiftData hands back a relationship
    /// unordered, so every read that shows rows to someone sorts here first.
    var inPositionOrder: [Element] { sorted { $0.position < $1.position } }
}

/// Renumbers rows `0, 1, 2 …` in the order given, which is what keeps the
/// stored positions contiguous after a delete or a drag.
func renumber(_ rows: [some Positioned]) {
    for (index, row) in rows.enumerated() where row.position != index {
        row.position = index
    }
}

/// Applies a SwiftUI `onMove` to rows that store their own order.
///
/// The move is done by hand rather than with `move(fromOffsets:toOffset:)`,
/// which SwiftUI rather than the standard library supplies — this layer stores
/// the order, and nothing here should need a view framework to work out what
/// the new one is.
func reposition(
    _ rows: [some Positioned],
    from source: IndexSet,
    to destination: Int
) {
    let ordered = rows.inPositionOrder
    let moving = source.sorted().filter { ordered.indices.contains($0) }
    guard !moving.isEmpty else { return }

    // `destination` is an insertion point in the *old* array, so it is counted
    // before the moved rows are lifted out of it.
    let insertion = destination - moving.filter { $0 < destination }.count
    var remaining = ordered.enumerated().filter { !source.contains($0.offset) }.map(\.element)
    remaining.insert(contentsOf: moving.map { ordered[$0] }, at: min(max(insertion, 0), remaining.count))
    renumber(remaining)
}
