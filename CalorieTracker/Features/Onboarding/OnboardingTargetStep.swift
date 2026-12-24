import SwiftUI

/// Onboarding v2 step 5 — target weight with instant feedback: how big the
/// change is ("−8 kg is 10% of your weight — a realistic goal") or why the
/// target can't be accepted (wrong direction for the goal, BMI under 18.5 —
/// Continue stays disabled then). Skipped for maintain.
///
/// The step opens on a suggested target (`GoalRules.suggestedTargetKg`,
/// 2026-12-23), not on the current weight — that was an invalid target for
/// lose and gain, so the step used to open with a warning and a disabled
/// Continue. See `prepareTargetWeight` for what is kept and what is replaced.
extension OnboardingFlow {
    var targetStep: some View {
        let issue = GoalRules.targetIssue(
            goal: effectiveGoal, currentKg: weightKg, targetKg: targetWeightKg, heightCm: heightCm
        )
        let noRoom = issue != nil && hasNoRoomToLose
        return stepScaffold(title: "What's your target weight?") {
            VStack(spacing: 12) {
                Group {
                    if useImperial {
                        Picker("Target weight", selection: targetLbsSelection) {
                            ForEach(GoalRules.wheelRangeLbs, id: \.self) { value in
                                Text("\(value) lbs").tag(value)
                            }
                        }
                    } else {
                        Picker("Target weight", selection: targetKgSelection) {
                            ForEach(GoalRules.wheelRangeKg, id: \.self) { value in
                                Text("\(value) kg").tag(value)
                            }
                        }
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 200)
                .clipped()

                targetFeedback(issue: issue, noRoom: noRoom)
            }
        } footer: {
            if noRoom {
                OnboardingPrimaryButton(title: "Maintain weight") { maintainInstead() }
            } else {
                OnboardingPrimaryButton(title: "Continue", isEnabled: issue == nil) { advance() }
            }
        }
        .onAppear(perform: prepareTargetWeight)
    }

    /// Puts a usable target on the wheel before the step shows (called from
    /// navigation, resume and the step's own `onAppear`; idempotent).
    /// - Never chosen, or still the suggestion made earlier in this session
    ///   → the suggestion for the current answers (it follows a corrected
    ///   weight, height, goal or unit system).
    /// - A target the person chose — on the wheel or saved in the profile —
    ///   stays while `GoalRules.targetIssue` accepts it for the goal; one the
    ///   goal rejects is replaced by the suggestion, like the goals
    ///   calculator replaces a stored target when the direction changes.
    /// - Maintain (the step is skipped; resume only) keeps the old default,
    ///   the current weight, and never touches a saved target.
    func prepareTargetWeight() {
        let goal = effectiveGoal
        let untouched = !targetInitialized || targetWeightKg == autoTargetKg
        let rejected = GoalRules.targetIssue(
            goal: goal, currentKg: weightKg, targetKg: targetWeightKg, heightCm: heightCm
        ) != nil
        guard untouched || rejected else { return }
        // No suggestion: maintain, or no valid value on the wheel — then the
        // wheel rests on the current weight and the step explains itself.
        targetWeightKg = GoalRules.suggestedTargetKg(
            goal: goal, currentKg: weightKg, heightCm: heightCm, imperial: useImperial
        ) ?? weightKg
        autoTargetKg = targetWeightKg
        targetInitialized = true
    }

    /// Lose with no valid value on the wheel: the person is already at the
    /// edge of a healthy weight. The step then says so and offers the
    /// maintain plan instead of a wheel that rejects every value.
    private var hasNoRoomToLose: Bool {
        effectiveGoal == .lose && GoalRules.suggestedTargetKg(
            goal: .lose, currentKg: weightKg, heightCm: heightCm, imperial: useImperial
        ) == nil
    }

    /// The way out of the no-room state: same plan as picking "Maintain
    /// weight" on the goal step (target and pace steps drop out).
    private func maintainInstead() {
        goal = .maintain
        targetWeightKg = weightKg
        autoTargetKg = weightKg
        advance()
    }

    private func targetFeedback(issue: GoalRules.TargetWeightIssue?, noRoom: Bool) -> some View {
        Group {
            if noRoom {
                Text("Any lower target would put you under a healthy weight (BMI 18.5). You can maintain your weight instead.")
                    .foregroundStyle(Theme.warning)
            } else if let issue {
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
