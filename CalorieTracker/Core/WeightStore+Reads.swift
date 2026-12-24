import Foundation
import SwiftData

/// Reading weigh-ins outside of `@Query` (views use `WeighInQuery`). Unless
/// a name says otherwise a read covers both kinds, merged to one weigh-in
/// per day (`WeighIn.merged`).
extension WeightStore {
    /// The day's weigh-in: the typed one, else the Health reading.
    static func weighIn(on dayKey: String, in context: ModelContext) -> WeighIn? {
        WeighIn.merged(typed: typedEntries(on: dayKey, in: context),
                       imported: HealthDeviceData.shared.importedWeighIn(on: dayKey).map { [$0] } ?? []).first
    }

    /// The newest weigh-in.
    static func latest(in context: ModelContext) -> WeighIn? {
        newest(typed: nil, imported: HealthDeviceData.shared.importedWeighIns, in: context)
    }

    /// The oldest weigh-in — the start of the change the card shows.
    static func first(in context: ModelContext) -> WeighIn? {
        var descriptor = FetchDescriptor<WeightEntry>(
            sortBy: [SortDescriptor(\.dayKey, order: .forward), SortDescriptor(\.loggedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return WeighIn.merged(typed: (try? context.fetch(descriptor)) ?? [],
                              imported: HealthDeviceData.shared.importedWeighIns).first
    }

    /// The newest weigh-in before `dayKey` (exclusive).
    static func weighIn(before dayKey: String, in context: ModelContext) -> WeighIn? {
        newest(typed: #Predicate { $0.dayKey < dayKey },
               imported: HealthDeviceData.shared.importedWeighIns.filter { $0.dayKey < dayKey },
               in: context)
    }

    /// Weigh-ins from `sinceDayKey` (inclusive) to now, oldest first. Day
    /// keys compare as strings in chronological order.
    static func entries(since sinceDayKey: String, in context: ModelContext) -> [WeighIn] {
        WeighIn.merged(
            typed: typedEntries(since: sinceDayKey, in: context),
            imported: HealthDeviceData.shared.importedWeighIns.filter { $0.dayKey >= sinceDayKey }
        )
    }

    /// The person's weight as this device knows it, for prefilling the goals
    /// calculator and onboarding: the weight in the body profile (the newest
    /// typed weigh-in, or a later answer in one of those forms) — unless a
    /// Health reading is newer than every typed weigh-in, then that reading.
    /// The synced profile itself never takes a reading on its own.
    static func currentKg(settings: UserSettings) -> Double? {
        let newest = settings.modelContext.flatMap { latest(in: $0) }
        if let newest, newest.isImported { return newest.weightKg }
        return settings.profileWeightKg ?? newest?.weightKg
    }

    // MARK: - One kind

    /// Typed entries only, oldest first — what the Apple Health export
    /// mirrors (`HealthSync.reconcileWeights`).
    static func typedEntries(since sinceDayKey: String, in context: ModelContext) -> [WeightEntry] {
        let descriptor = FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.dayKey >= sinceDayKey },
            sortBy: [SortDescriptor(\.dayKey, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// The day's typed entries, newest first (an iCloud merge can leave twins).
    static func typedEntries(on dayKey: String, in context: ModelContext) -> [WeightEntry] {
        let descriptor = FetchDescriptor<WeightEntry>(
            predicate: #Predicate { $0.dayKey == dayKey },
            sortBy: [SortDescriptor(\.loggedAt, order: .reverse)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// The newest typed entry that matches (nil = any) merged with the given
    /// Health readings: the later day wins, the typed one on the same day.
    private static func newest(typed: Predicate<WeightEntry>?, imported: [ImportedWeighIn],
                               in context: ModelContext) -> WeighIn? {
        var descriptor = FetchDescriptor<WeightEntry>(
            predicate: typed,
            sortBy: [SortDescriptor(\.dayKey, order: .reverse), SortDescriptor(\.loggedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return WeighIn.merged(typed: (try? context.fetch(descriptor)) ?? [], imported: imported).last
    }
}
