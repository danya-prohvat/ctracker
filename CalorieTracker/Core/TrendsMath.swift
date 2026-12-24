import Foundation
import SwiftData

/// One logged day inside a trends period.
struct TrendDay: Identifiable {
    let dayKey: String
    var calories = 0.0, protein = 0.0, fat = 0.0, carbs = 0.0
    /// Calorie goal + that day's activity bonus; nil when no goal is set.
    var budget: Double?
    var id: String { dayKey }
}

/// A "reach the goal" nutrient that stayed low on some of the period's days.
struct NutrientShortfall: Identifiable {
    let def: NutrientDef
    /// Days under `TrendsMath.lowShare` of the goal / days that had data —
    /// both without today while today is still low.
    let daysBelow: Int
    let daysCounted: Int
    /// Mean daily intake over the days that had data, today included.
    let average: Double
    let goal: Double
    /// A key nutrient the free tier only teases: show it locked → paywall.
    var locked = false
    var id: String { def.id }
}

/// Everything the Trends screen and the weekly summary show for one period —
/// one source, so both always agree on the numbers.
struct TrendsPeriod {
    let startKey: String
    let endKey: String
    /// Calendar days the period spans (7 / 30 / 90).
    let dayCount: Int
    /// Days with at least one diary entry, oldest first.
    var days: [TrendDay] = []
    /// Per logged day, like the calendar's averages; nil when nothing is logged.
    var averages: CalendarPeriodStats?
    /// Mean budget of the logged days; nil when no calorie goal is set.
    var averageBudget: Double?
    /// Worst first.
    var shortfalls: [NutrientShortfall] = []
    /// Some nutrient the user may read had a day to judge.
    var judgedNutrients = false
    /// "Today" when the period was computed: that day may still be unfinished.
    var todayKey: String?
}

@MainActor
enum TrendsMath {
    /// A day counts as "low" below this share of the goal — the same line the
    /// calendar rings draw between "under" and "on target".
    static let lowShare = CalendarRingState.underThreshold

