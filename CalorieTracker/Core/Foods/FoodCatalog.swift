import Foundation

/// The built-in food database (release 1.1). This is a placeholder with a few
/// sample foods so the search UI can be built; the real implementation (bundled
/// USDA data, names in all app languages) replaces the body of this file and
/// keeps these three entry points.
enum FoodCatalog {
    /// Foods matching `query` in the app language or in English, best first.
    /// An empty or whitespace-only query returns nothing.
    static func search(_ query: String, limit: Int = 25) -> [CatalogFood] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return Array(samples.filter { $0.name.lowercased().contains(needle) }.prefix(limit))
    }

    static func food(id: String) -> CatalogFood? {
        samples.first { $0.id == id }
    }

    /// Everyday foods to offer before the user types anything.
    static func suggestions(limit: Int = 12) -> [CatalogFood] {
        Array(samples.prefix(limit))
    }

    private static let samples: [CatalogFood] = [
        sample("usda-171688", "Apple, raw", 52, 0.3, 0.2, 13.8,
               ["fiber": 2.4, "sugar": 10.4, "vitaminC": 4.6, "potassium": 107], 182),
        sample("usda-173944", "Banana, raw", 89, 1.1, 0.3, 22.8,
               ["fiber": 2.6, "sugar": 12.2, "potassium": 358, "vitaminB6": 0.4], 118),
        sample("usda-171705", "Avocado, raw", 160, 2, 14.7, 8.5,
               ["fiber": 6.7, "potassium": 485, "saturatedFat": 2.1], 150),
        sample("usda-171077", "Chicken breast, cooked", 165, 31, 3.6, 0,
               ["sodium": 74, "saturatedFat": 1], 120),
        sample("usda-173424", "Egg, whole, boiled", 155, 12.6, 10.6, 1.1,
               ["cholesterol": 373, "vitaminB12": 1.1, "saturatedFat": 3.3], 50),
        sample("usda-168878", "Rice, white, cooked", 130, 2.7, 0.3, 28.2,
               ["fiber": 0.4, "sodium": 1], 158),
        sample("usda-170379", "Broccoli, raw", 34, 2.8, 0.4, 6.6,
               ["fiber": 2.6, "vitaminC": 89.2, "vitaminK": 101.6], 91),
        sample("usda-170567", "Almonds", 579, 21.2, 49.9, 21.6,
               ["fiber": 12.5, "magnesium": 270, "vitaminE": 25.6], 28),
    ]

    private static func sample(_ id: String, _ name: String, _ kcal: Double, _ protein: Double,
                               _ fat: Double, _ carbs: Double, _ micros: [String: Double],
                               _ serving: Double) -> CatalogFood {
        CatalogFood(id: id, name: name, basis: .per100g, per100Calories: kcal,
                    per100Protein: protein, per100Fat: fat, per100Carbs: carbs,
                    per100Micros: micros, servingAmount: serving)
    }
}
