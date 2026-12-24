import Foundation
import SwiftData

/// The single writer of weigh-ins, of both kinds:
/// - `WeightEntry` — typed in the app; in the SwiftData store (synced through
///   iCloud), exported to Apple Health (a `DataEvents` post per change);
/// - `ImportedWeighIn` — read from Apple Health; kept on this device only
///   (`HealthDeviceData`), never synced and never exported back.
///
/// One weigh-in per local day: a second log on a day replaces the first, and
/// what the person typed always beats a Health reading of the same day. The
/// synced body profile's weight follows the newest *typed* entry only — a
/// Health reading must not reach iCloud through it. Reads (both kinds as one
/// list of `WeighIn`) live in `WeightStore+Reads.swift`.
@MainActor
enum WeightStore {
    // MARK: - Typed in the app

    /// `kg` is canonical. A Health reading of the same day is removed: the
    /// day now holds what the person typed.
    @discardableResult
    static func log(kg: Double, dayKey: String = DayKey.today, date: Date = Date(),
                    in context: ModelContext) -> WeightEntry {
        let reviewLevelBefore = ReviewWeightProgress.level(in: context)
        let saved: WeightEntry
        if let existing = typedEntries(on: dayKey, in: context).first {
            existing.weightKg = kg
            existing.loggedAt = date
            saved = existing
        } else {
            saved = WeightEntry(dayKey: dayKey, loggedAt: date, weightKg: kg)
            context.insert(saved)
        }
        HealthDeviceData.shared.removeImportedWeighIn(on: dayKey)
        syncProfileWeight(in: context)
        try? context.save()
        DataEvents.post(.weightLogged(saved))
        // Weight-progress milestone + rating request check.
        ReviewPromptService.weightLogged(dayKey: dayKey, levelBefore: reviewLevelBefore, in: context)
        return saved
    }

    // MARK: - Read from Apple Health

    /// Stores a Health reading as its day's reading (a later one of the day
    /// replaces it and keeps its id). The caller has already asked
    /// `HealthImportRule.takesWeight`; no `DataEvents` post — nothing here
    /// is ever sent back to Health.
    static func logImported(kg: Double, dayKey: String, date: Date, sampleID: String) {
        var reading = HealthDeviceData.shared.importedWeighIn(on: dayKey)
            ?? ImportedWeighIn(dayKey: dayKey, loggedAt: date, weightKg: kg, sampleID: sampleID)
        reading.weightKg = kg
        reading.loggedAt = date
        reading.sampleID = sampleID
        HealthDeviceData.shared.setImportedWeighIn(reading)
    }

    // MARK: - Deleting

    /// Deletes a weigh-in of either kind. Only a typed one tells Apple
    /// Health (its exported sample goes too) and moves the profile weight.
    static func delete(_ weighIn: WeighIn, in context: ModelContext) {
        let id = weighIn.id
        if weighIn.isImported {
            if HealthDeviceData.shared.importedWeighIn(on: weighIn.dayKey)?.id == id {
                HealthDeviceData.shared.removeImportedWeighIn(on: weighIn.dayKey)
            }
            return
        }
        let descriptor = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.id == id })
        ((try? context.fetch(descriptor)) ?? []).forEach(context.delete)
        try? context.save()
        syncProfileWeight(in: context)
        try? context.save()
        DataEvents.post(.weightDeleted(id: id))
    }

    /// "Delete all data": both kinds; the typed ones object by object (batch
    /// deletes bypass the CloudKit export). The caller saves and posts
    /// `.allDataDeleted`.
    static func deleteAll(in context: ModelContext) {
        ((try? context.fetch(FetchDescriptor<WeightEntry>())) ?? []).forEach(context.delete)
        HealthDeviceData.shared.removeAllImportedWeighIns()
    }

    // MARK: - Post-merge cleanup

    /// CloudKit has no unique constraints, so two devices that each typed a
    /// weigh-in for the same day leave two entries after syncing — and a
    /// typed entry can arrive for a day this device filled from Apple Health.
    /// One weigh-in per day survives, picked by `WeighIn.beats`: typed beats
    /// a Health reading, within a kind the newest wins. Typed twins are
    /// deleted object by object, so the deletion syncs. Idempotent.
    static func dedupeMerged(in context: ModelContext) {
        let typed = (try? context.fetch(FetchDescriptor<WeightEntry>())) ?? []
        let imported = HealthDeviceData.shared.importedWeighIns
        guard typed.count + imported.count > 1 else { return }
        let keptIDs = Set(WeighIn.merged(typed: typed, imported: imported).map(\.id))
        imported.filter { !keptIDs.contains($0.id) }
            .forEach { HealthDeviceData.shared.removeImportedWeighIn(on: $0.dayKey) }
        let typedTwins = typed.filter { !keptIDs.contains($0.id) }
        guard !typedTwins.isEmpty else { return }
        typedTwins.forEach(context.delete)
        try? context.save()
        syncProfileWeight(in: context)
        try? context.save()
    }

    // MARK: - Profile

    /// The profile's weight follows the newest weigh-in the person typed. It
    /// is part of the synced settings, so a Health reading never sets it;
    /// the forms that open with the current weight ask `currentKg`.
    private static func syncProfileWeight(in context: ModelContext) {
        var descriptor = FetchDescriptor<WeightEntry>(
            sortBy: [SortDescriptor(\.dayKey, order: .reverse), SortDescriptor(\.loggedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let newest = try? context.fetch(descriptor).first else { return }
        let settings = UserSettings.current(in: context)
        if settings.profileWeightKg != newest.weightKg {
            settings.profileWeightKg = newest.weightKg
        }
    }
}
