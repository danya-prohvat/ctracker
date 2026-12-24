#if DEBUG
import Foundation
import SwiftData

/// Sample data for the 1.1 features, added by `-seedSample 1` together with
/// the diary: a body profile with a weight goal, ~3 months of typed weigh-ins
/// on a gentle downward trend, stored activity for every day (in this
/// device's own file, `HealthDeviceData`) and two saved meals. Apple Health
/// readings on the skipped days: `-weightSeedImported 1` (`WeightDebug`).
extension Seeder {
    @MainActor
    static func seedRelease11(_ context: ModelContext, products: [Product], now: Date) {
        let calendar = Calendar.current
        let settings = UserSettings.current(in: context)
        if settings.profileWeightKg == nil {
            settings.updateBodyProfile(sex: .male, age: 32, heightCm: 180, weightKg: 82.4,
                                       activity: .moderate, targetWeightKg: 76)
            settings.profileGoal = .lose
            settings.profileWeeklyPaceKg = 0.5
        }

        for offset in 0..<90 {
            guard let date = calendar.date(byAdding: .day, value: -offset,
                                           to: calendar.startOfDay(for: now)) else { continue }
            let dayKey = DayKey.string(from: date)
            // 180…520 kcal, repeating over two weeks; weekends are busier.
            let active = Double(180 + (offset * 53) % 260 + (offset % 7 < 2 ? 80 : 0))
            ActivityStore.set(activeKcal: active, dayKey: dayKey)
            // A weigh-in most days: 86.9 kg three months ago → 82.4 kg today.
            guard offset % 5 != 3 else { continue }
            let wobble = Double((offset * 37) % 9 - 4) / 10
            let kg = 82.4 + Double(offset) * 0.05 + (offset == 0 ? 0 : wobble)
            let morning = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: date) ?? date
            context.insert(WeightEntry(dayKey: dayKey, loggedAt: morning,
                                       weightKg: (kg * 10).rounded() / 10))
        }

        seedMeal("Usual breakfast", [("Oatmeal", 60), ("Milk 2%", 250), ("Banana", 120)],
                 products: products, context: context)
        seedMeal("Chicken & rice", [("Chicken breast", 150), ("White rice", 180), ("Broccoli", 120)],
                 products: products, context: context)
    }

    private static func seedMeal(_ name: String, _ parts: [(name: String, quantity: Double)],
                                 products: [Product], context: ModelContext) {
        let items = parts.compactMap { part -> SavedMealItem? in
            guard let product = products.first(where: { $0.name == part.name }) else { return nil }
            return SavedMealItem(food: product.loggable, quantity: part.quantity)
        }
        context.insert(SavedMeal(name: name, items: items))
    }
}
#endif
