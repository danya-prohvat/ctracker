import Foundation
import SwiftData

/// One-time switch from the calendar-day triggers (2026-07-21) to the
/// counters (user decision 2026-12-20). The logged-day and green-day
/// counters start from the real diary history, the open-day counter from
/// zero, and every threshold already passed is marked used — so an update
/// never fires a request at once. On a fresh install the history is empty
/// and all counters start at zero.
@MainActor
enum ReviewPromptMigration {
    private static let doneKey = "review.v2.migrated"

    /// Called first by every `ReviewPromptService` trigger; cheap after the
    /// first run.
    static func runIfNeeded(in context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: doneKey) else { return }
        defaults.set(true, forKey: doneKey)
        // State of the old calendar-day logic.
        defaults.removeObject(forKey: "review.firstLaunchAt")
        defaults.removeObject(forKey: "review.consumedTriggers")

        let totals = dailyCalories(in: context)
        // Past goals are not stored: the current goal judges the whole history.
        let goal = UserSettings.current(in: context).calorieGoal ?? 0
        let green = goal > 0
            ? totals.filter { ReviewPromptService.greenZone.contains($0.value / goal) }.map(\.key)
            : []
        ReviewCounter.loggedDays.seed(days: Array(totals.keys))
        ReviewCounter.greenDays.seed(days: green)
        ReviewCounter.allCases.forEach { $0.consumeReached() }
    }

    /// Calories per day over the whole diary. A deliberate one-off full scan
    /// (the usual "always a predicate + fetchLimit" rule can't apply to a
    /// history import); only the fields the sum needs are fetched.
    private static func dailyCalories(in context: ModelContext) -> [String: Double] {
        var descriptor = FetchDescriptor<DiaryEntry>()
        descriptor.propertiesToFetch = [\.dayKey, \.per100Calories, \.quantity]
        let entries = (try? context.fetch(descriptor)) ?? []
        return entries.reduce(into: [:]) { totals, entry in
            totals[entry.dayKey, default: 0] += entry.calories
        }
    }
}
