import Foundation
import SwiftData

/// One day of the reported week; `day` is nil when nothing was logged.
struct WeeklyDaySlot: Identifiable {
    let dayKey: String
    let date: Date
    let day: TrendDay?
    var id: String { dayKey }

    /// Ring-state colour language of the calendar: neutral / green / amber.
    var state: CalendarRingState? {
        day.map { CalendarRingState(consumed: $0.calories, target: $0.budget) }
    }
}

extension Array where Element == WeeklyDaySlot {
    /// What a day bar is measured against: the biggest day or budget.
    var tallestValue: Double {
        var top = 1.0
        for slot in self {
            guard let day = slot.day else { continue }
            top = Swift.max(top, day.calories, day.budget ?? 0)
        }
        return top
    }
}

/// One finished week as the Today card, the report sheet and the weekly
/// notification read it (release 1.1). Every number comes from
/// `TrendsMath.period` — the same source as the Trends tab — so the summary
/// and Trends always agree.
struct WeeklyReport {
    /// A week is reported (card + notification) only from this many logged days.
    static let minLoggedDays = 3

    let startKey: String
    let endKey: String
    let period: TrendsPeriod
    /// Macro goals at load time (nil = not set).
    var proteinGoal: Double?
    var fatGoal: Double?
    var carbGoal: Double?
    var weight: WeeklyWeightChange?

    var loggedDays: Int { period.days.count }
    var isWorthShowing: Bool { loggedDays >= Self.minLoggedDays }
    var startDate: Date { DayKey.date(from: startKey) ?? Date() }

    /// "14 – 20 Dec" in the app's language. No year, unlike the calendar's
    /// week label — the summary is always about last week; only a week that
    /// spans New Year gets both years from the system format.
    func rangeLabel(locale: Locale) -> String {
        let end = DayKey.date(from: endKey) ?? startDate
        return (startDate..<max(end, startDate.addingTimeInterval(1)))
            .formatted(Date.IntervalFormatStyle(locale: locale).month(.abbreviated).day())
    }

    /// The seven days in week order, logged or not.
    var slots: [WeeklyDaySlot] {
        let byKey = Dictionary(uniqueKeysWithValues: period.days.map { ($0.dayKey, $0) })
        return (0..<7).compactMap { offset in
            guard let date = Calendar.current.date(byAdding: .day, value: offset, to: startDate) else {
                return nil
            }
            let key = DayKey.string(from: date)
            return WeeklyDaySlot(dayKey: key, date: date, day: byKey[key])
        }
    }

    /// Days whose calories landed inside the calendar's "on target" band of
    /// that day's budget (goal + activity).
    var onTargetDays: Int {
        period.days.filter {
            CalendarRingState(consumed: $0.calories, target: $0.budget) == .onTarget
        }.count
    }

    /// Days that reached the protein goal (whole grams, as displayed).
    var proteinGoalDays: Int {
        guard let goal = proteinGoal, goal > 0 else { return 0 }
        return period.days.filter { $0.protein.rounded() >= goal.rounded() }.count
    }

    /// Shortfalls worth a line: low on at least half of the days that had
    /// data. Worst first, as `TrendsMath` orders them.
    var watchList: [NutrientShortfall] {
        period.shortfalls.filter { $0.daysBelow * 2 >= $0.daysCounted }
    }

    /// The best thing to say about the week; nil when there is nothing to
    /// praise. Calories win a tie — they are the app's core metric.
    var positiveHighlight: WeeklyHighlight? {
        let (calories, protein) = (onTargetDays, proteinGoalDays)
        if protein > calories { return .proteinGoalMet(days: protein) }
        return calories > 0 ? .caloriesOnTarget(days: calories) : nil
    }

    /// The first nutrient to watch that this tier may read.
    var watchHighlight: WeeklyHighlight? {
        watchList.first { !$0.locked }.map(WeeklyHighlight.low)
    }

    /// The first key nutrient the free tier only teases — the Premium entry.
    var lockedTeaser: NutrientShortfall? {
        watchList.first { $0.locked }
    }
}

enum WeeklyHighlight: Identifiable {
    case caloriesOnTarget(days: Int)
    case proteinGoalMet(days: Int)
    case low(NutrientShortfall)

    var id: String {
        switch self {
        case .caloriesOnTarget: "calories"
        case .proteinGoalMet: "protein"
        case .low(let shortfall): shortfall.id
        }
    }
}

/// Weight over the reported week: its last weigh-in against the last one
/// before it (at most a week earlier), else against its own first weigh-in.
struct WeeklyWeightChange {
    let latestKg: Double
    /// Nil when the week holds a single weigh-in and nothing precedes it.
    let baselineKg: Double?

    /// Change in the unit the user reads, rounded like the two values shown.
    func delta(unitSystem: UnitSystem) -> Double? {
        guard let baselineKg else { return nil }
        let convert: (Double) -> Double = unitSystem == .us ? BodyUnits.lbs(fromKg:) : { $0 }
        return Format.round1(Format.round1(convert(latestKg)) - Format.round1(convert(baselineKg)))
    }
}

extension WeeklyReport {
    @MainActor
    static func load(startKey: String, endKey: String, in context: ModelContext,
                     settings: UserSettings) -> WeeklyReport {
        WeeklyReport(
            startKey: startKey, endKey: endKey,
            period: TrendsMath.period(endingOn: endKey, days: 7, in: context, settings: settings),
            proteinGoal: settings.proteinGoal, fatGoal: settings.fatGoal, carbGoal: settings.carbGoal,
            weight: weightChange(startKey: startKey, endKey: endKey, in: context)
        )
    }

    @MainActor
    private static func weightChange(startKey: String, endKey: String,
                                     in context: ModelContext) -> WeeklyWeightChange? {
        guard let start = DayKey.date(from: startKey),
              let lookback = Calendar.current.date(byAdding: .day, value: -7, to: start) else { return nil }
        let entries = WeightStore.entries(since: DayKey.string(from: lookback), in: context)
            .filter { $0.dayKey <= endKey }
        let inWeek = entries.filter { $0.dayKey >= startKey }
        guard let latest = inWeek.last else { return nil }
        let before = entries.last { $0.dayKey < startKey }
        let baseline = before ?? (inWeek.count > 1 ? inWeek.first : nil)
        return WeeklyWeightChange(latestKg: latest.weightKg, baselineKg: baseline?.weightKg)
    }
}
