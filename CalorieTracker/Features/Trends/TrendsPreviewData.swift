#if DEBUG
import Foundation
import SwiftData

/// In-memory store for the Trends previews: three weeks of diary with every
/// calorie state and a gap, activity, weigh-ins of both kinds and a body
/// profile. The shared `PreviewData.container` has no weigh-ins.
enum TrendsPreviewData {
    @MainActor static let container: ModelContainer = {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(
            for: Product.self, DiaryEntry.self, UserSettings.self, WeightEntry.self,
            configurations: config
        )
        let context = container.mainContext
        let settings = UserSettings()
        settings.profileTargetWeightKg = 76
        context.insert(settings)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        for offset in 0..<21 where offset % 6 != 4 {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayKey = DayKey.string(from: date)
            // 1 500 … 2 600 kcal: under, on target and over all occur.
            let portion = Double(300 + (offset * 97) % 220)
            context.insert(DiaryEntry(
                dayKey: dayKey, productName: "Sample day", basis: .per100g, quantity: portion,
                per100Calories: 500, per100Protein: 30, per100Fat: 20, per100Carbs: 50,
                per100Micros: ["fiber": 3 + Double(offset % 4), "iron": 2, "calcium": 180]
            ))
            // Xcode previews keep `HealthDeviceData` in memory: nothing is
            // written to a file.
            ActivityStore.set(activeKcal: Double(150 + (offset * 53) % 250), dayKey: dayKey)
            let kg = 82.4 + Double(offset) * 0.06
            if offset % 3 == 1 {
                // As if a scale's reading came from Apple Health that day.
                WeightStore.logImported(kg: kg, dayKey: dayKey, date: date,
                                        sampleID: "preview-\(dayKey)")
            } else {
                context.insert(WeightEntry(dayKey: dayKey, weightKg: kg))
            }
        }
        return container
    }()
}
#endif
