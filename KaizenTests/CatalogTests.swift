import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The seeder, and the bundled file it reads.
///
/// Half of this suite is about the file rather than the code: the format has
/// three fields and the seeder reads all three, so a fourth creeping back in —
/// `equipment`, `introducedIn` — is a drift this is here to catch.
@MainActor
@Suite("Exercise catalog")
struct CatalogTests {

    /// Two entries and a version, so a test can say what a bump does without
    /// depending on the 70 real ones.
    private func catalog(
        version: Int,
        _ entries: [(id: String, name: String, group: String)]
    ) -> ExerciseCatalog.Bundled {
        ExerciseCatalog.Bundled(
            catalogVersion: version,
            exercises: entries.map { ExerciseCatalog.Entry(id: $0.id, name: $0.name, muscleGroup: $0.group) }
        )
    }

    private var versionOne: ExerciseCatalog.Bundled {
        catalog(version: 1, [
            (id: "barbell-bench-press", name: "Barbell Bench Press", group: "chest"),
            (id: "seated-cable-row", name: "Seated Cable Row", group: "back"),
        ])
    }

    private var versionTwo: ExerciseCatalog.Bundled {
        catalog(version: 2, [
            (id: "barbell-bench-press", name: "Barbell Bench Press", group: "chest"),
            (id: "seated-cable-row", name: "Seated Cable Row", group: "back"),
            (id: "pec-deck", name: "Pec Deck", group: "chest"),
        ])
    }

    // MARK: - The seeder

