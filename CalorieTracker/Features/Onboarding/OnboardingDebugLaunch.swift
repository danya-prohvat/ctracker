#if DEBUG
import Foundation

/// DEBUG launch arguments that open onboarding on a given step with given
/// answers — `simctl` cannot tap through the quiz:
///
///     -onboardingStep target -onboardingGoal lose -onboardingWeightKg 83
///     -onboardingHeightCm 178 -onboardingImperial 1 -onboardingAge 30
///     -onboardingTargetKg 75      (a target as if saved in the profile)
///     -onboardingFocuses energy,sleep   (focuses as if picked on the step)
///
/// `-onboardingStep` takes an `OnboardingStep` case name and switches the
/// rest on; the flow must be showing anyway (fresh install or
/// `-resetOnboarding 1`). Only the flow's @State is seeded — nothing is
/// written to the store until the flow itself saves.
struct OnboardingDebugLaunch {
    var step: OnboardingStep
    var goal: CalcGoalDirection?
    var weightKg: Double?
    var heightCm: Double?
    var imperial: Bool?
    var age: Int?
    var targetKg: Double?
    var focuses: [NutrientFocus]?

    static var current: OnboardingDebugLaunch? {
        let defaults = UserDefaults.standard
        guard let name = defaults.string(forKey: "onboardingStep"),
              let step = OnboardingStep.allCases.first(where: { "\($0)" == name })
        else { return nil }
        func number(_ key: String) -> Double? {
            defaults.string(forKey: key).flatMap(Double.init)
        }
        return OnboardingDebugLaunch(
            step: step,
            goal: defaults.string(forKey: "onboardingGoal").flatMap(CalcGoalDirection.init(rawValue:)),
            weightKg: number("onboardingWeightKg"),
            heightCm: number("onboardingHeightCm"),
            imperial: defaults.string(forKey: "onboardingImperial").map { $0 == "1" },
            age: number("onboardingAge").map { Int($0) },
            targetKg: number("onboardingTargetKg"),
            focuses: defaults.string(forKey: "onboardingFocuses")?
                .split(separator: ",").compactMap { NutrientFocus(rawValue: String($0)) }
        )
    }
}
#endif
