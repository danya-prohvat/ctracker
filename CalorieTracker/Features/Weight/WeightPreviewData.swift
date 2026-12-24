#if DEBUG
import Foundation
import SwiftData

/// In-memory store for the weight previews: a body profile with a "lose"
/// goal and two months of weigh-ins — typed ones, and an Apple Health
/// reading on every fifth day (kept in memory: Xcode previews never write
/// the `HealthDeviceData` file).
enum WeightPreviewData {
    @MainActor
    static func container(unitSystem: UnitSystem = .metric, premium: Bool = false,
                          weighIns: Int = 60) -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        guard let container = try? ModelContainer(
            for: UserSettings.self, WeightEntry.self, configurations: config
        ) else { fatalError("Preview container") }
        let context = container.mainContext

        let settings = UserSettings()
        settings.unitSystem = unitSystem
        settings.isPremium = premium
        settings.updateBodyProfile(sex: .male, age: 32, heightCm: 180, weightKg: 82.4,
                                   activity: .moderate, targetWeightKg: 76)
        settings.profileGoal = .lose
        settings.profileWeeklyPaceKg = 0.5
        context.insert(settings)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        for offset in 0..<weighIns {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayKey = DayKey.string(from: day)
            let wobble = Double((offset * 37) % 9 - 4) / 10
            let kg = Format.round1(82.4 + Double(offset) * 0.05 + (offset == 0 ? 0 : wobble))
            if offset % 5 == 3 {
                WeightStore.logImported(kg: kg, dayKey: dayKey, date: day,
                                        sampleID: "preview-\(dayKey)")
            } else {
                context.insert(WeightEntry(dayKey: dayKey, loggedAt: day, weightKg: kg))
            }
        }
        return container
    }
}
#endif