    @Test("Seeding an empty store inserts every entry in the bundled file")
    func seedsTheBundledFile() throws {
        let context = try makeInMemoryContext()
        let bundled = try ExerciseCatalog.bundled()

        ExerciseCatalog.seedIfNeeded(in: context, catalog: bundled)

        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == bundled.exercises.count)
        #expect(CatalogSeedState.current(in: context).seededCatalogVersion == bundled.catalogVersion)
        // Every seeded row carries its slug, so none of them reads as custom.
        let seeded = try context.fetch(FetchDescriptor<Exercise>())
        #expect(seeded.allSatisfy { !$0.isCustom })
    }

    @Test("Seeding twice inserts nothing the second time")
    func seedingIsIdempotent() throws {
        let context = try makeInMemoryContext()

        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)
        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)
        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)

        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 2)
    }

    @Test("A bump inserts only the entries whose id is absent")
    func aBumpAddsRatherThanReconciles() throws {
        let context = try makeInMemoryContext()
        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)

        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionTwo)

        let names = try context.fetch(FetchDescriptor<Exercise>()).map(\.name).sorted()
        #expect(names == ["Barbell Bench Press", "Pec Deck", "Seated Cable Row"])
        #expect(CatalogSeedState.current(in: context).seededCatalogVersion == 2)
    }

    @Test("A hidden catalog row is not reinserted by a bump, it comes back")
    func aHiddenRowBlocksItsOwnReinsertion() throws {
        let context = try makeInMemoryContext()
        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)
        let bench = try #require(
            try context.fetch(FetchDescriptor<Exercise>()).first { $0.catalogID == "barbell-bench-press" }
        )
        bench.hiddenAt = Fixture.date(daysAgo: 2)
        try context.save()

        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionTwo)

        let benches = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.catalogID == "barbell-bench-press" }
        #expect(benches.count == 1)
        #expect(benches.first?.isHidden == false)
    }

    @Test("A bump keeps the user's group, and the name follows the catalog")
    func aBumpNeverRewritesASeededRowsGroup() throws {
        let context = try makeInMemoryContext()
        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)
        let row = try #require(
            try context.fetch(FetchDescriptor<Exercise>()).first { $0.catalogID == "seated-cable-row" }
        )
        row.name = "Cable Row (wide)"
        row.muscleGroup = .arms
        try context.save()

        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionTwo)

        #expect(row.name == "Seated Cable Row")
        #expect(row.muscleGroup == .arms)
    }

    @Test("A row is named in the seeding language, falling back to the English name")
    func seedsTheLocalizedName() throws {
        let context = try makeInMemoryContext()
        var catalog = versionTwo
        catalog.exercises[2].localizedNames = ["de": "Butterfly-Maschine"]

        ExerciseCatalog.seedIfNeeded(in: context, catalog: catalog, language: "de")

        let names = try context.fetch(FetchDescriptor<Exercise>()).map(\.name).sorted()
        #expect(names == ["Barbell Bench Press", "Butterfly-Maschine", "Seated Cable Row"])
    }

    @Test("Every launch names a catalog row from the current file and language")
    func namesFollowTheFileAndLanguage() throws {
        let context = try makeInMemoryContext()
        var catalog = versionTwo
        catalog.exercises[2].localizedNames = ["de": "Butterfly-Maschine"]
        ExerciseCatalog.seedIfNeeded(in: context, catalog: catalog, language: "en")
        func names() throws -> [String] { try context.fetch(FetchDescriptor<Exercise>()).map(\.name).sorted() }

        ExerciseCatalog.seedIfNeeded(in: context, catalog: catalog, language: "de")
        #expect(try names() == ["Barbell Bench Press", "Butterfly-Maschine", "Seated Cable Row"])

        // A translation dropped from the file falls back to the English name.
        catalog.exercises[2].localizedNames = nil
        ExerciseCatalog.seedIfNeeded(in: context, catalog: catalog, language: "de")
        #expect(try names() == ["Barbell Bench Press", "Pec Deck", "Seated Cable Row"])
    }

    @Test("A user-created exercise is never mistaken for a catalog row")
    func customRowsAreLeftAlone() throws {
        let context = try makeInMemoryContext()
        let mine = Fixture.exercise("Sandbag Carry", group: .core, catalogID: nil, in: context)
        ExerciseCatalog.seedIfNeeded(in: context, catalog: versionOne)

        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 3)
        #expect(mine.isCustom)
    }

    // MARK: - The bundled file

    @Test("Every id in the bundled file is unique")
    func idsAreUnique() throws {
        let ids = try ExerciseCatalog.bundled().exercises.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test("Every muscleGroup parses to one of the six")
    func groupsParse() throws {
        for entry in try ExerciseCatalog.bundled().exercises {
            #expect(MuscleGroup(rawValue: entry.muscleGroup) != nil, "\(entry.id) has group \(entry.muscleGroup)")
        }
    }

    @Test("The file carries only the keys the seeder reads")
    func noFieldTheSeederIgnores() throws {
        let url = try #require(ExerciseCatalog.bundledURL)
        let raw = try JSONSerialization.jsonObject(with: try Data(contentsOf: url))
        let root = try #require(raw as? [String: Any])

        #expect(Set(root.keys) == ["catalogVersion", "exercises"])
        let entries = try #require(root["exercises"] as? [[String: Any]])
        for entry in entries {
            // `equipment` and `introducedIn` were both proposed and both
            // dropped; this is what stops either coming back unread.
            #expect(
                Set(entry.keys).subtracting(["localizedNames"]) == ["id", "name", "muscleGroup"],
                "unexpected keys: \(entry.keys)"
            )
        }
    }

    @Test("The entry count stays inside the bound the picker was sized for")
    func curationStaysInBounds() throws {
        let bundled = try ExerciseCatalog.bundled()
        #expect((60...85).contains(bundled.exercises.count), "\(bundled.exercises.count) entries")

        // Every group has to be worth a section: a group with two entries in it
        // reads as an unfinished catalog rather than as a short list.
        for group in MuscleGroup.allCases {
            let count = bundled.exercises.filter { $0.muscleGroup == group.rawValue }.count
            #expect(count >= 6, "\(group.rawValue) has \(count) entries")
        }
    }

    @Test("Ids are slugs, and names are not shouted in the file")
    func namesAndIdsFollowTheHouseConvention() throws {
        for entry in try ExerciseCatalog.bundled().exercises {
            #expect(
                entry.id.allSatisfy { $0.isLowercase || $0.isNumber || $0 == "-" },
                "\(entry.id) is not a lower-case slug"
            )
            #expect(entry.name.uppercased() != entry.name, "\(entry.name) is pre-shouted; the HUD does its own casing")
            #expect(entry.name.trimmingCharacters(in: .whitespaces) == entry.name)
        }
    }
}
