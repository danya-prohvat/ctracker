import Foundation

/// Everything the calendar tab derives from one visible period
/// (`CalendarPeriodData.snapshot`).
struct CalendarPeriodSnapshot {
    var kcalByDay: [String: Double] = [:]
    /// Stored active kcal per day (`ActivityStore`) for EVERY day of the period:
    /// each ring compares its day with that day's own budget (release 1.1).
    var activeKcalByDay: [String: Double] = [:]
    var stats: CalendarPeriodStats?
    /// Mean stored active kcal over the days `stats` averages (unlocked days
    /// with entries) — what turns the goal into the period's average budget.
    var averageActiveKcal = 0.0
    var nutrientAverages: [NutrientPeriodAverage] = []
    var fullyLocked = false
}

/// Calorie targets of the period. Read live from `settings`, so a changed
/// goal or "add activity calories" preference needs no new fetch; the sums
/// always come from `CalorieBudget`, never from adding numbers here.
extension CalendarPeriodSnapshot {
    /// A day's target for its ring: the goal plus that day's own stored
    /// activity — never the bare goal. Nil when no calorie goal is set.
    func calorieBudget(on dayKey: String, settings: UserSettings?) -> Double? {
        CalorieBudget.total(goal: settings?.calorieGoal,
                            activeKcal: activeKcalByDay[dayKey] ?? 0, settings: settings)
    }

    /// Daily targets the stat cards compare their averages against. Calories
    /// use the average budget of the averaged days: the goal plus their mean
    /// activity bonus. Average eaten vs average budget is the same comparison
    /// as the day rings summed up, and the one the Trends screen makes
    /// (`TrendsPeriod.averageBudget`). The bonus is linear in the active kcal,
    /// so the budget of the mean equals the mean of the budgets.
    func statGoals(settings: UserSettings?) -> CalendarStatGoals {
        CalendarStatGoals(
            calories: CalorieBudget.total(goal: settings?.calorieGoal,
                                          activeKcal: averageActiveKcal, settings: settings),
            protein: settings?.proteinGoal,
            fat: settings?.fatGoal,
            carbs: settings?.carbGoal,
            activityBonus: CalorieBudget.bonus(activeKcal: averageActiveKcal, settings: settings)
        )
    }
}
