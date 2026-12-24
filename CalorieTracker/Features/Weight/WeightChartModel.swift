import Foundation

/// One plotted weight: noon of its day, in the user's units.
struct WeightChartPoint: Identifiable, Equatable {
    let date: Date
    let value: Double
    var id: Date { date }
}

/// Everything the weight chart draws, in the user's units: the weigh-ins of
/// the chosen span, the forecast from the newest one to the goal date, the
/// goal line, and both axis domains. Pure data — `WeightChart` only renders.
struct WeightChartModel: Equatable {
    var points: [WeightChartPoint] = []
    /// Dashed continuation: starts at the newest weigh-in, ends on the goal
    /// date (or at the right edge when the goal is further than the chart
    /// reasonably shows). Empty without a goal date.
    var forecast: [WeightChartPoint] = []
    /// The forecast's last point when it really is the goal (not a cut).
    var goalPoint: WeightChartPoint?
    var goalValue: Double?
    /// Lose: the goal line runs along the bottom, its label sits above it.
    var goalIsBelow = true
    var xDomain: ClosedRange<Date>
    var yDomain: ClosedRange<Double>
    /// Dot size of the individual weigh-ins: full while they have room,
    /// smaller when tighter, nil once they would merge into a band.
    var pointDiameter: Double?

    /// Change across the shown weigh-ins (last minus first), nil with fewer than two.
    var periodDelta: Double? {
        guard let first = points.first, let last = points.last, first != last else { return nil }
        return Format.round1(last.value - first.value)
    }

    /// The weigh-in nearest to a tapped date.
    func point(nearest date: Date) -> WeightChartPoint? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    static func make(entries: [WeighIn], progress: WeightProgress?, range: WeightRange,
                     unitSystem: UnitSystem, today: Date = Date(),
                     calendar: Calendar = .current) -> WeightChartModel {
        let startOfToday = calendar.startOfDay(for: today)
        func noon(_ date: Date) -> Date {
            calendar.date(byAdding: .hour, value: 12, to: calendar.startOfDay(for: date)) ?? date
        }
        func shown(_ kg: Double) -> Double { WeightFormat.display(kg, unitSystem: unitSystem) }
        func days(_ count: Int, from date: Date) -> Date {
            calendar.date(byAdding: .day, value: count, to: date) ?? date
        }

        // `entries`: one per day, oldest first (`WeighIn.merged`).
        let points = entries.compactMap { entry -> WeightChartPoint? in
            guard let day = DayKey.date(from: entry.dayKey) else { return nil }
            return WeightChartPoint(date: noon(day), value: shown(entry.weightKg))
        }

        // History: from the first shown weigh-in — at least a week back, and
        // never further than the range — to the end of today.
        let weekAgo = days(-6, from: startOfToday)
        var start = min(points.first.map { calendar.startOfDay(for: $0.date) } ?? weekAgo, weekAgo)
        if let span = range.days { start = max(start, days(-(span - 1), from: startOfToday)) }
        var end = days(1, from: startOfToday)
        let historyDays = (calendar.dateComponents([.day], from: start, to: startOfToday).day ?? 0) + 1

        var model = WeightChartModel(points: points, xDomain: start...end, yDomain: 0...1)
        if let goal = progress?.goal {
            model.goalValue = shown(goal.targetKg)
            model.goalIsBelow = goal.direction == .lose
            if let goalDate = goal.date, !goal.forecast.isEmpty {
                // The whole way to the goal date while the real data keeps
                // about a quarter of the width. A goal further away would
                // squeeze it into a sliver: then the line only runs on for
                // as long as the history is, toward the goal rule.
                let goalDays = calendar.dateComponents([.day], from: startOfToday, to: goalDate).day ?? 0
                let reach = goalDays <= max(historyDays * 3, 90) ? goalDays : max(historyDays, 30)
                let horizon = noon(days(reach, from: startOfToday))
                var line = goal.forecast.map { WeightChartPoint(date: noon($0.date), value: shown($0.weightKg)) }
                if let last = points.last, let first = line.first, last.date < first.date {
                    line.insert(last, at: 0)
                }
                model.forecast = clip(line, at: horizon)
                if noon(goalDate) <= horizon { model.goalPoint = model.forecast.last }
                end = max(end, model.forecast.last?.date ?? end)
            }
        }

        // A little air on both sides so the end dots are not cut by the plot edge.
        let span = end.timeIntervalSince(start)
        model.xDomain = start.addingTimeInterval(-span * 0.03)...end.addingTimeInterval(span * 0.04)
        // Average gap between weigh-ins on a plot about 300 pt wide.
        if let first = points.first, let last = points.last, points.count > 1 {
            let gap = 300 * last.date.timeIntervalSince(first.date) / Double(points.count - 1) / span
            model.pointDiameter = gap >= 9 ? 7 : (gap >= 6 ? 5 : nil)
        }

        var values = points.map(\.value) + model.forecast.map(\.value)
        if let goalValue = model.goalValue { values.append(goalValue) }
        if let low = values.min(), let high = values.max() {
            let pad = max((high - low) * 0.15, unitSystem == .us ? 1 : 0.5)
            model.yDomain = (low - pad)...(high + pad)
        }
        return model
    }

    /// Cuts a polyline at `limit`, interpolating the last visible segment.
    private static func clip(_ line: [WeightChartPoint], at limit: Date) -> [WeightChartPoint] {
        guard let last = line.last, last.date > limit else { return line }
        var result: [WeightChartPoint] = []
        for point in line {
            guard point.date > limit else { result.append(point); continue }
            if let previous = result.last, point.date > previous.date {
                let share = limit.timeIntervalSince(previous.date) / point.date.timeIntervalSince(previous.date)
                result.append(WeightChartPoint(
                    date: limit, value: previous.value + (point.value - previous.value) * share))
            }
            break
        }
        return result
    }
}
