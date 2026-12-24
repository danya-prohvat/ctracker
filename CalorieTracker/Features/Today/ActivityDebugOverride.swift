#if DEBUG
import Foundation
import SwiftData

/// Launch arguments for looking at the activity budget without Apple Health:
///
/// - `-debugActivityKcal <n>` stores `n` as today's active energy shortly
///   after launch (0 removes the bonus) — the real `DayActivity` record, so
///   Today, the calendar and the evening reminder all follow.
/// - `-debugActivityCycle 1` then walks today through 0 → 320 → 1 250 → 0 →
///   320 kcal, one step every 2.5 s, to watch the budget row arrive, change
///   and leave.
/// - `-debugAddActivityCalories 1|0` sets the "Add activity calories"
///   preference (`UserSettings.addActivityCalories`) for the "off" state.
///
/// Started from the Today summary card's `.task` (today only).
@MainActor
enum ActivityDebugOverride {
    static func run(dayKey: String, in context: ModelContext) async {
        let defaults = UserDefaults.standard
        if let preference = defaults.string(forKey: "debugAddActivityCalories") {
            UserSettings.current(in: context).addActivityCalories = preference == "1"
        }
        let pinned = defaults.string(forKey: "debugActivityKcal").flatMap(Double.init)
        let cycles = defaults.bool(forKey: "debugActivityCycle")
        guard pinned != nil || cycles else { return }
        // Let `-seedSample 1` finish first: it inserts its own record for
        // today, and the newest record of a day wins.
        try? await Task.sleep(for: .milliseconds(600))
        if let pinned {
            ActivityStore.set(activeKcal: pinned, dayKey: dayKey, in: context)
        }
        guard cycles else { return }
        for value in [0.0, 320, 1250, 0, 320] {
            try? await Task.sleep(for: .milliseconds(2500))
            guard !Task.isCancelled else { return }
            ActivityStore.set(activeKcal: value, dayKey: dayKey, in: context)
        }
    }
}
#endif
