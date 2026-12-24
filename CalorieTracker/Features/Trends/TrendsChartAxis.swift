import Foundation

/// Geometry shared by the Trends charts: bar spans, y ticks and the dates
/// the time axis labels. Pure functions — no views, no formatting.
enum TrendsChartAxis {
    /// The bar's slot shrunk on both sides, so neighbours don't touch: wide
    /// chunky columns on 7 days, slim ones on 30, week-wide ones on 90.
    static func inset(_ bar: TrendsBar, range: TrendsRange) -> ClosedRange<Date> {
        let share: Double = switch range {
        case .week: 0.21
        case .month: 0.16
        case .quarter: 0.12
        }
        let gap = bar.end.timeIntervalSince(bar.start) * share
        return bar.start.addingTimeInterval(gap)...bar.end.addingTimeInterval(-gap)
    }

    /// Head-room above the tallest bar, the baseline and one to four round
    /// grid lines under the top (1 000 / 2 000 for a typical day). The step
    /// grows with the peak, so a mistyped quantity can't flood the chart.
    static func yScale(peak: Double) -> (top: Double, ticks: [Double]) {
        let headroom = peak * 1.07
        let step: Double = switch peak {
        case ..<1300: 500
        case ..<4400: 1000
        default: max(2000, niceStep(top: headroom))
        }
        let top = max(step, headroom)
        return (top, Array(stride(from: 0, through: top, by: step)))
    }

    /// The smallest 1, 2 or 5 × 10ⁿ that puts at most four lines under `top`.
    private static func niceStep(top: Double) -> Double {
        let magnitude = pow(10, floor(log10(top / 5)))
        return [1, 2, 5].map { $0 * magnitude }.first { top / $0 < 5 } ?? 10 * magnitude
    }

    /// Noon of every day in the period — where a weekday letter sits.
    static func dayMiddles(from start: Date, to end: Date) -> [Date] {
        days(from: start, to: end, step: 1).map { $0.addingTimeInterval(12 * 3600) }
    }

    /// Every seventh day from the period's start, leaving the tail free so
    /// the last label has room before the chart's edge.
    static func weekStarts(from start: Date, to end: Date) -> [Date] {
        let limit = end.addingTimeInterval(-5 * 86_400)
        return days(from: start, to: end, step: 7).filter { $0 < limit }
    }

    /// The first day of each month inside the period, with the same tail rule.
    static func monthStarts(from start: Date, to end: Date) -> [Date] {
        let calendar = Calendar.current
        let limit = end.addingTimeInterval(-9 * 86_400)
        var result: [Date] = []
        var cursor = calendar.dateInterval(of: .month, for: start)?.start ?? start
        while cursor < limit {
            if cursor >= start { result.append(cursor) }
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    private static func days(from start: Date, to end: Date, step: Int) -> [Date] {
        let calendar = Calendar.current
        var result: [Date] = []
        var cursor = start
        while cursor < end {
            result.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: step, to: cursor) else { break }
            cursor = next
        }
        return result
    }
}

/// Names of plot dimensions that only anchor a mark (where a bar starts, the
/// floor of an area). They are never shown or read out, so they are plain
/// strings: a literal here would be extracted into the String Catalog.
enum TrendsPlotAnchor {
    static let start = String("Start")
    static let end = String("End")
    static let base = String("Base")
    static let floor = String("Floor")
}
