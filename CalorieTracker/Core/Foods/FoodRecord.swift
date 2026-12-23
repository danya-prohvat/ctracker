import Foundation

/// One food of `foods.json` without its name — the name depends on the app
/// language and is joined in by `FoodCatalog`. Values are per 100 g / 100 ml
/// in the app's nutrient units.
struct FoodRecord: Sendable {
    let id: String
    /// "fruit", "dairy", … — used to keep the suggestions varied.
    let category: String
    let basis: Basis
    let calories: Double
    let protein: Double
    let fat: Double
    let carbs: Double
    /// Keyed by `NutrientDef.id`; a nutrient without data has no key.
    let micros: [String: Double]
    let serving: Double?

    func food(named name: String) -> CatalogFood {
        CatalogFood(id: id, name: name, basis: basis, per100Calories: calories,
                    per100Protein: protein, per100Fat: fat, per100Carbs: carbs,
                    per100Micros: micros, servingAmount: serving)
    }

    /// The foods of `foods.json` in file order, which is the popularity rank.
    /// Empty when the file is missing or unreadable — the app then simply has
    /// no built-in foods.
    static func loadAll() -> [FoodRecord] {
        guard let url = Bundle.main.url(forResource: "foods", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            assertionFailure("foods.json is missing from the bundle or does not decode")
            return []
        }
        return file.foods.map { item in
            var micros: [String: Double] = [:]
            // Values are positional: the n-th one belongs to the n-th id of
            // the file's "micros" header; null means USDA has no data.
            for (id, value) in zip(file.micros, item.m) {
                if let value { micros[id] = value }
            }
            return FoodRecord(id: item.id, category: item.cat,
                              basis: item.b == "ml" ? .per100ml : .per100g,
                              calories: item.kcal, protein: item.p, fat: item.f, carbs: item.c,
                              micros: micros, serving: item.s)
        }
    }

    /// The file format, see `Tools/foods/README.md`.
    private struct File: Decodable {
        let micros: [String]
        let foods: [Item]

        struct Item: Decodable {
            let id: String
            let cat: String
            let b: String
            let kcal: Double
            let p: Double
            let f: Double
            let c: Double
            let s: Double?
            let m: [Double?]
        }
    }
}
