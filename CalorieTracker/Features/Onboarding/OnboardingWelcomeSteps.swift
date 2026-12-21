import SwiftUI

/// Onboarding v2 steps 0–1: Welcome (one value sentence, Get started, the
/// only Skip) and the goal choice.
extension OnboardingFlow {

    // Step 0 — Welcome.
    var welcomeStep: some View {
        stepScaffold(
            title: "Your plan, your pace",
            subtitle: "A few quick questions, then a daily calorie plan with the nutrients that matter to you."
        ) {
            Image(systemName: "fork.knife.circle.fill")
                .font(.largeTitle.weight(.semibold))
                .imageScale(.large)
                .foregroundStyle(Theme.accent)
                .padding(.top, 4)
        } footer: {
            OnboardingPrimaryButton(title: "Get started") { advance() }
        }
    }

    // Step 1 — Goal.
    var goalStep: some View {
        stepScaffold(title: "What's your goal?") {
            VStack(spacing: 12) {
                ForEach(CalcGoalDirection.allCases) { option in
                    OnboardingOptionRow(
                        icon: option.icon,
                        title: option.title,
                        subtitle: option.subtitle,
                        selected: goal == option
                    ) {
                        choose { goal = option }
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }
}
