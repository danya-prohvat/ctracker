import Foundation
import SwiftData

/// Stored active calories per day (written by the Apple Health sync) and the
/// day's calorie budget built from them (release 1.1).
@MainActor
enum ActivityStore {
    /// Upserts the day's active energy; one record per day.
    static func set(activeKcal: Double, dayKey: String, in context: ModelContext) {
        let value = max(0, activeKcal.rounded())
        if let existing = record(on: dayKey, in: context) {
            guard existing.activeKcal != value else { return }
            existing.activeKcal = value
            existing.updatedAt = Date()
        } else {
            guard value > 0 else { return }
            context.insert(DayActivity(dayKey: dayKey, activeKcal: value))
        }
        try? context.save()
    }

    static func activeKcal(on dayKey: String, in context: ModelContext) -> Double {
        record(on: dayKey, in: context)?.activeKcal ?? 0
    }

    /// Active calories keyed by day for an inclusive day-key range.
    static func activeKcalByDay(from startKey: String, to endKey: String,
                                in context: ModelContext) -> [String: Double] {
        let descriptor = FetchDescriptor<DayActivity>(
            predicate: #Predicate { $0.dayKey >= startKey && $0.dayKey <= endKey }
        )
        // Twin records of one day (two devices syncing): the newest wins,
        // the same rule as `record(on:in:)`.
        var newest: [String: DayActivity] = [:]
        for record in (try? context.fetch(descriptor)) ?? [] {
            if let kept = newest[record.dayKey], kept.updatedAt >= record.updatedAt { continue }
            newest[record.dayKey] = record
        }
        return newest.mapValues(\.activeKcal)
    }

    static func deleteAll(in context: ModelContext) {
        for record in (try? context.fetch(FetchDescriptor<DayActivity>())) ?? [] {
            context.delete(record)
        }
    }

    private static func record(on dayKey: String, in context: ModelContext) -> DayActivity? {
        var descriptor = FetchDescriptor<DayActivity>(
            predicate: #Predicate { $0.dayKey == dayKey },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}

/// The calories a user may eat on a day: the goal plus that day's activity
/// (user decision 2026-12-23). Every screen that compares eaten calories
/// with "the goal" must take the budget from here, never the bare goal.
enum CalorieBudget {
    /// Calories added on top of the goal — zero when the user switched
    /// "Add activity calories" off.
    static func bonus(activeKcal: Double, settings: UserSettings?) -> Double {
        guard settings?.addActivityCalories ?? true else { return 0 }
        return max(0, activeKcal)
    }

    /// Goal + activity bonus; nil when no calorie goal is set.
    static func total(goal: Double?, activeKcal: Double, settings: UserSettings?) -> Double? {
        guard let goal else { return nil }
        return goal + bonus(activeKcal: activeKcal, settings: settings)
    }
}
