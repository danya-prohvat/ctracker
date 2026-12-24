import Foundation
import HealthKit
import SwiftData

/// Keeps Health level with the app for the last `mirrorDays` days. Events
/// (`HealthSync.handle`) carry what happens on this device while sync is on;
/// these passes carry everything else: what was logged before sync was
/// switched on, what iCloud brought from another device (it arrives without
/// events), and writes that failed. What to do with each entry is decided in
/// `HealthMirror`; samples of another install are never replaced or removed.
extension HealthSync {
    // MARK: - Food

    /// Every entry is compared over all the types the app may write: missing
    /// samples are added, wrong ones replaced, and samples this install wrote
    /// that should no longer be there — a nutrient not tracked any more, an
    /// entry deleted on another device or while sync was off — are removed.
    static func reconcileFood(days: Int) async {
        let allowed = HealthClient.writableDietaryTypes
        guard isOn, let context, let window = MirrorWindow(days: days),
              let written = await HealthClient.written(Array(allowed), from: window.from, to: window.to)
        else { return }

        // Fetched after the Health read, so the diary side is the fresher
        // one; day by day, so a month of entries never blocks the UI at once.
        var held: Set<UUID> = []
        var repairs: [HealthFoodRepair] = []
        var removals: [HKQuantityTypeIdentifier: [UUID]] = [:]
        for dayKey in window.dayKeys {
            let descriptor = FetchDescriptor<DiaryEntry>(predicate: #Predicate { $0.dayKey == dayKey })
            let tracked = UserSettings.current(in: context).enabledNutrientIDs(on: dayKey)
            for entry in (try? context.fetch(descriptor)) ?? [] {
                held.insert(entry.id)
                let snapshot = HealthFoodSnapshot(entry: entry, trackedIDs: tracked)
                let plan = HealthMirror.plan(
                    wanted: snapshot.values(allowed: allowed), written: written[entry.id] ?? [:],
                    tolerance: [HealthNutrientMap.energy: 0.05]
                )
                if !plan.write.isEmpty {
                    repairs.append(HealthFoodRepair(snapshot: snapshot, types: plan.write))
                }
                for type in plan.remove { removals[type, default: []].append(entry.id) }
            }
            await Task.yield()
        }
        guard isOn else { return }

        for (id, types) in HealthMirror.leftovers(in: written, held: held) {
            var lookup = FetchDescriptor<DiaryEntry>(predicate: #Predicate { $0.id == id })
            lookup.fetchLimit = 1
            // Looked up in the whole diary, right before deleting: an entry
            // moved outside the window is not a deleted one.
            guard (try? context.fetchCount(lookup)) == 0 else { continue }
            for type in types { removals[type, default: []].append(id) }
        }
        await HealthClient.removeOwn(removals)
        await HealthClient.repairFood(repairs)
    }

    // MARK: - Weight

    /// The same for weigh-ins typed in the app (`WeightEntry`). Readings
    /// that came from Health are a different type (`ImportedWeighIn`) and
    /// are never looked at here, which is what keeps a reading from looping.
    static func reconcileWeights(days: Int) async {
        guard isOn, let context, HealthClient.canWrite(HealthClient.bodyMassType),
              let window = MirrorWindow(days: days),
              let written = await HealthClient.written(
                [HealthClient.bodyMassType], from: window.from, to: window.to
              ) else { return }

        var held: Set<UUID> = []
        var pending: [HealthWeightSnapshot] = []
        for entry in WeightStore.typedEntries(since: window.firstKey, in: context) {
            held.insert(entry.id)
            let plan = HealthMirror.plan(
                wanted: [.bodyMass: entry.weightKg], written: written[entry.id] ?? [:],
                tolerance: [.bodyMass: 0.005]
            )
            if !plan.write.isEmpty { pending.append(HealthWeightSnapshot(entry: entry)) }
        }

        var removals: [UUID] = []
        for id in HealthMirror.leftovers(in: written, held: held).keys {
            var lookup = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.id == id })
            lookup.fetchLimit = 1
            if (try? context.fetchCount(lookup)) == 0 { removals.append(id) }
        }
        await HealthClient.removeOwn([.bodyMass: removals])
        await HealthClient.saveWeight(pending)
    }
}

/// The local days a reconcile pass covers and the sample dates that can
/// belong to them — a day either side, so a time-zone move between logging
/// and reading cannot push an entry's sample out of view.
private struct MirrorWindow {
    /// Oldest first, today last.
    let dayKeys: [String]
    let firstKey: String
    let from: Date
    let to: Date

    init?(days: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let first = calendar.date(byAdding: .day, value: 1 - days, to: today),
              let from = calendar.date(byAdding: .day, value: -1, to: first),
              let to = calendar.date(byAdding: .day, value: 2, to: today) else { return nil }
        dayKeys = (0..<days).compactMap {
            calendar.date(byAdding: .day, value: $0, to: first).map(DayKey.string(from:))
        }
        firstKey = DayKey.string(from: first)
        self.from = from
        self.to = to
    }
}
