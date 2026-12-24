import Foundation

/// The target weight the onboarding step opens on (2026-12-23). Before, the
/// step opened on the current weight — an invalid target for lose and gain,
/// so the first thing a person saw was a warning and a disabled Continue.
/// The suggestion always passes `targetIssue`, stays modest and is a round
/// number on the wheel of the chosen units.
extension GoalRules {
    /// Whole units offered by the weight wheels (body and target steps).
    static let wheelRangeKg = 35...200
    static let wheelRangeLbs = 77...440

    /// Preferred change as a share of body weight: lower bound, aim, upper
    /// bound. Lose stays inside the `realistic` band of `ambition`.
    private static func suggestionShares(
        _ goal: CalcGoalDirection
    ) -> (min: Double, aim: Double, max: Double) {
        goal == .lose ? (0.05, 0.08, 0.10) : (0.04, 0.06, 0.08)
    }

    /// Lowest weight `targetIssue` accepts for this height (BMI 18.5).
    static func minimumHealthyKg(heightCm: Double) -> Double {
        let meters = heightCm / 100
        return minimumBMI * meters * meters
    }

    /// A valid, modest, round target for the goal, in kg — nil for maintain
    /// and when the wheel holds no valid value at all (lose at the edge of a
    /// healthy weight or at the bottom of the wheel, gain at its top).
    ///
    /// Preference, first non-empty wins, closest to the aim inside it:
    /// multiples of 5 units in the preferred band → any whole unit in the
    /// band → any cautious valid value → any valid value. "Cautious" (lose
    /// only): the suggestion uses at most half of the room the person has
    /// above the lowest healthy weight, so a lean person is offered −2 kg,
    /// not a target that grazes BMI 18.5.
    static func suggestedTargetKg(
        goal: CalcGoalDirection, currentKg: Double, heightCm: Double, imperial: Bool
    ) -> Double? {
        guard goal != .maintain, currentKg > 0 else { return nil }
        let unitsPerKg = imperial ? BodyUnits.lbsPerKg : 1
        let shares = suggestionShares(goal)
        let lose = goal == .lose
        let cautionKg = lose
            ? (currentKg + minimumHealthyKg(heightCm: heightCm)) / 2
            : 0
        let aimKg = lose
            ? max(currentKg * (1 - shares.aim), cautionKg)
            : currentKg * (1 + shares.aim)

        // The body wheel shows the current weight as a whole unit as well;
        // after a units switch the stored value can sit a fraction away from
        // it, so compare in shown units — never suggest that same number back.
        let shownUnits = (currentKg * unitsPerKg).rounded()
        let valid = (imperial ? wheelRangeLbs : wheelRangeKg)
            .filter { lose ? Double($0) < shownUnits : Double($0) > shownUnits }
            .map { (units: $0, kg: Double($0) / unitsPerKg) }
            .filter {
                targetIssue(goal: goal, currentKg: currentKg,
                            targetKg: $0.kg, heightCm: heightCm) == nil
            }
        let cautious = valid.filter { $0.kg >= cautionKg }
        let inBand = cautious.filter {
            let share = changeShare(currentKg: currentKg, targetKg: $0.kg)
            return share >= shares.min && share <= shares.max
                && ambition(share: share) == .realistic
        }
        let round = inBand.filter { $0.units.isMultiple(of: 5) }
        let pool = [round, inBand, cautious, valid].first { !$0.isEmpty } ?? []
        // Ties go to the smaller change.
        return pool.min {
            (abs($0.kg - aimKg), abs($0.kg - currentKg))
                < (abs($1.kg - aimKg), abs($1.kg - currentKg))
        }?.kg
    }
}
