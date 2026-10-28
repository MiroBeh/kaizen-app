import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// Copying a ready-made group into the store, and the bundled file it comes
/// from. Like `CatalogTests`: fixture groups for behaviour, the real file for
/// drift.
@MainActor
@Suite("Ready-made Routines")
struct ReadyMadeRoutinesTests {

    private func group(_ routines: [(String, [(String, Int)])]) -> ReadyMadeRoutines.Group {
        ReadyMadeRoutines.Group(
            name: "Push / Pull",
            routines: routines.map { name, rows in
                ReadyMadeRoutines.Routine(
                    name: name,
                    exercises: rows.map { ReadyMadeRoutines.Row(catalogID: $0.0, sets: $0.1) }
                )
            }
        )
    }

    private var pushPull: ReadyMadeRoutines.Group {
        group([
            ("PPL · Push", [("barbell-bench-press", 4), ("overhead-press", 3)]),
            ("PPL · Pull", [("barbell-row", 5)]),
        ])
    }

    private func liveRoutines(in context: ModelContext) throws -> [Routine] {
        try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.deletedAt == nil }))
            .inPositionOrder
    }

    private func seedExercises(in context: ModelContext) {
        Fixture.exercise("Barbell Bench Press", catalogID: "barbell-bench-press", in: context)
        Fixture.exercise("Overhead Press", group: .shoulders, catalogID: "overhead-press", in: context)
        Fixture.exercise("Barbell Row", group: .back, catalogID: "barbell-row", in: context)
    }

    // MARK: - The add operation

    @Test("Routines are appended after the live ones, in the group's order, with contiguous positions")
    func appendsInOrder() throws {
        let context = try makeInMemoryContext()
        seedExercises(in: context)
        Fixture.routine("MINE", position: 0, in: context)

        ReadyMadeRoutines.add(pushPull, in: context)

        let routines = try liveRoutines(in: context)
        #expect(routines.map(\.name) == ["MINE", "PPL · PUSH", "PPL · PULL"])
        #expect(routines.map(\.position) == [0, 1, 2])
    }

    @Test("Tombstoned Routines don't count toward the positions")
    func tombstonesDoNotCount() throws {
        let context = try makeInMemoryContext()
        seedExercises(in: context)
        Fixture.routine("KEPT", position: 0, in: context)
        let gone = Fixture.routine("GONE", position: 1, in: context)
        gone.tombstone(in: context)

        ReadyMadeRoutines.add(pushPull, in: context)

        let routines = try liveRoutines(in: context)
        #expect(routines.map(\.name) == ["KEPT", "PPL · PUSH", "PPL · PULL"])
        #expect(routines.map(\.position) == [0, 1, 2])
    }

    @Test("Each row points at the store's Exercise with that slug, renamed or hidden, with its set count")
    func resolvesTheStoresExercise() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise("Flat Bench", catalogID: "barbell-bench-press", in: context)
        let press = Fixture.exercise("Overhead Press", catalogID: "overhead-press", hidden: true, in: context)

        ReadyMadeRoutines.add(group([("Push", [("barbell-bench-press", 4), ("overhead-press", 3)])]), in: context)

        let rows = try #require(try liveRoutines(in: context).first).orderedExercises
        #expect(rows.map(\.exercise) == [bench, press])
        #expect(rows.map(\.prescribedSets) == [4, 3])
        #expect(rows.map(\.position) == [0, 1])
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 2)
    }

    @Test("An unresolvable slug drops only that row")
    func dropsUnresolvableRows() throws {
        let context = try makeInMemoryContext()
        seedExercises(in: context)

        ReadyMadeRoutines.add(group([("Push", [("no-such-lift", 3), ("overhead-press", 3)])]), in: context)

        let rows = try #require(try liveRoutines(in: context).first).orderedExercises
        #expect(rows.map(\.exerciseName) == ["Overhead Press"])
        #expect(rows.map(\.position) == [0])
    }

    @Test("Adding the same group twice gives two copies")
    func addsTwice() throws {
        let context = try makeInMemoryContext()
        seedExercises(in: context)

        ReadyMadeRoutines.add(pushPull, in: context)
        ReadyMadeRoutines.add(pushPull, in: context)

        let routines = try liveRoutines(in: context)
        #expect(routines.map(\.name) == ["PPL · PUSH", "PPL · PULL", "PPL · PUSH", "PPL · PULL"])
        #expect(routines.map(\.position) == [0, 1, 2, 3])
    }

    // MARK: - The bundled file

    @Test("Every slug in the bundled file is in the bundled exercise catalog")
    func slugsExist() throws {
        let catalog = Set(try ExerciseCatalog.bundled().exercises.map(\.id))
        for group in try ReadyMadeRoutines.bundled().groups {
            for routine in group.routines {
                for row in routine.exercises {
                    #expect(catalog.contains(row.catalogID), "\(routine.name) names unknown \(row.catalogID)")
                }
            }
        }
    }

    /// Names are app content, keyed in the string catalog by their English
    /// text. `LocalizationTests` only sees keys that are in the catalog, so this
    /// is what catches a name added to the file and forgotten there.
    @Test("Every group and Routine name in the bundled file has a German translation")
    func namesTranslate() throws {
        let german = try #require(
            Bundle.main.path(forResource: "de", ofType: "lproj").flatMap(Bundle.init(path:))
        )
        let missing = "\u{0}missing"
        for group in try ReadyMadeRoutines.bundled().groups {
            for name in [group.name] + group.routines.map(\.name) {
                let value = german.localizedString(forKey: name, value: missing, table: nil)
                #expect(value != missing && !value.isEmpty, "no German for \"\(name)\"")
            }
        }
    }

    @Test("No group or Routine is empty, every set count is at least one, and group names are unique")
    func fileIsComplete() throws {
        let groups = try ReadyMadeRoutines.bundled().groups
        #expect(!groups.isEmpty)
        #expect(Set(groups.map(\.name)).count == groups.count)
        for group in groups {
            #expect(!group.routines.isEmpty, "\(group.name) is empty")
            for routine in group.routines {
                #expect(!routine.exercises.isEmpty, "\(routine.name) is empty")
                #expect(routine.exercises.allSatisfy { $0.sets >= 1 }, "\(routine.name) has a set count below one")
            }
        }
    }
}
