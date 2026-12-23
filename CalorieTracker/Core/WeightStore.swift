import Foundation
import SwiftData

/// The single writer of weigh-ins: one `WeightEntry` per local day (a second
/// log on the same day replaces the value), the body profile's current weight
/// kept equal to the newest entry, and a `DataEvents` post for Apple Health.
@MainActor
enum WeightStore {
    /// `kg` is canonical. `healthSampleID` marks an import from Apple Health.
    @discardableResult
    static func log(kg: Double, dayKey: String = DayKey.today, date: Date = Date(),
                    healthSampleID: String? = nil, in context: ModelContext) -> WeightEntry {
        let saved: WeightEntry
        if let existing = entry(on: dayKey, in: context) {
            existing.weightKg = kg
            existing.loggedAt = date
            existing.healthSampleID = healthSampleID
            saved = existing
        } else {
            saved = WeightEntry(dayKey: dayKey, loggedAt: date, weightKg: kg,
                                healthSampleID: healthSampleID)
            context.insert(saved)
        }
        syncProfileWeight(in: context)
        try? context.save()
        DataEvents.post(.weightLogged(saved))
        return saved
    }

    static func delete(_ entry: WeightEntry, in context: ModelContext) {
        let id = entry.id
        context.delete(entry)
        try? context.save()
        syncProfileWeight(in: context)
        try? context.save()
        DataEvents.post(.weightDeleted(id: id))
    }

    static func entry(on dayKey: String, in context: ModelContext) -> WeightEntry? {
        var descriptor = FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.dayKey == dayKey },
            sortBy: [SortDescriptor(\.loggedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    static func latest(in context: ModelContext) -> WeightEntry? {
        var descriptor = FetchDescriptor<WeightEntry>(
            sortBy: [SortDescriptor(\.dayKey, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Entries from `sinceDayKey` (inclusive) to now, oldest first. Day keys
    /// compare as strings in chronological order.
    static func entries(since sinceDayKey: String, in context: ModelContext) -> [WeightEntry] {
        let descriptor = FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.dayKey >= sinceDayKey },
            sortBy: [SortDescriptor(\.dayKey, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// The profile's "current weight" follows the newest weigh-in, so the
    /// goals calculator and onboarding open with it.
    private static func syncProfileWeight(in context: ModelContext) {
        guard let newest = latest(in: context) else { return }
        let settings = UserSettings.current(in: context)
        if settings.profileWeightKg != newest.weightKg {
            settings.profileWeightKg = newest.weightKg
        }
    }
}