    /// The `days` calendar days ending on `endKey`, inclusive.
    static func period(endingOn endKey: String, days: Int,
                       in context: ModelContext, settings: UserSettings) -> TrendsPeriod {
        let end = DayKey.date(from: endKey) ?? Date()
        let start = Calendar.current.date(byAdding: .day, value: -(days - 1), to: end) ?? end
        let startKey = DayKey.string(from: start)
        let descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.dayKey >= startKey && $0.dayKey <= endKey }
        )
        let entries = (try? context.fetch(descriptor)) ?? []
        let activity = ActivityStore.activeKcalByDay(from: startKey, to: endKey, in: context)

        var byKey: [String: TrendDay] = [:]
        for entry in entries {
            var day = byKey[entry.dayKey] ?? TrendDay(dayKey: entry.dayKey)
            day.calories += entry.calories
            day.protein += entry.protein
            day.fat += entry.fat
            day.carbs += entry.carbs
            byKey[entry.dayKey] = day
        }
        let logged = byKey.values.sorted { $0.dayKey < $1.dayKey }.map { day -> TrendDay in
            var day = day
            day.budget = CalorieBudget.total(goal: settings.calorieGoal,
                                             activeKcal: activity[day.dayKey] ?? 0,
                                             settings: settings)
            return day
        }
        let budgets = logged.compactMap(\.budget)
        let todayKey = DayKey.today
        let nutrients = shortfalls(of: entries, todayKey: todayKey, settings: settings)
        return TrendsPeriod(
            startKey: startKey, endKey: endKey, dayCount: days, days: logged,
            averages: CalendarPeriodData.macroAverages(of: entries),
            averageBudget: budgets.isEmpty ? nil : budgets.reduce(0, +) / Double(budgets.count),
            shortfalls: nutrients.rows, judgedNutrients: nutrients.judged, todayKey: todayKey
        )
    }

    /// First and last day keys of the last full week before the week holding
    /// `todayKey` — the week the weekly summary reports. Weeks start on the
    /// user's own first weekday (Monday in most regions, Sunday in the US).
    static func previousWeek(before todayKey: String) -> (startKey: String, endKey: String)? {
        let calendar = Calendar.current
        guard let today = DayKey.date(from: todayKey),
              let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today),
              let start = calendar.date(byAdding: .day, value: -7, to: thisWeek.start),
              let end = calendar.date(byAdding: .day, value: -1, to: thisWeek.start)
        else { return nil }
        return (DayKey.string(from: start), DayKey.string(from: end))
    }

    /// One nutrient's running totals over a set of days.
    private struct Tally {
        /// Every day with data, an unfinished today included — the average.
        var sum = 0.0, days = 0
        /// Days that can be judged, and how many of them were low.
        var judged = 0, below = 0

        /// A low today is still open (dinner may fix it): it feeds the
        /// average but is neither a low day nor a counted one.
        mutating func add(_ total: Double, low: Bool, isToday: Bool) {
            sum += total
            days += 1
            if low && isToday { return }
            judged += 1
            if low { below += 1 }
        }
    }

    /// A day feeds a nutrient only when some entry carries data for it — "no
    /// data" is never read as zero. Which days count, and whether the row is
    /// open, is decided by what the user may read *now*:
    /// - unlocked key nutrient → every day, tracked then or not, so buying
    ///   Premium opens the locked row with the very same numbers;
    /// - any other unlocked nutrient → the days it was tracked;
    /// - not unlocked, but tracked on some day (Premium that ended) → open,
    ///   from those days only: nothing newer leaks;
    /// - not unlocked key nutrient, never tracked → locked teaser, every day.
    ///
    /// `judged`: some readable nutrient had a day to judge — tells "nothing
    /// ran low" from "nothing to go by".
    private static func shortfalls(of entries: [DiaryEntry], todayKey: String,
                                   settings: UserSettings) -> (rows: [NutrientShortfall], judged: Bool) {
        let keyIDs = Set(settings.keyNutrientIDs)
        var everyDay: [String: Tally] = [:]
        var trackedDays: [String: Tally] = [:]
        for (dayKey, dayEntries) in Dictionary(grouping: entries, by: \.dayKey) {
            let tracked = Set(settings.enabledNutrientIDs(on: dayKey))
            for id in tracked.union(keyIDs) {
                guard let goal = settings.goal(for: id), goal > 0 else { continue }
                let values = dayEntries.compactMap { $0.microValue(id) }
                guard !values.isEmpty else { continue }
                let total = values.reduce(0, +)
                let low = total < goal * lowShare
                everyDay[id, default: Tally()].add(total, low: low, isToday: dayKey == todayKey)
                if tracked.contains(id) {
                    trackedDays[id, default: Tally()].add(total, low: low, isToday: dayKey == todayKey)
                }
            }
        }
        var judged = false
        let rows = NutrientCatalog.all.compactMap { def -> NutrientShortfall? in
            guard def.kind == .goal, let goal = settings.goal(for: def.id) else { return nil }
            let unlocked = PremiumGate.isNutrientUnlocked(def.id, settings: settings)
            let own = unlocked && keyIDs.contains(def.id) ? everyDay[def.id] : trackedDays[def.id]
            let locked = !unlocked && own == nil
            guard let tally = locked ? everyDay[def.id] : own else { return nil }
            if !locked, tally.judged > 0 { judged = true }
            guard tally.below > 0 else { return nil }
            return NutrientShortfall(
                def: def, daysBelow: tally.below, daysCounted: tally.judged,
                average: tally.sum / Double(tally.days), goal: goal, locked: locked
            )
        }
        // Share of low days, discounted while the nutrient was seen on fewer
        // than three days: "low 1 of 1" must not outrank "low 4 of 6".
        func weight(_ row: NutrientShortfall) -> Double {
            let share = Double(row.daysBelow) / Double(row.daysCounted)
            return share * min(1, Double(row.daysCounted) / 3)
        }
        let sorted = rows.sorted {
            let (a, b) = (weight($0), weight($1))
            return a != b ? a > b : $0.average / $0.goal < $1.average / $1.goal
        }
        return (sorted, judged)
    }
}
