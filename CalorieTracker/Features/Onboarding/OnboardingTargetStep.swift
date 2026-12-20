import SwiftUI

/// Onboarding v2 step 5 — target weight with instant feedback: how big the
/// change is ("−8 kg is 10% of your weight — a realistic goal") or why the
/// target can't be accepted (wrong direction for the goal, BMI under 18.5 —
/// Continue stays disabled then). Skipped for maintain.
extension OnboardingFlow {
    var targetStep: some View {
        let issue = GoalRules.targetIssue(
            goal: effectiveGoal, currentKg: weightKg, targetKg: targetWeightKg, heightCm: heightCm
        )
        return stepScaffold(title: "What's your target weight?") {
            VStack(spacing: 12) {
                Group {
                    if useImperial {
                        Picker("Target weight", selection: targetLbsSelection) {
                            ForEach(77...440, id: \.self) { value in
                                Text("\(value) lbs").tag(value)
                            }
                        }
                    } else {
                        Picker("Target weight", selection: targetKgSelection) {
                            ForEach(35...200, id: \.self) { value in
                                Text("\(value) kg").tag(value)
                            }
                        }
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 200)
                .clipped()

                targetFeedback(issue: issue)
            }
        } footer: {
            OnboardingPrimaryButton(title: "Continue", isEnabled: issue == nil) { advance() }
        }
        .onAppear {
            if !targetInitialized {
                targetWeightKg = weightKg
                targetInitialized = true
            }
        }
    }

    private func targetFeedback(issue: GoalRules.TargetWeightIssue?) -> some View {
        Group {
            if let issue {
                Text(issueText(issue))
                    .foregroundStyle(Theme.warning)
            } else {
                Text(changeSummary)
                    .foregroundStyle(Theme.accent)
            }
        }
        .font(.subheadline.weight(.medium))
        .multilineTextAlignment(.center)
        .animation(.easeInOut(duration: 0.15), value: targetWeightKg)
    }

    private func issueText(_ issue: GoalRules.TargetWeightIssue) -> LocalizedStringKey {
        switch issue {
        case .notBelowCurrent:
            return "To lose weight, pick a target below your current weight."
        case .notAboveCurrent:
            return "To gain weight, pick a target above your current weight."
        case .underweight:
            return "That target would put you under a healthy weight (BMI 18.5). Pick a higher one."
        }
    }

    /// "−8 kg is 10% of your weight — a realistic goal".
    private var changeSummary: LocalizedStringKey {
        let share = GoalRules.changeShare(currentKg: weightKg, targetKg: targetWeightKg)
        let percent = Int((share * 100).rounded())
        let amount = bodyWeightText(abs(targetWeightKg - weightKg))
        let tone = ambitionText(GoalRules.ambition(share: share))
        if effectiveGoal == .lose {
            return "−\(amount) is \(percent)% of your weight — \(tone)"
        }
        return "+\(amount) is \(percent)% of your weight — \(tone)"
    }

    private func ambitionText(_ ambition: GoalRules.Ambition) -> String {
        switch ambition {
        case .realistic:
            return String(localized: "a realistic goal", bundle: AppLanguage.current)
        case .ambitious:
            return String(localized: "an ambitious goal", bundle: AppLanguage.current)
        case .big:
            return String(localized: "a big goal, we'll pace it safely", bundle: AppLanguage.current)
        }
    }

    /// "8 kg" / "18 lbs" in the chosen units, whole numbers (body weights).
    func bodyWeightText(_ kg: Double) -> String {
        if useImperial {
            let lbs = BodyUnits.lbs(fromKg: kg).rounded()
            return String(localized: "\(Format.amount(lbs)) lbs", bundle: AppLanguage.current)
        }
        return String(localized: "\(Format.amount(kg.rounded())) kg", bundle: AppLanguage.current)
    }
}
