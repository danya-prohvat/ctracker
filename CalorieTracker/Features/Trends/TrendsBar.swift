import Foundation

/// One bar of the calories chart: a single day, or — on the 90-day range —
/// a week averaged over the days that were logged in it.
struct TrendsBar: Identifiable {
    /// Day key of the bar's first day.
    let id: String
    /// Local midnight of the first day … local midnight after the last one.
    let start: Date
    let end: Date
    /// Calories per logged day in the bucket.
    let calories: Double
    /// Mean budget (goal + activity bonus) of those days; nil without a goal.
    let budget: Double?
    let loggedDays: Int

    /// Neutral / green / amber, exactly like that day's ring in the calendar.
    var state: CalendarRingState { CalendarRingState(consumed: calories, target: budget) }
}

/// How many of the period's logged days ended under / on / over the budget.
struct TrendsStateCounts {
    var under = 0, onTarget = 0, over = 0

    subscript(state: CalendarRingState) -> Int {
        switch state {
        case .under: under
        case .onTarget: onTarget
        case .over: over
        }
    }
}

/// Chart-facing views of `TrendsPeriod`. Nothing here re-derives a number
/// the period already holds — the bars only regroup `days`.
extension TrendsPeriod {
    var startDate: Date { DayKey.date(from: startKey) ?? Date() }

    /// Local midnight after the period's last day (exclusive upper bound).
    var endDate: Date {
        let last = DayKey.date(from: endKey) ?? Date()
        return Calendar.current.date(byAdding: .day, value: 1, to: last) ?? last
    }

    /// Mean activity bonus inside `averageBudget` (0 without one).
    func averageBonus(goal: Double?) -> Double {
        guard let goal, let averageBudget else { return 0 }
        return max(0, averageBudget - goal)
    }

    /// Today is left out while it is still under: the day isn't over.
    var stateCounts: TrendsStateCounts {
        var counts = TrendsStateCounts()
        for day in days {
            switch CalendarRingState(consumed: day.calories, target: day.budget) {
            case .under: if day.dayKey != todayKey { counts.under += 1 }
            case .onTarget: counts.onTarget += 1
            case .over: counts.over += 1
            }
        }
        return counts
    }

    /// Where the calories chart's time axis starts: the period's first day,
    /// or — when the oldest bucket is short (90 days = 12 weeks + 6 days) —
    /// that bucket's nominal start, so every bar gets the same width.
    func chartStart(bucketDays: Int) -> Date {
        let size = max(1, bucketDays)
        let span = (dayCount + size - 1) / size * size
        return Calendar.current.date(byAdding: .day, value: -span, to: endDate) ?? startDate
    }

    /// Bars oldest first. `bucketDays == 1` → one bar per logged day. Larger
    /// buckets are cut backwards from the period's last day, so the newest
    /// bar is always a full "last N days"; only the oldest may hold fewer
    /// days (it keeps its full slot on the axis, see `chartStart`).
    /// A bucket without a logged day yields no bar — a gap, never a zero.
    func bars(bucketDays: Int) -> [TrendsBar] {
        let calendar = Calendar.current
        let size = max(1, bucketDays)
        guard let lastDay = DayKey.date(from: endKey) else { return [] }
        var buckets: [Int: [TrendDay]] = [:]
        for day in days {
            guard let date = DayKey.date(from: day.dayKey),
                  let back = calendar.dateComponents([.day], from: date, to: lastDay).day,
                  back >= 0 else { continue }
            buckets[back / size, default: []].append(day)
        }
        return buckets.compactMap { index, members -> TrendsBar? in
            // Bucket `index` covers the days `index*size … index*size+size-1` back.
            let oldestBack = index * size + size - 1
            guard let start = calendar.date(byAdding: .day, value: -oldestBack, to: lastDay),
                  let end = calendar.date(byAdding: .day, value: -(index * size) + 1, to: lastDay)
            else { return nil }
            let budgets = members.compactMap(\.budget)
            return TrendsBar(
                id: DayKey.string(from: start),
                start: start,
                end: end,
                calories: members.reduce(0) { $0 + $1.calories } / Double(members.count),
                budget: budgets.isEmpty ? nil : budgets.reduce(0, +) / Double(budgets.count),
                loggedDays: members.count
            )
        }
        .sorted { $0.start < $1.start }
    }
}
