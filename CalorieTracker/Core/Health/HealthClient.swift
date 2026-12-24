import Foundation
import HealthKit
import os

/// The app's only door to HealthKit. Every call is `async` and runs off the
/// main actor; failures are logged and swallowed — Health sync is a mirror,
/// it must never get in the way of logging food. Food lives in
/// `HealthClient+Food`, weight and activity in `HealthClient+Body`.
enum HealthClient {
    static let store = HKHealthStore()
    static let log = Logger(subsystem: "com.prxfitness.calorietracker", category: "health")

    static let energyType = HKQuantityType(HealthNutrientMap.energy)
    static let bodyMassType = HKQuantityType(.bodyMass)
    static let activeEnergyType = HKQuantityType(.activeEnergyBurned)

    /// Custom metadata: which install wrote a sample (`HealthSyncPrefs.installID`).
    static let writerKey = "com.prxfitness.calorietracker.writer"

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    // MARK: - Authorisation

    /// Written: all dietary types + body mass. Read: body mass and active
    /// energy only — the app asks for nothing it does not use.
    private static var shareTypes: Set<HKSampleType> {
        Set(HealthNutrientMap.dietaryTypes + [bodyMassType])
    }

    private static var readTypes: Set<HKObjectType> { [bodyMassType, activeEnergyType] }

    /// Shows the system sheet the first time (and again only when the app
    /// starts asking for a type it has not asked for before). Returning says
    /// nothing about the answer — check `canWriteFood` afterwards.
    static func requestAccess() async {
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
        } catch {
            log.error("Authorisation request failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// HealthKit reports only *write* permission; whether reading was
    /// allowed is never revealed (a refused read just returns no data).
    static func canWrite(_ type: HKObjectType) -> Bool {
        store.authorizationStatus(for: type) == .sharingAuthorized
    }

    /// Dietary energy is the one type sync cannot do without: without it the
    /// switch stays off.
    static var canWriteFood: Bool { canWrite(energyType) }

    /// The dietary types the user allowed. Types refused one by one in the
    /// permission sheet are simply left out of every write.
    static var writableDietaryTypes: Set<HKQuantityType> {
        Set(HealthNutrientMap.dietaryTypes.filter(canWrite))
    }

    // MARK: - Shared plumbing

    /// What this app already holds in Health for the given types between two
    /// dates: by the id of the entry each sample was written for, then by
    /// type, in the unit the app writes that type in — the Health side of a
    /// reconcile pass, read with one query. An app can always read back its
    /// own samples, so this needs no read permission. Nil = the query failed;
    /// the caller must then change nothing.
    static func written(
        _ types: [HKQuantityType], from start: Date, to end: Date
    ) async -> [UUID: [HKQuantityTypeIdentifier: HealthWritten]]? {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end, options: []),
            HKQuery.predicateForObjects(from: .default()),
        ])
        let query = HKSampleQueryDescriptor(
            predicates: types.map { .quantitySample(type: $0, predicate: predicate) },
            sortDescriptors: []
        )
        let installID = HealthSyncPrefs.installID
        do {
            var result: [UUID: [HKQuantityTypeIdentifier: HealthWritten]] = [:]
            for sample in try await query.result(for: store) {
                let type = HKQuantityTypeIdentifier(rawValue: sample.quantityType.identifier)
                guard let raw = sample.metadata?[HKMetadataKeyExternalUUID] as? String,
                      let id = UUID(uuidString: raw),
                      let unit = HealthNutrientMap.unit(of: type) else { continue }
                result[id, default: [:]][type] = HealthWritten(
                    value: sample.quantity.doubleValue(for: unit),
                    isFromThisInstall: sample.metadata?[writerKey] as? String == installID
                )
            }
            return result
        } catch {
            log.error("Reading written samples failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Saves in transactions of about 400 objects — HealthKit takes any size,
    /// but a 30-day backfill would hold the database in one long write. A
    /// group (one entry's samples) always goes in a single transaction.
    static func save(_ groups: [[HKObject]]) async {
        for chunk in HealthMirror.chunks(of: groups, limit: 400) {
            do {
                try await store.save(chunk)
            } catch {
                log.error("Save failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Deletes this app's own objects of the given types that match the
    /// predicate (HealthKit never lets an app delete another source's data).
    /// The predicate is built per task: `NSPredicate` is not `Sendable`.
    static func deleteOwn(_ types: [HKObjectType],
                          matching predicate: @escaping @Sendable () -> NSPredicate) async {
        await withTaskGroup(of: Void.self) { group in
            for type in types {
                group.addTask {
                    do {
                        _ = try await store.deleteObjects(of: type, predicate: predicate())
                    } catch {
                        log.error("Delete failed: \(error.localizedDescription, privacy: .public)")
                    }
                }
            }
        }
    }

    /// The reconcile pass's delete: samples of the given entries, only those
    /// this install wrote — checked again here, because another device's
    /// sample may have arrived since the pass read them.
    static func removeOwn(_ entryIDs: [HKQuantityTypeIdentifier: [UUID]]) async {
        let installID = HealthSyncPrefs.installID
        for (type, ids) in entryIDs where !ids.isEmpty {
            await deleteOwn([HKQuantityType(type)]) {
                NSCompoundPredicate(andPredicateWithSubpredicates: [
                    HKQuery.predicateForObjects(
                        withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: ids.map(\.uuidString)
                    ),
                    HKQuery.predicateForObjects(withMetadataKey: writerKey, allowedValues: [installID]),
                ])
            }
            log.info("Removed \(ids.count) of \(type.rawValue, privacy: .public)")
        }
    }
}
