import Foundation

/// Onboarding v2 steps in flow order (2026-11-12). Raw values are what
/// `UserSettings.onboardingStep` stores, together with
/// `UserSettings.onboardingFlowVersion`: an index saved by the old
/// seven-step flow restarts at Welcome instead of landing on a random step.
enum OnboardingStep: Int, CaseIterable {
    case welcome
    case goal
    case sex
    case age
    case body
    case target
    case pace
    case activity
    case obstacles
    case diet
    case focus
    case help
    case mealTimes
    case building
    case plan

    /// Bump whenever the case list changes (3: the occasion step was removed
    /// 2026-12-21).
    static let flowVersion = 3

    /// Steps shown for the given answers: target and pace exist only when the
    /// plan is to lose or gain (minors are always on maintain).
    static func visible(goal: CalcGoalDirection?, age: Int) -> [OnboardingStep] {
        let effective = GoalRules.effectiveGoal(goal ?? .maintain, age: age)
        guard effective == .maintain else { return allCases }
        return allCases.filter { $0 != .target && $0 != .pace }
    }

    /// Back is offered everywhere but the first step and the timed interlude.
    var canGoBack: Bool { self != .welcome && self != .building }

    /// Skip lives only on Welcome (user task 2026-11-12).
    var showsSkip: Bool { self == .welcome }

    /// The stored step for this flow version, or Welcome when the stored
    /// value came from another version of the flow.
    static func restored(step: Int, flowVersion: Int) -> OnboardingStep {
        guard flowVersion == Self.flowVersion else { return .welcome }
        return OnboardingStep(rawValue: step) ?? .welcome
    }
}
