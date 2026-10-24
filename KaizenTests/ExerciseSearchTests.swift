import Foundation
import Testing

@testable import Kaizen

/// What the picker's search field matches, which is the only cut in the app
/// that reaches across the six Muscle Group sections.
@Suite("Exercise search")
struct ExerciseSearchTests {

    @Test("Nothing typed matches everything, and is its own state")
    func emptyQuery() {
        let search = ExerciseSearch("   ")
        #expect(search.isEmpty)
        #expect(search.matches("Barbell Bench Press"))
    }

    @Test("A word start matches, anywhere in the name")
    func matchesAnyWordStart() {
        let search = ExerciseSearch("bench")
        #expect(search.matches("Barbell Bench Press"))
        #expect(search.matches("Bench Dip"))
        // The cut the sections cannot make: chest and arms in one list.
        #expect(search.matches("Close-Grip Bench Press"))
    }

    @Test("The middle of a word is not a match")
    func doesNotMatchMidWord() {
        #expect(ExerciseSearch("ench").matches("Barbell Bench Press") == false)
        #expect(ExerciseSearch("ress").matches("Overhead Press") == false)
    }

    @Test("Case is ignored in both directions")
    func ignoresCase() {
        #expect(ExerciseSearch("BENCH").matches("Barbell Bench Press"))
        #expect(ExerciseSearch("bench").matches("BARBELL BENCH PRESS"))
    }

    @Test("A hyphen is a word break, because the catalog is full of them")
    func hyphensSplitWords() {
        #expect(ExerciseSearch("grip").matches("Close-Grip Bench Press"))
        #expect(ExerciseSearch("bar").matches("T-Bar Row"))
        #expect(ExerciseSearch("up").matches("Push-Up"))
    }

    @Test("Every word typed has to match one, so typing more narrows")
    func allWordsMustMatch() {
        let search = ExerciseSearch("inc dumb")
        #expect(search.matches("Incline Dumbbell Bench Press"))
        #expect(search.matches("Dumbbell Bench Press") == false)
        #expect(search.matches("Incline Barbell Bench Press") == false)
    }

    @Test("Words match in any order")
    func orderDoesNotMatter() {
        #expect(ExerciseSearch("press bench").matches("Barbell Bench Press"))
    }

    @Test("A query matching nothing is a real answer, not an error")
    func noMatch() {
        let search = ExerciseSearch("zercher")
        #expect(search.isEmpty == false)
        #expect(search.matches("Back Squat") == false)
    }

    @Test("ROW collects every row, which is a thing one section cannot")
    func matchesAcrossTheCatalog() {
        let search = ExerciseSearch("row")
        let rows = [
            "Barbell Row", "Dumbbell Row", "Chest-Supported Row",
            "T-Bar Row", "Seated Cable Row",
        ]
        #expect(rows.allSatisfy(search.matches))
        #expect(search.matches("Ab Wheel Rollout") == false)
    }
}
