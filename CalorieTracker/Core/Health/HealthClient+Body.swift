import Foundation
import HealthKit

/// A body-mass sample from another source (a smart scale, another app),
/// reduced to what the app stores.
struct HealthWeightReading: Sendable {
    let sampleID: String
    let dayKey: String
    let date: Date
    let kg: Double
}

/// Weight (both ways) and active energy (read only).
extension HealthClient {
    // MARK: - Weight → Health

    static func saveWeight(_ snapshots: [HealthWeightSnapshot]) async {
        guard !snapshots.isEmpty, canWrite(bodyMassType) else { return }
        let samples = snapshots.map { snapshot in
            HKQuantitySample(
                type: bodyMassType,
                quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: snapshot.kg),
                start: snapshot.date, end: snapshot.date,
                metadata: [
                    // One entry per day in the app: logging the day again
                    // replaces the Health sample instead of adding another.
                    HKMetadataKeySyncIdentifier: "weight/\(snapshot.entryID.uuidString)",
                    HKMetadataKeySyncVersion: NSNumber(value: HealthSyncPrefs.nextVersion()),
                    HKMetadataKeyExternalUUID: snapshot.entryID.uuidString,
                    HKMetadataKeyWasUserEntered: true,
                    writerKey: HealthSyncPrefs.installID,
                ]
            )
        }
        await save(samples.map { [$0] })
        log.info("Weight saved: \(samples.count)")
    }

    static func deleteWeight(entryID: UUID) async {
        guard canWrite(bodyMassType) else { return }
        await deleteOwn([bodyMassType]) {
            HKQuery.predicateForObjects(
                withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: [entryID.uuidString]
            )
        }
    }

    // MARK: - Health → weight

    /// Body-mass samples added since `anchor` by sources other than this app
    /// — the newest one per local day — plus the anchor to store once they
    /// are applied. The very first import looks one year back. Nil = the
    /// query failed (keep the old anchor and try again next time).
    ///
    /// The anchor comes back only when the batch held another source's
    /// sample. HealthKit never says whether reading is allowed; without it
    /// the query still returns the app's own weigh-ins, and an anchor stored
    /// then could step over a scale's readings — they would stay invisible
    /// after the user allows reading. Seeing a foreign sample is the proof.
    static func newWeightReadings(
        since anchor: HKQueryAnchor?
    ) async -> (readings: [HealthWeightReading], anchor: HKQueryAnchor?)? {
        let floor = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? .distantPast
        let query = HKAnchoredObjectQueryDescriptor(
            predicates: [.quantitySample(
                type: bodyMassType,
                predicate: HKQuery.predicateForSamples(withStart: floor, end: nil, options: [])
            )],
            anchor: anchor
        )
        do {
            let result = try await query.result(for: store)
            let ownBundle = Bundle.main.bundleIdentifier
            let now = Date()
            var newestByDay: [String: HealthWeightReading] = [:]
            var sawOtherSource = false
            // The app's own exports come back too — skipping them is what
            // keeps a weigh-in from looping app → Health → app.
            for sample in result.addedSamples
            where sample.sourceRevision.source.bundleIdentifier != ownBundle {
                sawOtherSource = true
                let kg = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                guard kg > 0, kg.isFinite, sample.startDate <= now else { continue }
                let reading = HealthWeightReading(
                    sampleID: sample.uuid.uuidString,
                    dayKey: DayKey.string(from: sample.startDate),
                    date: sample.startDate, kg: kg
                )
                if let kept = newestByDay[reading.dayKey], kept.date >= reading.date { continue }
                newestByDay[reading.dayKey] = reading
            }
            return (newestByDay.values.sorted { $0.date < $1.date },
                    sawOtherSource ? result.newAnchor : nil)
        } catch {
            log.error("Weight import failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    // MARK: - Active energy

    /// Active energy burned per local day for today and the `days - 1` days
    /// before it. A day Health has no data for (or may not be read) is
    /// simply absent — the caller must not treat that as zero.
    static func activeEnergy(lastDays days: Int) async -> [String: Double]? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let start = calendar.date(byAdding: .day, value: 1 - days, to: today) else { return nil }
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(
                type: activeEnergyType,
                predicate: HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
            ),
            options: .cumulativeSum,
            anchorDate: today,
            intervalComponents: DateComponents(day: 1)
        )
        do {
            let collection = try await query.result(for: store)
            var result: [String: Double] = [:]
            collection.enumerateStatistics(from: start, to: Date()) { statistics, _ in
                guard let sum = statistics.sumQuantity() else { return }
                result[DayKey.string(from: statistics.startDate)] = sum.doubleValue(for: .kilocalorie())
            }
            return result
        } catch {
            log.error("Active energy read failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
