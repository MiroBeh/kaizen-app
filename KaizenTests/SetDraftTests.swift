import Foundation
import SwiftData
import Testing

@testable import Kaizen

/// The Ghost, and the two flags that record who chose each number.
@Suite("Set draft")
struct SetDraftTests {

    private let bench = Prescription(sets: 3, reps: 8, weightKilograms: 80)
    private let pullUp = Prescription(sets: 3, reps: 8)

    @Test("Ticking an untouched row writes the plan's numbers, and says they are the plan's")
    func theGhostGoesInUntouched() throws {
        let resolved = try #require(SetDraft().resolved(against: bench))

        #expect(resolved.reps == 8)
        #expect(resolved.weightKilograms == 80)
        #expect(resolved.repsFromPrescription)
        #expect(resolved.weightFromPrescription)
        #expect(resolved.summary == "80 × 8")
    }

    @Test("A typed number is the user's, and only that field's flag comes off")
    func typingClearsTheFlag() throws {
        var draft = SetDraft()
        draft.type(weight: "77.5")

        let resolved = try #require(draft.resolved(against: bench))
        #expect(resolved.weightKilograms == 77.5)
        #expect(resolved.weightFromPrescription == false)
        // Reps were still left to the plan.
        #expect(resolved.reps == 8)
        #expect(resolved.repsFromPrescription)
    }

    @Test("Clearing a field that had a Ghost in it is a decision, not an absence")
    func clearingAFieldIsNotTheGhost() throws {
        var draft = SetDraft()
        draft.type(reps: "6")
        draft.type(reps: "")

        let resolved = try #require(draft.resolved(against: bench))
        // The plan still supplies the number — there is nothing else to write —
        // but it is no longer true that nobody chose it.
        #expect(resolved.reps == 8)
        #expect(resolved.repsFromPrescription == false)
    }

    @Test("BW is a claim of no load, and never reads as the plan's")
    func bodyweightIsSaidOutLoud() throws {
        var draft = SetDraft()
        draft.toggleNoLoad()

        let resolved = try #require(draft.resolved(against: bench))
        #expect(resolved.weightKilograms == nil)
        #expect(resolved.weightFromPrescription == false)
        #expect(resolved.summary == "BW × 8")

        // And it comes off again by typing a weight.
        draft.type(weight: "80")
        #expect(draft.declaredNoLoad == false)
        #expect(draft.resolved(against: bench)?.weightKilograms == 80)
    }

    @Test("A typed zero means no external load rather than a stored zero")
    func aTypedZeroIsNoLoad() throws {
        var draft = SetDraft()
        draft.type(weight: "0")

        let resolved = try #require(draft.resolved(against: bench))
        #expect(resolved.weightKilograms == nil)
        #expect(resolved.weightFromPrescription == false)
    }

    @Test("A plan that prescribes no load ghosts the absence as well as the reps")
    func aPrescribedBodyweightSet() throws {
        let resolved = try #require(SetDraft().resolved(against: pullUp))

        #expect(resolved.reps == 8)
        #expect(resolved.weightKilograms == nil)
        #expect(resolved.repsFromPrescription)
        #expect(resolved.weightFromPrescription)
        #expect(resolved.summary == "BW × 8")
        // There is no load to escape from, so no `BW` control is offered.
        #expect(SetDraft.offersNoLoad(for: pullUp) == false)
        #expect(SetDraft.offersNoLoad(for: bench))
        #expect(SetDraft.offersNoLoad(for: nil) == false)
    }

    @Test("With no plan there is no Ghost, so both flags are always false")
    func noPlanMeansNoGhost() throws {
        #expect(SetDraft().resolved(against: nil) == nil, "reps gate the set, and nothing supplies them")

        var draft = SetDraft()
        draft.type(reps: "12")

        let resolved = try #require(draft.resolved(against: nil))
        #expect(resolved.reps == 12)
        // The empty weight field is a complete Set Entry meaning no load, and
        // without a Ghost, not typing is the user's own claim.
        #expect(resolved.weightKilograms == nil)
        #expect(resolved.repsFromPrescription == false)
        #expect(resolved.weightFromPrescription == false)
    }

    @Test("A half-typed weight blocks the tick rather than writing something else")
    func anUnreadableWeightBlocksTheTick() {
        var draft = SetDraft()
        // The field's own rule drops the keystroke that would not parse, so the
        // only way to hold "." is to bypass it — the resolution refuses anyway.
        draft.type(weight: ".")
        #expect(draft.weight == "")
        #expect(draft.isReady(against: bench))

        #expect(SetDraft().preview(against: bench) == "80 × 8")
        #expect(SetDraft().preview(against: nil) == "—")
        #expect(SetDraft().isReady(against: nil) == false)
    }

    @Test("Correcting a written set re-opens it holding its own numbers")
    func correctingASet() throws {
        let entry = SetEntry(position: 0, reps: 6, weightKilograms: 82.5)
        var draft = SetDraft(correcting: entry)

        #expect(draft.reps == "6")
        #expect(draft.weight == "82.5")

        let resolved = try #require(draft.resolved(against: bench))
        #expect(resolved.reps == 6)
        #expect(resolved.weightKilograms == 82.5)
        #expect(resolved.repsFromPrescription == false)
        #expect(resolved.weightFromPrescription == false)

        // A bodyweight set re-opens as bodyweight and stays there.
        let bodyweight = SetEntry(position: 1, reps: 10, weightKilograms: nil)
        draft = SetDraft(correcting: bodyweight)
        #expect(draft.declaredNoLoad)
        #expect(draft.resolved(against: bench)?.weightKilograms == nil)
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
        #expect(draft.resolved(against: bench)?.weightKilograms == 77.5)

        draft.type(weight: "80.")
        #expect(draft.weight == "80.", "mid-type on the way to 80.5")
        draft.type(weight: "8..5")
        #expect(draft.weight == "8.")
    }

    @MainActor
    @Test("A panel lays out the plan's rows, with no spare row waiting")
    func rowsFollowThePlan() throws {
        let context = try makeInMemoryContext()
        let bench = Fixture.exercise(in: context)
        let session = Fixture.session(finished: false, performed: [(bench, [])], in: context)
        let node = try #require(session.orderedExercises.first)
        node.prescription = Prescription(sets: 3, reps: 8, weightKilograms: 80)

        #expect(SessionRows.count(for: node) == 3)
        // `+ SET 4` adds a row; a plan is a plan and never a cap.
        #expect(SessionRows.count(for: node, extra: 1) == 4)

        for _ in 0..<5 {
            SessionLifecycle.log(.typed(reps: 8, weightKilograms: 80), to: node, in: context)
        }
        // Five written against a plan of three still shows all five.
        #expect(SessionRows.count(for: node) == 5)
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

        SessionLifecycle.log(.typed(reps: 12, weightKilograms: nil), to: node, in: context)
        // And no spare row waiting afterwards — the next one is a `+ SET` away.
        #expect(SessionRows.count(for: node) == 1)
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
    }
}
