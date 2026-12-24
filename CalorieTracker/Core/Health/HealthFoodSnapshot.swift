import Foundation
import HealthKit

/// A diary entry as Apple Health should see it — a plain value copied from
/// the SwiftData model on the main actor, so the HealthKit work can run off
/// it. One entry becomes one sample per dietary type, all tagged with the
/// entry's id.
struct HealthFoodSnapshot: Sendable {
    struct Amount: Sendable {
        let type: HKQuantityTypeIdentifier
        let value: Double
        let unit: NutrientUnit
    }

    let entryID: UUID
    let name: String
    let date: Date
    let kcal: Double
    /// Macros and tracked nutrients with something to report (value > 0).
    let amounts: [Amount]

    /// `trackedIDs` — the nutrients tracked on the entry's day
    /// (`settings.enabledNutrientIDs(on:)`): Health gets what the app showed
    /// for that day, nothing the user never chose to track.
    @MainActor
    init(entry: DiaryEntry, trackedIDs: [String]) {
        entryID = entry.id
        name = entry.productName
        date = HealthDates.timestamp(loggedAt: entry.loggedAt, dayKey: entry.dayKey)
        kcal = max(0, entry.calories)

        var amounts = [
            Amount(type: HealthNutrientMap.protein, value: entry.protein, unit: .g),
            Amount(type: HealthNutrientMap.fat, value: entry.fat, unit: .g),
            Amount(type: HealthNutrientMap.carbs, value: entry.carbs, unit: .g),
        ]
        for id in trackedIDs {
            // No snapshot value = "no data" (not zero) — nothing to write.
            guard let type = HealthNutrientMap.nutrients[id],
                  let def = NutrientCatalog.def(id),
                  let value = entry.microValue(id) else { continue }
            amounts.append(Amount(type: type, value: value, unit: def.unit))
        }
        self.amounts = amounts.filter { $0.value > 0 && $0.value.isFinite }
    }

    /// Selects every sample of one entry (`deleteObjects(of:predicate:)`).
    static func predicate(entryID: UUID) -> NSPredicate {
        HKQuery.predicateForObjects(
            withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: [entryID.uuidString]
        )
    }

    /// The entry's samples for the types the user allowed. Energy is always
    /// there, even at 0 kcal: every entry leaves at least one sample.
    func samples(version: Int64, allowed: Set<HKQuantityType>) -> [HKQuantitySample] {
        let energy = sample(HealthNutrientMap.energy, value: kcal, unit: .kilocalorie(), version: version)
        let rest = amounts.map {
            sample($0.type, value: $0.value, unit: $0.unit.healthUnit, version: version)
        }
        return ([energy] + rest).filter { allowed.contains($0.quantityType) }
    }

    /// What `samples` would hold, as plain amounts in the units of
    /// `HealthNutrientMap.unit(of:)` — the app side of a reconcile pass.
    func values(allowed: Set<HKQuantityType>) -> [HKQuantityTypeIdentifier: Double] {
        var values = [HealthNutrientMap.energy: kcal]
        for amount in amounts { values[amount.type] = amount.value }
        return values.filter { allowed.contains(HKQuantityType($0.key)) }
    }

    private func sample(_ type: HKQuantityTypeIdentifier, value: Double, unit: HKUnit,
                        version: Int64) -> HKQuantitySample {
        HKQuantitySample(
            type: HKQuantityType(type),
            quantity: HKQuantity(unit: unit, doubleValue: value),
            start: date, end: date,
            metadata: [
                // Same identifier + greater version = HealthKit replaces the
                // old sample instead of adding a second one.
                HKMetadataKeySyncIdentifier: "\(entryID.uuidString)/\(type.rawValue)",
                HKMetadataKeySyncVersion: NSNumber(value: version),
                HKMetadataKeyExternalUUID: entryID.uuidString,
                HKMetadataKeyFoodType: name,
                HealthClient.writerKey: HealthSyncPrefs.installID,
            ]
        )
    }
}

/// An entry with the types the reconcile pass found missing or wrong.
struct HealthFoodRepair: Sendable {
    let snapshot: HealthFoodSnapshot
    let types: Set<HKQuantityTypeIdentifier>
}

/// A weigh-in typed in the app, headed for Apple Health.
struct HealthWeightSnapshot: Sendable {
    let entryID: UUID
    let kg: Double
    let date: Date

    @MainActor
    init(entry: WeightEntry) {
        entryID = entry.id
        kg = entry.weightKg
        date = HealthDates.timestamp(loggedAt: entry.loggedAt, dayKey: entry.dayKey)
    }
}

enum HealthDates {
    /// When a logged item happened, for Health. Normally the moment it was
    /// logged; an item added to another day (yesterday's forgotten dinner)
    /// carries today's `loggedAt`, so it is placed at noon of its own day —
    /// otherwise Health would count it on the wrong day and its daily totals
    /// would disagree with the app's.
    static func timestamp(loggedAt: Date, dayKey: String) -> Date {
        guard DayKey.string(from: loggedAt) != dayKey,
              let day = DayKey.date(from: dayKey) else { return loggedAt }
        return Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }
}
