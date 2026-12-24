import Foundation

/// Per-day averages over a period, computed only across days that have entries.
struct CalendarPeriodStats {
    var avgCalories: Double
    var avgProtein: Double
    var avgFat: Double
    var avgCarbs: Double
}

/// Daily targets the averages are compared against — drives the "avg / goal"
/// line and the progress bar. Any goal may be absent.
struct CalendarStatGoals {
    /// The average calorie *budget* of the averaged days — the goal plus
    /// their mean activity bonus (`CalorieBudget`, release 1.1), so the
    /// average eaten is judged against the same targets as the day rings.
    var calories: Double?
    var protein: Double?
    var fat: Double?
    var carbs: Double?
    /// Mean activity bonus inside `calories` (kcal a day). Above zero the
    /// calories card says so ("+285"), otherwise "/ 2,285" next to a goal of
    /// 2,000 would be a riddle.
    var activityBonus: Double = 0
}
