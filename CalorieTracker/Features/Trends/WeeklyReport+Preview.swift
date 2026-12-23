import Foundation

/// A fixed week for SwiftUI previews — no model container needed: six
/// logged days in every ring state, one open nutrient to watch and one
/// locked key nutrient (the free tier's teaser).
extension WeeklyReport {
    static let preview: WeeklyReport = {
        let start = Calendar.current.date(byAdding: .day, value: -9, to: Date()) ?? Date()
        let keys = (0..<7).map { offset in
            DayKey.string(from: Calendar.current.date(byAdding: .day, value: offset, to: start) ?? start)
        }
        let calories: [Double?] = [1450, 2620, 2040, nil, 2380, 1930, 2110]
        let days = zip(keys, calories).compactMap { key, kcal -> TrendDay? in
            guard let kcal else { return nil }
            return TrendDay(dayKey: key, calories: kcal, protein: kcal * 0.07, fat: kcal * 0.035,
                            carbs: kcal * 0.11, budget: 2300)
        }
        let shortfalls = [("fiber", 5, 6, 17.0, false), ("magnesium", 6, 6, 190.0, true)]
            .compactMap { id, below, counted, average, locked -> NutrientShortfall? in
                guard let def = NutrientCatalog.def(id), let goal = def.defaultDV else { return nil }
                return NutrientShortfall(def: def, daysBelow: below, daysCounted: counted,
                                         average: average, goal: goal, locked: locked)
            }
        let period = TrendsPeriod(
            startKey: keys[0], endKey: keys[6], dayCount: 7, days: days,
            averages: CalendarPeriodStats(avgCalories: 2088, avgProtein: 146, avgFat: 73, avgCarbs: 230),
            averageBudget: 2300, shortfalls: shortfalls
        )
        return WeeklyReport(startKey: keys[0], endKey: keys[6], period: period,
                            proteinGoal: 150, fatGoal: 67, carbGoal: 200,
                            weight: WeeklyWeightChange(latestKg: 82.7, baselineKg: 83.1))
    }()
}
