import Foundation

/// Safety and consistency rules around the goal calculator (onboarding v2,
/// 2026-11-12). Pure functions; the calculator applies them, the quiz steps
/// use them for inline validation.
enum GoalRules {
    /// Energy in one kilogram of body weight change.
    static let kcalPerKg = 7700.0
    /// A pace may not exceed this share of current body weight per week.
    static let maxPaceShareOfWeight = 0.01
    /// Targets below this BMI are refused.
    static let minimumBMI = 18.5
    /// Under this age the plan is always "maintain".
    static let adultAge = 18
    /// Legacy deficit / surplus as a share of TDEE — the default pace.
    static let legacyLoseShare = 0.175
    static let legacyGainShare = 0.10

    /// Daily calorie floor for a deficit; the calculator never lets it exceed TDEE.
    static func calorieFloor(sex: CalcSex) -> Double {
        sex == .female ? 1200 : 1500
    }

    static func maxWeeklyPace(weightKg: Double) -> Double {
        weightKg * maxPaceShareOfWeight
    }

    static func dailyKcal(forWeeklyPace pace: Double) -> Double {
        pace * kcalPerKg / 7
    }

    static func weeklyPace(forDailyKcal kcal: Double) -> Double {
        kcal * 7 / kcalPerKg
    }

    /// Pace equivalent to the pre-v2 −17.5 % / +10 % of TDEE.
    static func defaultWeeklyPace(tdee: Double, goal: CalcGoalDirection) -> Double {
        switch goal {
        case .lose: return weeklyPace(forDailyKcal: tdee * legacyLoseShare)
        case .gain: return weeklyPace(forDailyKcal: tdee * legacyGainShare)
        case .maintain: return 0
        }
    }

    static func isMinor(age: Int) -> Bool { age < adultAge }

    /// Minors always maintain — no deficit or surplus (gentle explanation in the quiz).
    static func effectiveGoal(_ goal: CalcGoalDirection, age: Int) -> CalcGoalDirection {
        isMinor(age: age) ? .maintain : goal
    }

    static func bmi(weightKg: Double, heightCm: Double) -> Double {
        let meters = heightCm / 100
        guard meters > 0 else { return 0 }
        return weightKg / (meters * meters)
    }

    /// Why a target weight can't be accepted for the chosen goal.
    enum TargetWeightIssue: Equatable {
        /// Lose needs a target below the current weight.
        case notBelowCurrent
        /// Gain needs a target above the current weight.
        case notAboveCurrent
        /// The target would land under BMI 18.5.
        case underweight
    }

    static func targetIssue(
        goal: CalcGoalDirection, currentKg: Double, targetKg: Double, heightCm: Double
    ) -> TargetWeightIssue? {
        switch goal {
        case .maintain:
            return nil
        case .lose:
            if targetKg >= currentKg { return .notBelowCurrent }
            return bmi(weightKg: targetKg, heightCm: heightCm) < minimumBMI ? .underweight : nil
        case .gain:
            return targetKg <= currentKg ? .notAboveCurrent : nil
        }
    }

    /// How big the change is relative to the current weight, 0…1.
    static func changeShare(currentKg: Double, targetKg: Double) -> Double {
        guard currentKg > 0 else { return 0 }
        return abs(targetKg - currentKg) / currentKg
    }

    /// Tone of the instant target feedback: ≤ 10 % realistic, ≤ 20 % ambitious.
    enum Ambition {
        case realistic, ambitious, big
    }

    static func ambition(share: Double) -> Ambition {
        if share <= 0.10 { return .realistic }
        if share <= 0.20 { return .ambitious }
        return .big
    }
}
