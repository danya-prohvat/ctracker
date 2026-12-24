import Foundation
import SwiftData

/// One weigh-in as the weight card plots it — a value copy, so the snapshot
/// never holds on to live models.
struct TrendsWeightPoint: Identifiable {
    let dayKey: String
    let date: Date
    let kg: Double
    var id: String { dayKey }
}

/// Everything the Trends tab shows for one range, computed in one go. The
/// numbers come from `TrendsMath.period` (shared with the weekly summary);
/// this type only adds what the screen needs on top: chart bars, the
/// period's weigh-ins and whether any nutrient goal had data at all.
struct TrendsSnapshot {
    let range: TrendsRange
    let period: TrendsPeriod
    let bars: [TrendsBar]
    let weights: [TrendsWeightPoint]
    /// False when no logged food carried data for a readable "reach the goal"
    /// nutrient, or only an unfinished today did — then an empty shortfall
    /// list means "nothing to judge", not "nothing running low".
    let hasNutrientData: Bool

    /// Nothing logged in the range: the screen shows its empty state.
    var isEmpty: Bool { period.days.isEmpty }

    /// Left edge of the calories chart (see `TrendsPeriod.chartStart`).
    var chartStart: Date { period.chartStart(bucketDays: range.bucketDays) }

    @MainActor
    static func load(range: TrendsRange, todayKey: String,
                     context: ModelContext, settings: UserSettings) -> TrendsSnapshot {
        let period = TrendsMath.period(endingOn: todayKey, days: range.days,
                                       in: context, settings: settings)
        let endKey = period.endKey
        let weights = WeightStore.entries(since: period.startKey, in: context)
            .filter { $0.dayKey <= endKey }
            .compactMap { entry in
                DayKey.date(from: entry.dayKey).map {
                    TrendsWeightPoint(dayKey: entry.dayKey, date: $0, kg: entry.weightKg)
                }
            }
        let snapshot = TrendsSnapshot(
            range: range,
            period: period,
            bars: period.bars(bucketDays: range.bucketDays),
            weights: weights,
            hasNutrientData: period.judgedNutrients
        )
        #if DEBUG
        return TrendsDebug.adjusted(snapshot)
        #else
        return snapshot
        #endif
    }
}
