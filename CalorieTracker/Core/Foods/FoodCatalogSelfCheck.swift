#if DEBUG
import Foundation

/// `-foodCatalogSelfCheck 1`: prints what the built-in food database holds and
/// what a few searches return, each line starting with "[FoodCatalog]". For
/// checking a rebuilt `foods.json` or a new `food-names-<language>.json` in the
/// real app; combine with `-AppleLanguages (uk)` to check another language.
enum FoodCatalogSelfCheck {
    static func runIfRequested() {
        guard UserDefaults.standard.bool(forKey: "foodCatalogSelfCheck") else { return }
        let clock = ContinuousClock()
        // Called at launch, before anything else touched the catalog, so these
        // two are the real first-use costs.
        var records: [FoodRecord] = []
        let load = clock.measure { records = FoodCatalogStore.shared.records }
        let code = FoodCatalog.languageCode
        let index = clock.measure { _ = FoodCatalogStore.shared.index(for: code) }
        let named = FoodNames.load(language: code).count
        say("language \(code): \(records.count) foods, \(named) named in it, the rest in English")
        say("load \(ms(load)), name index \(ms(index))")
        say("per 100 ml: \(records.filter { $0.basis == .per100ml }.count), "
            + "without a serving: \(records.filter { $0.serving == nil }.count)")

        let known = Set(NutrientCatalog.all.map(\.id))
        let used = Set(records.flatMap { $0.micros.keys })
        say("nutrients with data: \(used.count) of \(known.count); "
            + "not in the app's catalog: \(used.subtracting(known).sorted()); "
            + "no data: \(known.subtracting(used).sorted())")

        for query in ["apple", "apples", "chick", "rice", "breast chicken", "MILK", "creme", "aubergine",
                      "молоко", "яблоки", "", "   ", "zzzz"] {
            var found: [CatalogFood] = []
            let time = clock.measure { found = FoodCatalog.search(query) }
            let top = found.prefix(6).map(\.name).joined(separator: " | ")
            say("search \"\(query)\" → \(found.count) in \(ms(time)): \(top)")
        }
        say("suggestions: " + FoodCatalog.suggestions().map(\.name).joined(separator: " | "))
        for id in [records.first?.id ?? "", "usda-0"] {
            if let food = FoodCatalog.food(id: id) {
                say("food(\(id)) → \(food.name), \(food.per100Calories) kcal per 100 \(food.basis.canonicalUnit), "
                    + "serving \(food.servingAmount.map { "\($0)" } ?? "none"), \(food.per100Micros.count) nutrients")
            } else {
                say("food(\(id)) → nil")
            }
        }
    }

    private static func say(_ line: String) {
        print("[FoodCatalog] " + line)
    }

    private static func ms(_ duration: Duration) -> String {
        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        return "\((seconds * 100_000).rounded() / 100) ms"
    }
}
#endif
