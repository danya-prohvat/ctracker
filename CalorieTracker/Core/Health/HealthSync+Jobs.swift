import Foundation
import SwiftData

/// The catch-up work of `HealthSync`: runs on activation, when sync is
/// switched on, and when Health reports new data while the app is open.
extension HealthSync {
    /// Activity window: today and the three days before it. Watch data
    /// reaches the phone late, so recent days are read again; anything older
    /// is history and is never touched (stored history never changes).
    static let recentDays = 4
    /// How far back food and weigh-ins are kept level with Health — the free
    /// history window (`PremiumGate.isDayUnlocked`).
    static let mirrorDays = 30

    /// The full catch-up: on activation and when sync is switched on.
    static func refresh() {
        queue.run {
            await reconcileFood(days: mirrorDays)
            await reconcileWeights(days: mirrorDays)
            await importWeight()
            await refreshActivity()
        }
    }

    /// Health reported new active energy or a new weigh-in (`HealthObservers`).
    static func healthDataChanged() {
        guard isOn else { return }
        queue.run {
            await importWeight()
            await refreshActivity()
        }
    }

    // MARK: - Health → weight

    /// Weigh-ins other sources added since the last import, one per day. A
    /// day the person weighed in by hand is left alone (`HealthImportRule`).
    static func importWeight() async {
        guard isOn, let context else { return }
        guard let result = await HealthClient.newWeightReadings(since: HealthSyncPrefs.weightAnchor)
        else { return }
        for (index, reading) in result.readings.enumerated() {
            apply(reading, in: context)
            // A first import can bring a year of days — let the UI breathe.
            if index % 20 == 19 { await Task.yield() }
        }
        if let anchor = result.anchor { HealthSyncPrefs.weightAnchor = anchor }
        if !result.readings.isEmpty {
            HealthClient.log.info("Weight imported: \(result.readings.count) days")
        }
    }

    private static func apply(_ reading: HealthWeightReading, in context: ModelContext) {
        let dayKey = reading.dayKey
        let descriptor = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.dayKey == dayKey })
        // Unknown is not empty: a failed fetch must not overwrite the day.
        guard let stored = try? context.fetch(descriptor) else { return }
        guard HealthImportRule.takesWeight(
            sampleID: reading.sampleID, date: reading.date,
            stored: stored.map { .init(healthSampleID: $0.healthSampleID, loggedAt: $0.loggedAt) }
        ) else { return }
        WeightStore.log(kg: reading.kg, dayKey: reading.dayKey, date: reading.date,
                        healthSampleID: reading.sampleID, in: context)
    }

    // MARK: - Activity

    /// Stores what Health holds for the recent days. A day Health returns
    /// nothing for is left as it is: "no data" may just mean "may not read".
    /// A lower reading is ignored — another device may have seen more.
    static func refreshActivity() async {
        guard isOn, let context else { return }
        guard let byDay = await HealthClient.activeEnergy(lastDays: recentDays) else { return }
        let todayKey = DayKey.today
        let before = ActivityStore.activeKcal(on: todayKey, in: context)
        // `ActivityStore` is the only place activity lives: Today, the
        // calendar and the reminders all read the budget from it.
        for (dayKey, kcal) in byDay
        where HealthImportRule.takesActivity(
            kcal: kcal, stored: ActivityStore.activeKcal(on: dayKey, in: context)
        ) {
            ActivityStore.set(activeKcal: kcal, dayKey: dayKey, in: context)
        }
        // The evening reminder is planned against today's budget (goal +
        // activity) and is otherwise replanned only when the app gains or
        // loses focus — so a walk synced while the app is open must replan it.
        if ActivityStore.activeKcal(on: todayKey, in: context) != before {
            MealReminderScheduler.reschedule(in: context)
        }
        HealthClient.log.info("Activity read for \(byDay.count) days")
    }
}
