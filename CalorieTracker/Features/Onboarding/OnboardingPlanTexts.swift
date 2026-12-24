import SwiftUI

/// Texts and derived values of the plan screen (Stage 3): headline,
/// subtitle, the "Made for you" lines and the context handed to the paywall.
extension OnboardingFlow {
    /// "Reach 65 kg by March 10" / "Keep 70 kg with ease".
    var planTitle: Text {
        guard let result = planResult, result.goal != .maintain, let date = result.goalDate else {
            return Text("Keep \(bodyWeightText(weightKg)) with ease")
        }
        return Text("Reach \(bodyWeightText(targetWeightKg)) by \(GoalDateFormat.string(date, locale: locale))")
    }

    /// "2 100 kcal a day · 0.5 kg per week" (maintain: calories only).
    var planSubtitle: Text {
        let kcal = Format.kcal(planCalories)
        if let result = planResult, result.goal != .maintain {
            return Text("\(kcal) kcal a day · \(paceText(result.weeklyPaceKg)) per week")
        }
        return Text("\(kcal) kcal a day")
    }

    /// Two feature lines from the obstacles picked on step 9, catalog order;
    /// topped up with the rings and scanner lines when fewer were picked.
    var madeForYouLines: [OnboardingHelpLine] {
        let chosen = OnboardingObstacle.allCases.filter { obstacles.contains($0) }
        let fallback: [OnboardingObstacle] = [.unknownIntake, .noTime]
        var seen = Set<OnboardingHelpLine>()
        return (chosen + fallback).map(\.help).filter { seen.insert($0).inserted }.prefix(2).map { $0 }
    }

    /// What the post-onboarding paywall personalises itself with.
    var paywallContext: PaywallContext? {
        guard let result = planResult else { return nil }
        let targetKg = result.goal == .maintain ? weightKg : targetWeightKg
        return PaywallContext(
            goal: result.goal,
            goalDate: result.goalDate,
            targetWeightText: bodyWeightText(targetKg),
            keyNutrientIDs: NutrientAccessPolicy.premiumKeyNutrientIDs(
                keyNutrientIDs: KeyNutrientMapper.keyNutrientIDs(for: focuses))
        )
    }
}
