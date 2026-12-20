import Foundation

/// What the post-onboarding paywall personalises itself with (onboarding v2
/// Stage 3). Every other caller (locks, Settings, scanner) passes nil and
/// gets the generic copy.
struct PaywallContext: Equatable {
    /// Effective goal (minors are already on maintain).
    var goal: CalcGoalDirection
    var goalDate: Date?
    /// Target weight already formatted in the user's units, e.g. "65 kg".
    var targetWeightText: String
    /// Key nutrient ids in priority order; the paywall names at most three.
    var keyNutrientIDs: [String]
    var event: OnboardingEvent?

    var keyNutrientDefs: [NutrientDef] {
        keyNutrientIDs.prefix(3).compactMap(NutrientCatalog.def)
    }

    #if DEBUG
    /// Settings → Test → "Show post-onboarding paywall with sample context".
    static var sample: PaywallContext {
        PaywallContext(
            goal: .lose,
            goalDate: Calendar.current.date(byAdding: .day, value: 84, to: Date()),
            targetWeightText: "65 kg",
            keyNutrientIDs: ["iron", "vitaminB12", "magnesium"],
            event: .vacation
        )
    }
    #endif
}
