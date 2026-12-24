import Foundation

/// Active calories per day, as read from Apple Health, and the day's calorie
/// budget built from them (release 1.1). The single writer of the activity
/// and the API everything else reads it through.
///
/// The values are kept on this device only (`HealthDeviceData`), not in the
/// SwiftData store: what is read from Health never reaches iCloud (user
/// decision 2026-12-24). They are stored so past days keep the budget they
/// had — history is never recomputed. A view that reads here inside `body`
/// is re-rendered when the value changes.
@MainActor
enum ActivityStore {
    /// The day's active energy, in whole calories; zero removes it.
    static func set(activeKcal: Double, dayKey: String) {
        HealthDeviceData.shared.setActiveKcal(max(0, activeKcal.rounded()), on: dayKey)
    }

    static func activeKcal(on dayKey: String) -> Double {
        HealthDeviceData.shared.activeKcal(on: dayKey)
    }

    /// Active calories keyed by day for an inclusive day-key range.
    static func activeKcalByDay(from startKey: String, to endKey: String) -> [String: Double] {
        HealthDeviceData.shared.activeKcalByDay(from: startKey, to: endKey)
    }

    /// "Delete all data".
    static func deleteAll() {
        HealthDeviceData.shared.removeAllActivity()
    }
}

/// The calories a user may eat on a day: the goal plus that day's activity
/// (user decision 2026-12-23). Every screen that compares eaten calories
/// with "the goal" must take the budget from here, never the bare goal.
enum CalorieBudget {
    /// Calories added on top of the goal — zero when the user switched
    /// "Add activity calories" off.
    static func bonus(activeKcal: Double, settings: UserSettings?) -> Double {
        guard settings?.addActivityCalories ?? true else { return 0 }
        return max(0, activeKcal)
    }

    /// Goal + activity bonus; nil when no calorie goal is set.
    static func total(goal: Double?, activeKcal: Double, settings: UserSettings?) -> Double? {
        guard let goal else { return nil }
        return goal + bonus(activeKcal: activeKcal, settings: settings)
    }
}
