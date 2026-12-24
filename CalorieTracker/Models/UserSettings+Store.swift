import Foundation
import SwiftData

extension UserSettings {
    func isEnabled(_ nutrientID: String) -> Bool { enabledNutrients.contains(nutrientID) }

    /// Enabled nutrient defs in catalog order.
    var enabledNutrientDefs: [NutrientDef] {
        NutrientCatalog.all.filter { enabledNutrients.contains($0.id) }
    }

    /// Effective daily goal for a nutrient (override, else catalog default).
    func goal(for nutrientID: String) -> Double? {
        if let override = nutrientGoalOverrides[nutrientID] { return override }
        return NutrientCatalog.def(nutrientID)?.defaultDV
    }

    /// Fetch the singleton settings, creating it on first launch.
    ///
    /// CloudKit merges can leave two "singletons" (cloud stores allow no
    /// unique constraints): two devices that first launched offline each
    /// created one. Every device keeps the same deterministic winner (see
    /// `mergePriority`) and deletes the rest, so they converge.
    static func current(in context: ModelContext) -> UserSettings {
        let all = (try? context.fetch(FetchDescriptor<UserSettings>())) ?? []
        if let winner = preferred(among: all) {
            if all.count > 1 {
                for extra in all where extra !== winner { context.delete(extra) }
                try? context.save()
            }
            return winner
        }
        let created = UserSettings()
        created.unitSystem = defaultUnitSystem
        context.insert(created)
        return created
    }

    /// First-launch default: follow the device's measurement system (user
    /// decision 2026-07-21). `.uk` counts as metric — food there is labeled
    /// in g/ml. Also the reset target for "Delete all data".
    static var defaultUnitSystem: UnitSystem {
        Locale.current.measurementSystem == .us ? .us : .metric
    }

    /// The row `current(in:)` keeps when an iCloud merge left several — for a
    /// view that holds the `@Query` list and must not follow a row that is
    /// about to be deleted (a second device's fresh defaults).
    static func preferred(among all: [UserSettings]) -> UserSettings? {
        all.min(by: mergePriority)
    }

    /// Deterministic post-merge winner: prefer the instance with real
    /// accumulated state — finished onboarding, then the longer
    /// nutrient-tracking log — so a fresh install's defaults never replace a
    /// long-time user's settings. UUID only breaks exact ties. Pure function
    /// of content → every device picks the same winner, no coordination.
    private static func mergePriority(_ a: UserSettings, _ b: UserSettings) -> Bool {
        if a.onboardingCompleted != b.onboardingCompleted { return a.onboardingCompleted }
        if a.nutrientTrackingLog.count != b.nutrientTrackingLog.count {
            return a.nutrientTrackingLog.count > b.nutrientTrackingLog.count
        }
        return a.id.uuidString < b.id.uuidString
    }
}
