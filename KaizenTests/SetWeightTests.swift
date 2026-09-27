import Foundation
import Testing

@testable import Kaizen

@Suite("Set weight")
struct SetWeightTests {

    @Test("A whole weight drops the decimal point rather than showing a false tenth")
    func wholeNumbersAreTrimmed() {
        // Body weight is a measurement and always shows a tenth (`%.1f`). The
        // weight on a set is a number the user chose, so `80.0` claims a
        // precision that is noise on every row of a set grid.
        #expect(80.0.hudSetWeight == "80")
        #expect(100.0.hudSetWeight == "100")
    }

    @Test("A weight keeps the decimals it actually has, up to two")
    func decimalsAreKept() {
        #expect(77.5.hudSetWeight == "77.5")
        #expect(82.25.hudSetWeight == "82.25")
        #expect(0.5.hudSetWeight == "0.5")
    }

    @Test("Display uses a decimal point and no grouping, whatever the device locale")
    func displayIsLocaleIndependent() {
        // A comma locale would render 77.5 as `77,5`, and a grouping separator
        // would turn a four-digit total into `1,000` mid-row.
        #expect(1234.5.hudSetWeight == "1234.5")
    }

    @Test("An empty field and a typed zero are the same claim: no external load")
    func blankAndZeroAreNoWeight() {
        // A weight of nil, never a stored `0`: zero asserts that zero kilograms
        // were lifted, which would sort into a heaviest-set readout and pollute
        // a pile of bodyweight pull-ups.
        #expect(SetWeightInput("") == .noWeight)
        #expect(SetWeightInput("   ") == .noWeight)
        #expect(SetWeightInput("0") == .noWeight)
        #expect(SetWeightInput("0.00") == .noWeight)
    }

    @Test("A typed weight comes through as kilograms")
    func aTypedWeightIsKilograms() {
        #expect(SetWeightInput("80") == .kilograms(80))
        #expect(SetWeightInput("77.5") == .kilograms(77.5))
    }

    @Test("A third decimal is refused rather than rounded away")
    func precisionIsLimitedNotRounded() {
        // Rounding would store a number the user did not type. Refusing keeps the
        // stored weight and the displayed weight identical for anything entered
        // through this path.
        #expect(SetWeightInput("82.25") == .kilograms(82.25))
        #expect(SetWeightInput("82.257") == .rejected)
        #expect(SetWeightInput("82.2") == .kilograms(82.2))
    }

    @Test("The half-typed states of a decimal are accepted from either side")
    func halfTypedDecimalsAreAccepted() {
        // A live field passes through `80.` on the way to `80.5`, so refusing it
        // would mean the decimal could never be typed at all. `.5` is the same
        // state approached from the other side, and refusing only that one made
        // a leading point unenterable.
        #expect(SetWeightInput("80.") == .kilograms(80))
        #expect(SetWeightInput(".5") == .kilograms(0.5))
        // A point with no digits either side is still not a weight.
        #expect(SetWeightInput(".") == .rejected)
    }

    @Test("A comma is the same keystroke as a point")
    func commaIsADecimalSeparator() {
        // iOS shows the device locale's separator on the decimal pad, so on a
        // comma locale refusing it would reduce free entry to whole kilograms.
        #expect(SetWeightInput("77,5") == .kilograms(77.5))
        #expect(SetWeightInput("82,257") == .rejected)
    }

    @Test("A negative, a non-number and the floating-point oddities are all refused")
    func nonWeightsAreRejected() {
        #expect(SetWeightInput("-5") == .rejected)
        #expect(SetWeightInput("-0.5") == .rejected)
        #expect(SetWeightInput("heavy") == .rejected)
        #expect(SetWeightInput("8.5.5") == .rejected)
        // `Double(_:)` parses all three of these, and each would reach the store
        // as a weight that no readout can render or compare.
        #expect(SetWeightInput("nan") == .rejected)
        #expect(SetWeightInput("inf") == .rejected)
        #expect(SetWeightInput("1e3") == .rejected)
    }

    @Test("Digits that overflow to infinity are refused, not stored")
    func overflowToInfinityIsRejected() {
        // The digits-only shape check passes this, so the `isFinite` guard is
        // what catches it — the one case the shape check cannot settle alone.
        #expect(SetWeightInput(String(repeating: "9", count: 400)) == .rejected)
    }

    @Test("A pasted weight survives its surrounding whitespace")
    func pastedWhitespaceIsTrimmed() {
        #expect(SetWeightInput("77.5\n") == .kilograms(77.5))
        #expect(SetWeightInput(" 80 ") == .kilograms(80))
    }
}
