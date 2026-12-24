import Foundation
import HealthKit

/// Food → Apple Health. One diary entry = one quantity sample per dietary
/// type, tied together by the entry id in the metadata
/// (`HealthFoodSnapshot.samples`).
extension HealthClient {
    /// New entries. Safe to repeat: a sample with the same sync identifier
    /// is replaced, never doubled.
    static func saveFood(_ snapshots: [HealthFoodSnapshot]) async {
        let allowed = writableDietaryTypes
        guard !snapshots.isEmpty, allowed.contains(energyType) else { return }
        await save(snapshots.map {
            $0.samples(version: HealthSyncPrefs.nextVersion(), allowed: allowed)
        })
        log.info("Food saved: \(snapshots.count) entries")
    }

    /// The reconcile pass: only the types that are missing or wrong.
    static func repairFood(_ repairs: [HealthFoodRepair]) async {
        guard !repairs.isEmpty else { return }
        await save(repairs.map { repair in
            repair.snapshot.samples(
                version: HealthSyncPrefs.nextVersion(),
                allowed: Set(repair.types.map { HKQuantityType($0) })
            )
        })
        log.info("Food repaired: \(repairs.count) entries")
    }

    /// An entry whose quantity changed: the samples are replaced through the
    /// sync version, and a type the entry no longer reports (a nutrient that
    /// was switched off since) is removed rather than left with the old value.
    static func replaceFood(_ snapshot: HealthFoodSnapshot) async {
        let allowed = writableDietaryTypes
        guard allowed.contains(energyType) else { return }
        let samples = snapshot.samples(version: HealthSyncPrefs.nextVersion(), allowed: allowed)
        let stale = allowed.subtracting(samples.map(\.quantityType))
        let entryID = snapshot.entryID
        await deleteOwn(Array(stale)) { HealthFoodSnapshot.predicate(entryID: entryID) }
        await save([samples])
        log.info("Food replaced: \(samples.count) samples")
    }

    static func deleteFood(entryID: UUID) async {
        await deleteOwn(Array(writableDietaryTypes)) {
            HealthFoodSnapshot.predicate(entryID: entryID)
        }
        log.info("Food deleted")
    }

    /// "Delete all data": everything this app ever wrote — food and the
    /// weigh-ins logged here. Data from other sources (a smart scale, the
    /// watch) is untouched; HealthKit would not allow it anyway.
    static func deleteEverythingWritten() async {
        var types: [HKObjectType] = Array(writableDietaryTypes)
        if canWrite(bodyMassType) { types.append(bodyMassType) }
        await deleteOwn(types) { HKQuery.predicateForObjects(from: .default()) }
        log.info("All written data deleted")
    }
}
