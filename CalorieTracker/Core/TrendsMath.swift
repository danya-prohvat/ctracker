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
    /// Days under `TrendsMath.lowShare` of the goal / days that had data.
    let daysBelow: Int
    let daysCounted: Int
    /// Mean daily intake over the counted days.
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
        return TrendsPeriod(
            startKey: startKey, endKey: endKey, dayCount: days, days: logged,
            averages: CalendarPeriodData.macroAverages(of: entries),
            averageBudget: budgets.isEmpty ? nil : budgets.reduce(0, +) / Double(budgets.count),
            shortfalls: shortfalls(of: entries, settings: settings)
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

    /// Same counting rules as the calendar's nutrient averages: a day feeds a
    /// nutrient only when it was tracked that day (or is a teaser) and some
    /// entry carries data for it — "no data" is never read as zero.
    private static func shortfalls(of entries: [DiaryEntry], settings: UserSettings) -> [NutrientShortfall] {
        let teasers = NutrientAccessPolicy.teaserNutrientIDs(settings: settings)
        var acc: [String: (sum: Double, days: Int, below: Int)] = [:]
        var trackedSomeDay = Set<String>()
        for (dayKey, dayEntries) in Dictionary(grouping: entries, by: \.dayKey) {
            let enabled = settings.enabledNutrientIDs(on: dayKey)
            for id in enabled + teasers.filter({ !enabled.contains($0) }) {
                guard let goal = settings.goal(for: id), goal > 0 else { continue }
                let values = dayEntries.compactMap { $0.microValue(id) }
                guard !values.isEmpty else { continue }
                let total = values.reduce(0, +)
                var bucket = acc[id] ?? (sum: 0, days: 0, below: 0)
                bucket.sum += total
                bucket.days += 1
                if total < goal * lowShare { bucket.below += 1 }
                acc[id] = bucket
                if enabled.contains(id) { trackedSomeDay.insert(id) }
            }
        }
        let rows = NutrientCatalog.all.compactMap { def -> NutrientShortfall? in
            guard def.kind == .goal, let bucket = acc[def.id], bucket.below > 0,
                  let goal = settings.goal(for: def.id) else { return nil }
            return NutrientShortfall(
                def: def, daysBelow: bucket.below, daysCounted: bucket.days,
                average: bucket.sum / Double(bucket.days), goal: goal,
                locked: !trackedSomeDay.contains(def.id)
                    && !NutrientAccessPolicy.isUnlocked(def.id, settings: settings)
            )
        }
        // Share of low days, discounted while the nutrient was seen on fewer
        // than three days: "low 1 of 1" must not outrank "low 4 of 6".
        func weight(_ row: NutrientShortfall) -> Double {
            let share = Double(row.daysBelow) / Double(row.daysCounted)
            return share * min(1, Double(row.daysCounted) / 3)
        }
        return rows.sorted {
            let (a, b) = (weight($0), weight($1))
            return a != b ? a > b : $0.average / $0.goal < $1.average / $1.goal
        }
    }
}
