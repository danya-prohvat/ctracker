import Foundation
import HealthKit
import SwiftData

/// Keeps Health level with the app for the last `mirrorDays` days. Events
/// (`HealthSync.handle`) carry what happens on this device while sync is on;
/// these passes carry everything else: what was logged before sync was
/// switched on, what iCloud brought from another device (it arrives without
/// events), and writes that failed.
extension HealthSync {
    // MARK: - Food

    /// Entries Health lacks are saved, entries whose calories differ are
    /// replaced, and a sample this install wrote for an entry that no longer
    /// exists (deleted on another device, or while sync was off) is removed.
    static func reconcileFood(days: Int) async {
        guard isOn, let context, let window = MirrorWindow(days: days),
              let written = await HealthClient.written(
                HealthClient.energyType, unit: .kilocalorie(), from: window.from, to: window.to
              ) else { return }

        // Fetched after the Health read, so the diary side is the fresher one.
        let firstKey = window.firstKey
        let lastKey = window.lastKey
        let descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.dayKey >= firstKey && $0.dayKey <= lastKey }
        )
        let settings = UserSettings.current(in: context)
        var trackedByDay: [String: [String]] = [:]
        var held: Set<UUID> = []
        var missing: [HealthFoodSnapshot] = []
        var changed: [HealthFoodSnapshot] = []
        for entry in (try? context.fetch(descriptor)) ?? [] {
            held.insert(entry.id)
            let kcal = written[entry.id]?.value
            if let kcal, abs(kcal - max(0, entry.calories)) < 0.05 { continue }
            let tracked = trackedByDay[entry.dayKey] ?? settings.enabledNutrientIDs(on: entry.dayKey)
            trackedByDay[entry.dayKey] = tracked
            let snapshot = HealthFoodSnapshot(entry: entry, trackedIDs: tracked)
            if kcal == nil { missing.append(snapshot) } else { changed.append(snapshot) }
        }
        await HealthClient.saveFood(missing)
        for snapshot in changed {
            await HealthClient.replaceFood(snapshot)
        }

        for id in leftovers(in: written, held: held) {
            guard isOn else { return }
            var lookup = FetchDescriptor<DiaryEntry>(predicate: #Predicate { $0.id == id })
            lookup.fetchLimit = 1
            // Looked up in the whole diary, right before deleting: an entry
            // moved outside the window is not a deleted one.
            guard (try? context.fetchCount(lookup)) == 0 else { continue }
            await HealthClient.deleteFood(entryID: id)
        }
    }

    // MARK: - Weight

    /// The same for weigh-ins made in the app. Imported ones are never sent
    /// back (`healthSampleID`), which is what keeps a reading from looping.
    static func reconcileWeights(days: Int) async {
        guard isOn, let context, HealthClient.canWrite(HealthClient.bodyMassType),
              let window = MirrorWindow(days: days),
              let written = await HealthClient.written(
                HealthClient.bodyMassType, unit: .gramUnit(with: .kilo),
                from: window.from, to: window.to
              ) else { return }

        var held: Set<UUID> = []
        var pending: [HealthWeightSnapshot] = []
        for entry in WeightStore.entries(since: window.firstKey, in: context) {
            held.insert(entry.id)
            guard entry.healthSampleID == nil else { continue }
            if let kg = written[entry.id]?.value, abs(kg - entry.weightKg) < 0.005 { continue }
            pending.append(HealthWeightSnapshot(entry: entry))
        }
        await HealthClient.saveWeight(pending)

        for id in leftovers(in: written, held: held) {
            guard isOn else { return }
            var lookup = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.id == id })
            lookup.fetchLimit = 1
            guard (try? context.fetchCount(lookup)) == 0 else { continue }
            await HealthClient.deleteWeight(entryID: id)
        }
    }

    /// Samples this install wrote whose entry is not among the ones just
    /// read. Another install's samples are left alone — see
    /// `HealthSyncPrefs.installID`.
    private static func leftovers(in written: [UUID: HealthWritten], held: Set<UUID>) -> [UUID] {
        written.filter { $0.value.isFromThisInstall && !held.contains($0.key) }.map(\.key)
    }
}

/// The local days a reconcile pass covers and the sample dates that can
/// belong to them — a day either side, so a time-zone move between logging
/// and reading cannot push an entry's sample out of view.
private struct MirrorWindow {
    let firstKey: String
    let lastKey: String
    let from: Date
    let to: Date

    init?(days: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let first = calendar.date(byAdding: .day, value: 1 - days, to: today),
              let from = calendar.date(byAdding: .day, value: -1, to: first),
              let to = calendar.date(byAdding: .day, value: 2, to: today) else { return nil }
        firstKey = DayKey.string(from: first)
        lastKey = DayKey.string(from: today)
        self.from = from
        self.to = to
    }
}
