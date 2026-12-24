#if DEBUG
import Foundation

/// DEBUG launch arguments that put the Trends tab into states the sample
/// data doesn't reach on its own — for screenshots and manual checks.
///
/// - `-trendsNutrients focus` — picks three focuses, so a free user gets the
///   locked teaser rows; with Premium every nutrient is tracked (long list).
/// - `-trendsNutrients ok` / `none` — the "Nothing running low" reward / the
///   "Nothing to show yet" hint, whatever the data says.
/// - `-trendsWeighIns N` — keeps only the latest N weigh-ins (0 or 1 show
///   the weight card's invitations).
enum TrendsDebug {
    private static var nutrients: String? { UserDefaults.standard.string(forKey: "trendsNutrients") }
    private static var appliedFocus = false

    /// Writes the demo focuses into `settings` once per launch.
    static func prepare(settings: UserSettings) {
        guard nutrients == "focus", !appliedFocus else { return }
        appliedFocus = true
        NutrientAccessPolicy.saveFocuses([.energy, .bones, .sleep], settings: settings)
        if PremiumGate.isPremium(settings: settings) {
            // Same shortcut as `ScreenshotSeeder`: the whole catalog, with no
            // log, so the sample history counts for every nutrient.
            settings.enabledNutrients = NutrientCatalog.all.map(\.id)
            settings.nutrientTrackingLog = []
        }
    }

    static func adjusted(_ snapshot: TrendsSnapshot) -> TrendsSnapshot {
        var period = snapshot.period
        var hasData = snapshot.hasNutrientData
        switch nutrients {
        case "ok": period.shortfalls = []; hasData = true
        case "none": period.shortfalls = []; hasData = false
        default: break
        }
        var weights = snapshot.weights
        if UserDefaults.standard.object(forKey: "trendsWeighIns") != nil {
            weights = Array(weights.suffix(max(0, UserDefaults.standard.integer(forKey: "trendsWeighIns"))))
        }
        return TrendsSnapshot(range: snapshot.range, period: period, bars: snapshot.bars,
                              weights: weights, hasNutrientData: hasData)
    }
}
#endif
