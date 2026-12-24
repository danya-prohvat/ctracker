import Foundation
import SwiftData

/// Which diary day a new meal is offered from in Add food. A meal is built
/// from what is already logged, so the source is the day being added to —
/// or, when that day is still (nearly) empty, the newest day that has foods.
/// No such day = nothing to offer: a brand-new user sees no meals block.
enum MealDraftSource {
    /// The newest diary entries (newest day first) — a small window that
    /// covers the last few days without loading the diary.
    static var recentEntries: FetchDescriptor<DiaryEntry> {
        var descriptor = FetchDescriptor<DiaryEntry>(
            sortBy: [SortDescriptor(\.dayKey, order: .reverse),
                     SortDescriptor(\.loggedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 40
        return descriptor
    }

    /// - Parameters:
    ///   - dayEntries: the entries of `dayKey`, in diary order.
    ///   - recent: the result of `recentEntries`.
    ///   - minimum: foods a day needs to count. Two for the first-meal hint
    ///     (one food is not a meal worth advertising), one once the user
    ///     asked for a new meal.
    static func pick(dayKey: String, dayEntries: [DiaryEntry], recent: [DiaryEntry],
                     minimum: Int) -> (dayKey: String, entries: [DiaryEntry])? {
        if dayEntries.count >= minimum { return (dayKey, dayEntries) }
        // `recent` is grouped by day already (sorted by day key).
        var currentKey: String?
        var group: [DiaryEntry] = []
        for entry in recent {
            if entry.dayKey != currentKey {
                if let currentKey, group.count >= minimum { return (currentKey, ordered(group)) }
                currentKey = entry.dayKey
                group = []
            }
            group.append(entry)
        }
        if let currentKey, group.count >= minimum { return (currentKey, ordered(group)) }
        return nil
    }

    private static func ordered(_ entries: [DiaryEntry]) -> [DiaryEntry] {
        entries.sorted { $0.loggedAt < $1.loggedAt }
    }
}
