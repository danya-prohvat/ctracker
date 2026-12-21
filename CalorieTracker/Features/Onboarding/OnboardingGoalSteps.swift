import SwiftUI

/// Onboarding step 8 — activity. (Every other step lives in its own file
/// since onboarding v2; the plan screen is `OnboardingPlanStep`.)
extension OnboardingFlow {

    // Step 8 — Activity.
    var activityStep: some View {
        stepScaffold(title: "How active are you?") {
            VStack(spacing: 12) {
                ForEach(CalcActivity.allCases) { option in
                    OnboardingOptionRow(
                        icon: option.icon,
                        title: option.label,
                        subtitle: option.descriptionKey,
                        selected: activity == option
                    ) {
                        choose { activity = option }
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }
}
