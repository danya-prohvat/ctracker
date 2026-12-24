import Foundation
import HealthKit
import os

/// The app's only door to HealthKit. Every call is `async` and runs off the
/// main actor; failures are logged and swallowed — Health sync is a mirror,
/// it must never get in the way of logging food. Food lives in
/// `HealthClient+Food`, weight and activity in `HealthClient+Body`.
/// One of the app's own samples as Health holds it (`HealthClient.written`).
struct HealthWritten: Sendable {
    let value: Double
    let isFromThisInstall: Bool
}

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

    /// What this app already holds in Health for one type between two dates,
    /// by the id of the entry each sample was written for — the Health side
    /// of a reconcile pass. An app can always read back its own samples, so
    /// this needs no read permission. Nil = the query failed; the caller
    /// must then change nothing.
    static func written(_ type: HKQuantityType, unit: HKUnit,
                        from start: Date, to end: Date) async -> [UUID: HealthWritten]? {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end, options: []),
            HKQuery.predicateForObjects(from: .default()),
        ])
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)],
            sortDescriptors: []
        )
        do {
            var result: [UUID: HealthWritten] = [:]
            for sample in try await query.result(for: store) {
                guard let raw = sample.metadata?[HKMetadataKeyExternalUUID] as? String,
                      let id = UUID(uuidString: raw) else { continue }
                result[id] = HealthWritten(
                    value: sample.quantity.doubleValue(for: unit),
                    isFromThisInstall: sample.metadata?[writerKey] as? String == HealthSyncPrefs.installID
                )
            }
            return result
        } catch {
            log.error("Reading written samples failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// HealthKit takes arrays of any size, but smaller transactions keep a
    /// 30-day backfill from holding the database in one long write.
    static func save(_ objects: [HKObject]) async {
        guard !objects.isEmpty else { return }
        var start = 0
        while start < objects.count {
            let chunk = Array(objects[start..<min(start + 400, objects.count)])
            do {
                try await store.save(chunk)
            } catch {
                log.error("Save failed: \(error.localizedDescription, privacy: .public)")
            }
            start += 400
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
}
