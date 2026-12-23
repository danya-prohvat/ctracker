import Foundation
import SwiftData

/// One nutrient's mean daily intake over the visible calendar period.
struct NutrientPeriodAverage: Identifiable {
    let def: NutrientDef
    let average: Double
    let goal: Double?
    /// A key nutrient the free tier only teases: shown blurred, tap → paywall.
    var locked = false
    var id: String { def.id }
}

/// Pure period-aggregation for the calendar tab: one fetch per visible period
/// and the per-day averages behind the stat cards and the nutrient history.
/// Kept out of the view so the math stays small and self-contained. Averages
/// are computed over unlocked days only (spec §9), so no aggregate ever leaks
/// data from behind the 30-day wall; per-day rings are not aggregates and show
/// for every day.
enum CalendarPeriodData {

    /// Assembles the tab's whole period state. Day rings (`kcalByDay`) cover
    /// EVERY day, locked ones included — a free user still sees how each old
    /// day went (user decision 2026-09-17); only the day detail is gated.
    /// Averages cover unlocked days only, so no aggregate is computed from
    /// behind the 30-day wall (spec §9). The period counts as fully locked when
    /// even its newest day is out of the window (a period holding today or
    /// recent days always has one unlocked).
    ///
    /// Activity follows the same split (release 1.1): every day's stored
    /// active kcal is returned for its ring, but the average behind the
    /// period's budget is taken over the very days `stats` covers — so
    /// "average eaten vs average budget" compares like with like and nothing
    /// from behind the wall is aggregated.
    @MainActor
    static func snapshot(
        mode: CalendarViewMode, anchor: Date, context: ModelContext,
        settings: UserSettings?, isDayUnlocked: (String) -> Bool
    ) -> CalendarPeriodSnapshot {
        guard let interval = Calendar.current.dateInterval(of: mode.component, for: anchor) else {
            return CalendarPeriodSnapshot()
        }
        let allEntries = fetchEntries(in: interval, context: context)
        var totals: [String: Double] = [:]
        for entry in allEntries {
            totals[entry.dayKey, default: 0] += entry.calories
        }
        let entries = allEntries.filter { isDayUnlocked($0.dayKey) }
        let newestKey = DayKey.string(from: interval.end.addingTimeInterval(-1))
        let activity = ActivityStore.activeKcalByDay(
            from: DayKey.string(from: interval.start), to: newestKey, in: context
        )
        let averagedDays = Set(entries.map(\.dayKey))
        let activeSum = averagedDays.reduce(0) { $0 + (activity[$1] ?? 0) }
        return CalendarPeriodSnapshot(
            kcalByDay: totals,
            activeKcalByDay: activity,
            stats: macroAverages(of: entries),
            averageActiveKcal: averagedDays.isEmpty ? 0 : activeSum / Double(averagedDays.count),
            nutrientAverages: settings.map { nutrientAverages(of: entries, settings: $0) } ?? [],
            fullyLocked: !isDayUnlocked(newestKey)
        )
    }

    /// The most recently written activity record — a one-row "activity
    /// changed" signal for the tab's `@Query`: the Health sync may store
    /// today's energy (or backfill past days) while the calendar is on screen.
    static var latestActivity: FetchDescriptor<DayActivity> {
        var descriptor = FetchDescriptor<DayActivity>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return descriptor
    }

    /// Entries whose `dayKey` falls in `interval`. "yyyy-MM-dd" strings sort
    /// lexicographically, so a string range covers a period spanning two months.
    static func fetchEntries(in interval: DateInterval, context: ModelContext) -> [DiaryEntry] {
        let startKey = DayKey.string(from: interval.start)
        // `interval.end` is the exclusive start of the next period.
        let endKey = DayKey.string(from: interval.end.addingTimeInterval(-1))
        let descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.dayKey >= startKey && $0.dayKey <= endKey }
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Per-day macro averages over the distinct days the entries cover (nil when
    /// empty). Sum ÷ day-count, matching the calorie rings.
    static func macroAverages(of entries: [DiaryEntry]) -> CalendarPeriodStats? {
        guard !entries.isEmpty else { return nil }
        var days: Set<String> = []
        var totalCalories = 0.0, totalProtein = 0.0, totalFat = 0.0, totalCarbs = 0.0
        for entry in entries {
            days.insert(entry.dayKey)
            totalCalories += entry.calories
            totalProtein += entry.protein
            totalFat += entry.fat
            totalCarbs += entry.carbs
        }
        let dayCount = Double(days.count)
        return CalendarPeriodStats(
            avgCalories: totalCalories / dayCount,
            avgProtein: totalProtein / dayCount,
            avgFat: totalFat / dayCount,
            avgCarbs: totalCarbs / dayCount
        )
    }

    /// Per-nutrient mean daily intake over the period, in canonical catalog order.
    /// A day feeds a nutrient's average only when that nutrient was enabled on it
    /// (`enabledNutrientIDs(on:)`) *and* some entry carries data for it — so
    /// changing the tracked set never rewrites past averages, and "no data" days
    /// are not counted as zero (matching `VitaminsMineralsSection`). The
    /// denominator is those contributing days, not the whole period.
    /// Teaser key nutrients (Stage 2) are averaged the same way from the frozen
    /// snapshots and flagged `locked`, so the calendar can blur them.
    static func nutrientAverages(of entries: [DiaryEntry], settings: UserSettings) -> [NutrientPeriodAverage] {
        guard !entries.isEmpty else { return [] }
        let byDay = Dictionary(grouping: entries, by: { $0.dayKey })
        let teasers = NutrientAccessPolicy.teaserNutrientIDs(settings: settings)
        // nutrient id → (running sum of daily totals, count of contributing days)
        var acc: [String: (sum: Double, days: Int)] = [:]
        // Nutrients tracked on at least one contributing day stay readable —
        // history is never gated (spec §2.1 / CLAUDE.md).
        var trackedSomeDay = Set<String>()
        for (dayKey, dayEntries) in byDay {
            let enabled = settings.enabledNutrientIDs(on: dayKey)
            for id in enabled + teasers.filter({ !enabled.contains($0) }) {
                let values = dayEntries.compactMap { $0.microValue(id) }
                guard !values.isEmpty else { continue }   // no data that day → not counted
                var running = acc[id] ?? (sum: 0, days: 0)
                running.sum += values.reduce(0, +)
                running.days += 1
                acc[id] = running
                if enabled.contains(id) { trackedSomeDay.insert(id) }
            }
        }
        return NutrientCatalog.all.compactMap { def in
            guard let bucket = acc[def.id], bucket.days > 0 else { return nil }
            return NutrientPeriodAverage(
                def: def,
                average: bucket.sum / Double(bucket.days),
                goal: settings.goal(for: def.id),
                locked: !trackedSomeDay.contains(def.id)
                    && !NutrientAccessPolicy.isUnlocked(def.id, settings: settings)
            )
        }
    }
}
