import Foundation

/// Where the user stands toward the target weight of their plan.
struct WeightGoalProgress {
    let targetKg: Double
    /// `.lose` or `.gain` — a maintain plan has no goal at all.
    let direction: CalcGoalDirection
    let isReached: Bool
    /// Share of the way from the first weigh-in to the target, 0…1. Nil when
    /// that weigh-in is not on the starting side of the target (a goal set
    /// later, in the other direction) — there is no honest "way" to show then.
    let fraction: Double?
    /// Planned pace, kg per week, after the calculator's safety caps.
    let weeklyPaceKg: Double?
    /// When the target is reached at that pace, counted from today and the
    /// current weight. Nil once reached or when the plan has no pace.
    let date: Date?
    /// Weekly points from today (current weight) to `date` (the target).
    let forecast: [WeightForecastPoint]
}

/// The numbers behind the Today card and the progress screen, derived from
/// the first and the newest weigh-in (typed or read from Apple Health —
/// `WeighIn`) plus the body profile. Nil = no weight is known at all (no
/// weigh-ins, no profile).
struct WeightProgress {
    /// Newest weigh-in, or the profile weight while nothing was logged yet.
    let currentKg: Double
    /// False while `currentKg` is only the weight given in onboarding.
    let hasWeighIns: Bool
    let latestDayKey: String?
    /// The first weigh-in — the start of the change shown everywhere.
    let startKg: Double
    let startDayKey: String?
    /// Current minus start; nil until weigh-ins exist on two different days.
    let changeKg: Double?
    let goal: WeightGoalProgress?

    /// True when the change moves toward the goal (colours the change green).
    var changeIsProgress: Bool {
        guard let changeKg, let goal else { return false }
        return goal.direction == .lose ? changeKg < 0 : changeKg > 0
    }

    static func make(first: WeighIn?, latest: WeighIn?, settings: UserSettings?,
                     today: Date = Date(), calendar: Calendar = .current) -> WeightProgress? {
        guard let currentKg = latest?.weightKg ?? settings?.profileWeightKg, currentKg > 0
        else { return nil }
        let startKg = first?.weightKg ?? currentKg
        var changeKg: Double?
        if let first, let latest, first.dayKey != latest.dayKey {
            changeKg = currentKg - startKg
        }
        return WeightProgress(
            currentKg: currentKg,
            hasWeighIns: latest != nil,
            latestDayKey: latest?.dayKey,
            startKg: startKg,
            startDayKey: first?.dayKey,
            changeKg: changeKg,
            goal: settings.flatMap {
                goal(currentKg: currentKg, startKg: startKg, settings: $0,
                     today: today, calendar: calendar)
            }
        )
    }

    /// The goal date is NOT the date shown at the end of onboarding (that one
    /// was never stored): it is recomputed from the newest weight at the
    /// plan's pace, counted from today — the same `GoalCalculator` /
    /// `GoalForecast` maths the onboarding plan uses, so on day one the two
    /// dates agree. A fixed date would turn into a lie as soon as the real
    /// weigh-ins leave the plan; this one always answers "at my pace, from
    /// where I am now". Do not replace it with a second forecast.
    private static func goal(currentKg: Double, startKg: Double, settings: UserSettings,
                             today: Date, calendar: Calendar) -> WeightGoalProgress? {
        guard let targetKg = settings.profileTargetWeightKg, targetKg > 0 else { return nil }
        // The explicit answer wins; older profiles carry only the target. The
        // weight/target pair cannot replace it: the current weight follows the
        // newest weigh-in (`WeightStore`), so the pair flips once the goal is passed.
        var direction = settings.profileGoal
            ?? GoalCalculator.direction(currentKg: startKg, targetKg: targetKg)
        if let age = settings.profileAge {
            direction = GoalRules.effectiveGoal(direction, age: age)
        }
        guard direction != .maintain else { return nil }

        // Judged on the numbers the user sees: a target of 76 kg reads
        // "167.6 lbs", and a weigh-in of 167.6 lbs (76.02 kg) has reached it.
        let units = settings.unitSystem
        let shownCurrent = WeightFormat.display(currentKg, unitSystem: units)
        let shownTarget = WeightFormat.display(targetKg, unitSystem: units)
        let isReached = direction == .lose ? shownCurrent <= shownTarget : shownCurrent >= shownTarget
        let total = direction == .lose ? startKg - targetKg : targetKg - startKg
        let done = direction == .lose ? startKg - currentKg : currentKg - startKg
        var fraction: Double? = isReached ? 1 : nil
        if !isReached, total > 0 { fraction = min(max(done / total, 0), 1) }

        var pace: Double?
        var date: Date?
        var forecast: [WeightForecastPoint] = []
        if !isReached {
            if let sex = settings.profileSex, let age = settings.profileAge,
               let heightCm = settings.profileHeightCm, let activity = settings.profileActivity {
                let result = GoalCalculator.compute(
                    GoalPlanRequest(sex: sex, age: age, heightCm: heightCm, weightKg: currentKg,
                                    activity: activity, goal: direction, targetWeightKg: targetKg,
                                    weeklyPaceKg: settings.profileWeeklyPaceKg),
                    today: today, calendar: calendar
                )
                pace = result.weeklyPaceKg > 0 ? result.weeklyPaceKg : nil
                date = result.goalDate
                if date != nil { forecast = result.weightForecast }
            } else if let stored = settings.profileWeeklyPaceKg, stored > 0 {
                // A profile without body data: the stored pace, capped like every pace.
                let capped = min(stored, GoalRules.maxWeeklyPace(weightKg: currentKg))
                pace = capped
                date = GoalForecast.goalDate(currentKg: currentKg, targetKg: targetKg,
                                             weeklyPaceKg: capped, from: today, calendar: calendar)
                if let date {
                    forecast = GoalForecast.points(currentKg: currentKg, targetKg: targetKg,
                                                   goalDate: date, from: today, calendar: calendar)
                }
            }
        }
        return WeightGoalProgress(targetKg: targetKg, direction: direction, isReached: isReached,
                                  fraction: fraction, weeklyPaceKg: pace, date: date,
                                  forecast: forecast)
    }
}
