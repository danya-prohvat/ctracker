import Foundation

/// One weekly point of the expected weight curve.
struct WeightForecastPoint: Identifiable, Equatable {
    let week: Int
    let date: Date
    let weightKg: Double
    var id: Int { week }
}

/// Goal date and weekly weight forecast (onboarding v2, 2026-11-12). The
/// curve is slightly front-loaded: the first two weeks move 1.5× faster
/// (water weight), then it is linear to the target on the goal date.
enum GoalForecast {
    static let frontLoadedWeeks = 2
    static let frontLoadFactor = 1.5
    /// Flat forecast length when there is no goal date (maintain).
    static let maintainWeeks = 8

    /// Days from the start of today to the target at the given pace, rounded
    /// up to whole days. Nil without a target, a change or a pace.
    static func goalDate(
        currentKg: Double, targetKg: Double?, weeklyPaceKg: Double,
        from today: Date, calendar: Calendar
    ) -> Date? {
        guard let targetKg, weeklyPaceKg > 0 else { return nil }
        let diff = abs(targetKg - currentKg)
        guard diff > 0 else { return nil }
        let days = Int((diff / weeklyPaceKg * 7).rounded(.up))
        return calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: today))
    }

    /// Weekly points from today (week 0) to the goal date (last point, exactly
    /// the target). Without a goal date the line stays flat for `maintainWeeks`.
    static func points(
        currentKg: Double, targetKg: Double, goalDate: Date?,
        from today: Date, calendar: Calendar
    ) -> [WeightForecastPoint] {
        let start = calendar.startOfDay(for: today)
        guard let goalDate, goalDate > start else {
            return (0...maintainWeeks).map { week in
                WeightForecastPoint(
                    week: week,
                    date: calendar.date(byAdding: .day, value: week * 7, to: start) ?? start,
                    weightKg: currentKg
                )
            }
        }
        let days = calendar.dateComponents([.day], from: start, to: goalDate).day ?? 0
        let weeks = max(1, Int((Double(days) / 7).rounded(.up)))
        let weights = (1...weeks).map { week in
            weeks > frontLoadedWeeks && week <= frontLoadedWeeks ? frontLoadFactor : 1.0
        }
        let total = weights.reduce(0, +)
        var cumulative = 0.0
        var result = [WeightForecastPoint(week: 0, date: start, weightKg: currentKg)]
        for week in 1...weeks {
            cumulative += weights[week - 1]
            let date = week == weeks
                ? goalDate
                : (calendar.date(byAdding: .day, value: week * 7, to: start) ?? goalDate)
            result.append(WeightForecastPoint(
                week: week,
                date: date,
                weightKg: currentKg + (targetKg - currentKg) * cumulative / total
            ))
        }
        return result
    }
}
