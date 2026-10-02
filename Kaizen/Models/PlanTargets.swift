import Foundation
import SwiftData

/// The planned values for a normal week. There is exactly one of these; see
/// `PlanTargets.current(in:)`.
///
/// These are *targets the user sets*, never logged actuals. Nothing is logged
/// against them and nothing computes plan-versus-actual: calories, macros, steps
/// and cardio are planned values only.
///
/// The app does log actuals elsewhere — the `TRAIN` tab records what was
/// lifted, see `docs/workout-tracker-spec.md` — so the blanket "logging is out
/// of scope" this comment used to carry is no longer true of the app. It is
/// still true of Plan Targets.
@Model
final class PlanTargets {
    var calories: Int
    var proteinGrams: Int
    var fatGrams: Int
    var carbsGrams: Int
    var stepsPerDay: Int
    var cardioSessionsPerWeek: Int
    var cardioMinutesPerSession: Int
    var updatedAt: Date

    init(
        calories: Int = 2450,
        proteinGrams: Int = 180,
        fatGrams: Int = 70,
        carbsGrams: Int = 275,
        stepsPerDay: Int = 10_000,
        cardioSessionsPerWeek: Int = 3,
        cardioMinutesPerSession: Int = 30,
        updatedAt: Date = .now
    ) {
        self.calories = calories
        self.proteinGrams = proteinGrams
        self.fatGrams = fatGrams
        self.carbsGrams = carbsGrams
        self.stepsPerDay = stepsPerDay
        self.cardioSessionsPerWeek = cardioSessionsPerWeek
        self.cardioMinutesPerSession = cardioMinutesPerSession
        self.updatedAt = updatedAt
    }

    // MARK: - Derived values

    /// Calories implied by the macro split. 4 kcal/g protein and carbs,
    /// 9 kcal/g fat.
    var caloriesFromMacros: Int {
        proteinGrams * 4 + fatGrams * 9 + carbsGrams * 4
    }

    /// How far the macro split is from the calorie target.
    var macroCalorieDelta: Int { caloriesFromMacros - calories }

    /// Treated as consistent within a rounding tolerance, since macros are set
    /// in 5g steps.
    var macrosMatchCalories: Bool { abs(macroCalorieDelta) <= 25 }

    /// Share of the calorie target contributed by each macro. Used for the bars
    /// on the Stats screen.
    var proteinShare: Double { share(ofKcal: proteinGrams * 4) }
    var fatShare: Double { share(ofKcal: fatGrams * 9) }
    var carbsShare: Double { share(ofKcal: carbsGrams * 4) }

    private func share(ofKcal kcal: Int) -> Double {
        guard calories > 0 else { return 0 }
        return Double(kcal) / Double(calories)
    }

    var totalCardioMinutesPerWeek: Int {
        cardioSessionsPerWeek * cardioMinutesPerSession
    }

    // MARK: - Singleton access

    /// Fetches the stored targets, creating the defaults on first launch.
    static func current(in context: ModelContext) -> PlanTargets {
        let descriptor = FetchDescriptor<PlanTargets>()
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let fresh = PlanTargets()
        context.insert(fresh)
        return fresh
    }
}
