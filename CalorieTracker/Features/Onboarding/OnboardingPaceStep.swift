import SwiftUI

/// Onboarding v2 step 6 — weekly pace slider with the live goal date
/// ("You'll reach 70 kg by March 14") and the daily deficit / surplus it
/// means. The slider is capped at 1 % of body weight per week; when the
/// calorie floor kicks in the date already reflects the slower pace.
/// Skipped for maintain.
extension OnboardingFlow {
    var paceStep: some View {
        let result = GoalCalculator.compute(planRequest)
        let maxPace = max(Self.minPace, GoalRules.maxWeeklyPace(weightKg: weightKg))
        return stepScaffold(
            title: "How fast do you want to go?",
            subtitle: "Slower is easier to keep up. The pace is capped at one percent of your weight per week."
        ) {
            VStack(spacing: 18) {
                Text("\(paceText(result.weeklyPaceKg)) per week")
                    .font(.stat(.title, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText(value: result.weeklyPaceKg))

                Slider(value: paceBinding, in: Self.minPace...maxPace, step: 0.05) {
                    Text("Pace")
                }
                .tint(Theme.accent)

                HStack {
                    Text("Gentle")
                    Spacer()
                    Text("Fast")
                }
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)

                VStack(spacing: 6) {
                    if let date = result.goalDate {
                        Text("You'll reach \(bodyWeightText(targetWeightKg)) by \(GoalDateFormat.string(date, locale: locale))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    Text(deltaText(result))
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                    if result.floorApplied {
                        Text("We keep you at a minimum of \(Format.kcal((result.tdee + result.dailyDeltaKcal).rounded())) kcal a day, so this pace takes a little longer.")
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .multilineTextAlignment(.center)
                .animation(.easeInOut(duration: 0.15), value: result.weeklyPaceKg)
            }
        } footer: {
            OnboardingPrimaryButton(title: "Continue") { advance() }
        }
        .onAppear {
            if weeklyPaceKg == nil { weeklyPaceKg = defaultPace }
        }
    }

    /// Slowest selectable pace, kg per week.
    static let minPace = 0.1

    private var paceBinding: Binding<Double> {
        Binding(
            get: { weeklyPaceKg ?? defaultPace },
            set: { weeklyPaceKg = $0 }
        )
    }

    /// "0.5 kg" / "1.1 lbs" — one decimal, unlike whole body weights (also
    /// used by the plan headline).
    func paceText(_ kg: Double) -> String {
        if useImperial {
            return String(localized: "\(Format.amount(BodyUnits.lbs(fromKg: kg))) lbs", bundle: AppLanguage.current)
        }
        return String(localized: "\(Format.amount(kg)) kg", bundle: AppLanguage.current)
    }

    private func deltaText(_ result: GoalPlanResult) -> LocalizedStringKey {
        let kcal = Format.kcal(abs(result.dailyDeltaKcal).rounded())
        if result.goal == .lose {
            return "About \(kcal) kcal a day below what you burn"
        }
        return "About \(kcal) kcal a day above what you burn"
    }
}
