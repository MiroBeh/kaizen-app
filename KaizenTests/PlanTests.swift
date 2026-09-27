import Foundation
import SwiftData
import Testing

@testable import Kaizen

@MainActor
@Suite("Plan targets")
struct PlanTargetsTests {

    @Test("The default macro split adds up to the default calorie target")
    func defaultsAreConsistent() {
        let plan = PlanTargets()

        // 4 kcal/g protein and carbs, 9 kcal/g fat.
        #expect(plan.caloriesFromMacros == 180 * 4 + 70 * 9 + 275 * 4)
        #expect(plan.macroCalorieDelta == plan.caloriesFromMacros - 2450)
        #expect(plan.macrosMatchCalories)
    }

    @Test("Macros are treated as matching within the 5 g rounding tolerance")
    func toleranceBoundary() {
        // This split is 2222 kcal, so the tolerance is tested either side of it.
        #expect(PlanTargets(proteinGrams: 150, fatGrams: 50, carbsGrams: 293).caloriesFromMacros == 2222)
        #expect(PlanTargets(calories: 2197, proteinGrams: 150, fatGrams: 50, carbsGrams: 293).macrosMatchCalories)
        #expect(PlanTargets(calories: 2247, proteinGrams: 150, fatGrams: 50, carbsGrams: 293).macrosMatchCalories)
        // …26 does not.
        #expect(!PlanTargets(calories: 2196, proteinGrams: 150, fatGrams: 50, carbsGrams: 293).macrosMatchCalories)
        #expect(!PlanTargets(calories: 2248, proteinGrams: 150, fatGrams: 50, carbsGrams: 293).macrosMatchCalories)
    }

    @Test("Macro shares are fractions of the calorie target")
    func shares() throws {
        let plan = PlanTargets(calories: 2000, proteinGrams: 150, fatGrams: 50, carbsGrams: 200)

        try expectClose(plan.proteinShare, 600.0 / 2000.0)
        try expectClose(plan.fatShare, 450.0 / 2000.0)
        try expectClose(plan.carbsShare, 800.0 / 2000.0)
    }

    @Test("A zero calorie target yields zero shares instead of dividing by zero")
    func zeroCalories() throws {
        let plan = PlanTargets(calories: 0, proteinGrams: 150, fatGrams: 50, carbsGrams: 200)

        try expectClose(plan.proteinShare, 0)
        try expectClose(plan.fatShare, 0)
        try expectClose(plan.carbsShare, 0)
    }

    @Test("Weekly cardio is sessions times minutes")
    func weeklyCardio() {
        let plan = PlanTargets(cardioSessionsPerWeek: 4, cardioMinutesPerSession: 25)

        #expect(plan.totalCardioMinutesPerWeek == 100)
    }

    @Test("There is exactly one set of targets, created on first access")
    func currentIsASingleton() throws {
        let context = try makeInMemoryContext()

        let first = PlanTargets.current(in: context)
        first.calories = 2100
        try context.save()

        let second = PlanTargets.current(in: context)

        #expect(second.calories == 2100)
        #expect(try context.fetchCount(FetchDescriptor<PlanTargets>()) == 1)
    }
}
