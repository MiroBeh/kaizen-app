import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// What a tick writes, and the rule underneath it: every number in a set was
/// typed into the field it is in. A Routine prescribes how many sets and nothing
/// else, so there is nothing for an untouched field to resolve to.
@Suite("Set draft")
struct SetDraftTests {

    @Test("An untouched row writes nothing — reps gate the set and nothing supplies them")
    func anUntouchedRowWritesNothing() {
        let draft = SetDraft()

        #expect(draft.resolved() == nil)
        #expect(draft.isReady == false)
        #expect(draft.preview == "—")
    }

    @Test("Typed reps and a typed weight are the whole of a set")
    func aTypedSet() throws {
        var draft = SetDraft()
        draft.type(reps: "8")
        draft.type(weight: "77.5")

        let resolved = try #require(draft.resolved())
        #expect(resolved.reps == 8)
        #expect(resolved.weightKilograms == 77.5)
        #expect(resolved.summary == "77.5 × 8")
        #expect(draft.preview == "77.5 × 8")
    }

    @Test("An empty weight field is a complete set meaning no external load")
    func anEmptyWeightIsBodyweight() throws {
        var draft = SetDraft()
        draft.type(reps: "10")

        let resolved = try #require(draft.resolved())
        #expect(resolved.reps == 10)
        #expect(resolved.weightKilograms == nil)
        #expect(resolved.summary == "BW × 10")
    }

    @Test("A typed zero means no external load rather than a stored zero")
    func aTypedZeroIsNoLoad() throws {
        var draft = SetDraft()
        draft.type(reps: "10")
        draft.type(weight: "0")

        let resolved = try #require(draft.resolved())
        #expect(resolved.weightKilograms == nil)
    }

    @Test("A weight with no reps beside it still writes nothing")
    func aWeightAloneIsNotASet() {
        var draft = SetDraft()
        draft.type(weight: "80")

        #expect(draft.resolved() == nil)
        #expect(draft.isReady == false)
    }

    @Test("Correcting a written set re-opens it holding its own numbers")
    func correctingASet() throws {
        let entry = SetEntry(position: 0, reps: 6, weightKilograms: 82.5)
        var draft = SetDraft(correcting: entry)

        #expect(draft.reps == "6")
        #expect(draft.weight == "82.5")

        let resolved = try #require(draft.resolved())
        #expect(resolved.reps == 6)
        #expect(resolved.weightKilograms == 82.5)

        // A bodyweight set re-opens as bodyweight and stays there: its weight
        // field is empty, which is the claim rather than the absence of one.
        let bodyweight = SetEntry(position: 1, reps: 10, weightKilograms: nil)
        draft = SetDraft(correcting: bodyweight)
        #expect(draft.weight == "")
        #expect(draft.resolved()?.weightKilograms == nil)
    }

    @Test("The fields keep only what their own rule accepts")
    func typingRules() {
        var draft = SetDraft()

        draft.type(reps: "8a")
        #expect(draft.reps == "8")
        draft.type(reps: "1234")
        #expect(draft.reps == "123")

        draft.type(weight: "77,5")
        #expect(draft.weight == "77,5", "a decimal comma is a legitimate keystroke on a German keypad")
        #expect(draft.resolved()?.weightKilograms == 77.5)

        draft.type(weight: "80.")
        #expect(draft.weight == "80.", "mid-type on the way to 80.5")
        draft.type(weight: "8..5")
        #expect(draft.weight == "8.")
    }

    @Test("A half-typed weight blocks the tick rather than writing something else")
    func anUnreadableWeightBlocksTheTick() {
        var draft = SetDraft()
        draft.type(reps: "8")
        // The field's own rule drops the keystroke that would not parse, so the
        // only way to hold "." is to bypass it — the resolution refuses anyway.
        draft.type(weight: ".")
        #expect(draft.weight == "")
        #expect(draft.isReady)
    }

    @MainActor
    @Test("A panel lays out the plan's rows, with no spare row waiting")
    func rowsFollowThePlan() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [])], in: context)
        let node = try #require(session.orderedExercises.first)
        node.prescribedSets = 3

        #expect(SessionRows.count(for: node) == 3)
        // `+ SET 4` adds a row; a plan is a plan and never a cap.
        #expect(SessionRows.count(for: node, extra: 1) == 4)

        for _ in 0..<5 {
            SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)
        }
        // Five written against a plan of three still shows all five.
        #expect(SessionRows.count(for: node) == 5)
    }

    @MainActor
    @Test("A prescribed set count says nothing about what goes in any of its rows")
    func thePlanConstrainsNoRow() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [])], in: context)
        let node = try #require(session.orderedExercises.first)
        node.prescribedSets = 3

        // Three rows, three different sets — which is why the plan holds no
        // weight and no rep count to begin with.
        SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 80), to: node, in: context)
        SessionLifecycle.log(SetValues(reps: 6, weightKilograms: 80), to: node, in: context)
        SessionLifecycle.log(SetValues(reps: 8, weightKilograms: 72.5), to: node, in: context)

        #expect(node.orderedSets.map(\.summary) == ["80 × 8", "80 × 6", "72.5 × 8"])
        #expect(node.prescribedSets == 3)
    }

    @MainActor
    @Test("An exercise with no plan opens with one row and grows a tap at a time")
    func rowsWithoutAPlan() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [])], in: context)
        let node = try #require(session.orderedExercises.first)

        // Nothing prescribed it, so there is no plan to have finished: one row.
        #expect(SessionRows.count(for: node) == 1)

        SessionLifecycle.log(SetValues(reps: 12, weightKilograms: nil), to: node, in: context)
        // And no spare row waiting afterwards — the next one is a `+ SET` away.
        #expect(SessionRows.count(for: node) == 1)
        #expect(SessionRows.count(for: node, extra: 1) == 2)

        // Writing the added row leaves no new one behind it: like a plan,
        // the extra rows sit on a fixed base, not on the sets written.
        SessionLifecycle.log(SetValues(reps: 10, weightKilograms: nil), to: node, in: context)
        #expect(SessionRows.count(for: node, extra: 1) == 2)
    }

    @Test("The reps rule reads a count, an empty field and a refusal apart")
    func repsInput() {
        #expect(SetRepsInput("8") == .reps(8))
        #expect(SetRepsInput("") == .empty)
        #expect(SetRepsInput("   ") == .empty)
        #expect(SetRepsInput("0") == .rejected, "a set of zero reps is not a set")
        #expect(SetRepsInput("-3") == .rejected)
        #expect(SetRepsInput("8.5") == .rejected)
        #expect(SetRepsInput("1000") == .rejected)
        #expect(SetRepsInput("999") == .reps(999))
        #expect(SetRepsInput("eight") == .rejected)
        #expect(SetRepsInput.sanitized("8½٣") == "8", "a digit Int(_:) cannot read never lands")
    }
}
