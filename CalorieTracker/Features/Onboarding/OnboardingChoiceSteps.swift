import SwiftUI

/// Onboarding v2 steps 7, 10 and 11: the occasion, the diet type and the
/// "What matters to you?" focus picker (Stage 2: `FocusPickerContent`, up to
/// three focuses → key nutrients; Continue needs at least one).
extension OnboardingFlow {

    // Step 7 — Event.
    var eventStep: some View {
        stepScaffold(
            title: "What's the occasion?",
            subtitle: "We'll mark it on your progress chart."
        ) {
            VStack(spacing: 10) {
                ForEach(OnboardingEvent.allCases) { option in
                    OnboardingOptionRow(
                        icon: option.icon,
                        title: option.label,
                        selected: event == option
                    ) {
                        choose { event = option }
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    // Step 10 — Diet type.
    var dietStep: some View {
        stepScaffold(title: "How do you eat?") {
            VStack(spacing: 10) {
                ForEach(DietType.allCases) { option in
                    OnboardingOptionRow(
                        icon: option.icon,
                        title: option.label,
                        selected: diet == option
                    ) {
                        choose { diet = option }
                    }
                }
            }
        } footer: {
            EmptyView()
        }
    }

    // Step 11 — Focus: seven cards scroll (they don't fit the centered
    // scaffold on small phones), Continue stays pinned like on "Your plan".
    var focusStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 6) {
                        Text("What matters to you?")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.center)
                        Text("Pick up to 3 — we'll build your key nutrients around them.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 28)

                    FocusPickerContent(focuses: $focuses)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
                .contentColumn()
            }

            OnboardingPrimaryButton(title: "Continue", isEnabled: !focuses.isEmpty) { advance() }
                .padding(20)
                .contentColumn()
                .background(.ultraThinMaterial)
        }
        .onAppear {
            // Plant diets start with "Plant-based" ticked (user can untick).
            if focuses.isEmpty { focuses = KeyNutrientMapper.preselected(for: diet) }
        }
    }
}
