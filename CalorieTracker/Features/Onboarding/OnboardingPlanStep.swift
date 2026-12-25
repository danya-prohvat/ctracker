import SwiftUI

/// Onboarding v2 step 15 — the plan screen (Stage 3): headline with the goal
/// date (the weight forecast chart was removed 2026-12-21 at the user's
/// request — the headline already says it), the read-only calories ring, the key
/// nutrients card (locks for the free tier), two "Made for you" points, the
/// collapsed manual editor (the existing `PlanEditor`) and a pinned CTA.
/// Both CTAs finish exactly like the old Continue; RootView then shows the
/// paywall with `PaywallContext` for non-premium users.
extension OnboardingFlow {
    var resultStep: some View {
        ScrollView {
            VStack(spacing: 16) {
                planHeadline
                    .padding(.top, 20)
                PlanRingCard(calories: planCalories, protein: planProtein,
                             fat: planFat, carbs: planCarbs)
                PlanKeyNutrientsCard(
                    settings: settings, focuses: focuses, isPremium: isPremiumUser
                ) {
                    showPlanPaywall = true
                }
                PlanMadeForYouCard(lines: madeForYouLines)
                adjustDisclosure
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
            .contentColumn()
        }
        .dismissesKeyboardOnTap()
        .onboardingFloatingFooter { planFooter }
        .adaptiveSheet(isPresented: $showPlanPaywall) {
            PaywallView(placement: .onboardingPlan, context: paywallContext)
        }
    }

    var isPremiumUser: Bool { PremiumGate.isPremium(settings: settings) }

    private var planHeadline: some View {
        VStack(spacing: 8) {
            planTitle
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            planSubtitle
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.2), value: planCalories)
            if GoalRules.isMinor(age: age), let goal, goal != .maintain {
                Text("Under 18 we build a plan to maintain your weight — a growing body needs its full energy.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// "Adjust manually" — collapsed by default; expands the existing editor.
    /// Edits flow into the headline, subtitle and ring; the goal date stays
    /// pace-based.
    private var adjustDisclosure: some View {
        VStack(spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { planEditorExpanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    SettingsRowIcon(systemName: "slider.horizontal.3", tint: Theme.tileGray)
                    Text("Adjust manually")
                        .font(.callout)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.chevron)
                        .rotationEffect(.degrees(planEditorExpanded ? 180 : 0))
                }
                .settingsIconRowPadding()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .glassCard(cornerRadius: Theme.cornerRadius)

            if planEditorExpanded {
                PlanEditor(calories: $planCalories, protein: $planProtein,
                           fat: $planFat, carbs: $planCarbs)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    /// Floating (no bar behind it): "Unlock my full plan" + "Continue with
    /// free plan" (same save and finish; the paywall follows for non-premium).
    /// Premium users get a single "Start my plan".
    private var planFooter: some View {
        VStack(spacing: 10) {
            OnboardingPrimaryButton(title: isPremiumUser ? "Start my plan" : "Unlock my full plan") {
                finishPlan()
            }
            if !isPremiumUser {
                // A pill of its own, like the tab bar: the footer floats over
                // the plan, and bare text printed straight over the card below.
                Button { finishPlan() } label: {
                    Text("Continue with free plan")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                        .ctaFit()
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .glassCapsuleBackground()
                }
                .buttonStyle(.pressableCard)
            }
        }
    }

    /// Blur any in-progress PlanEditor edit so it commits first.
    private func finishPlan() {
        hideKeyboard()
        Task {
            try? await Task.sleep(for: .seconds(0.1))
            finish()
        }
    }
}
