import Foundation

/// One food of the built-in database (release 1.1): USDA values per 100 g /
/// 100 ml, in the app's own nutrient ids. A value type — nothing is stored
/// until the user logs it.
struct CatalogFood: Identifiable, Hashable {
    /// Stable id, e.g. "usda-171688". Saved in `Product.catalogFoodID`.
    let id: String
    /// Display name in the app language (English when a translation is missing).
    let name: String
    let basis: Basis
    let per100Calories: Double
    let per100Protein: Double
    let per100Fat: Double
    let per100Carbs: Double
    /// Keyed by `NutrientDef.id`. A missing key means "no data", never zero.
    let per100Micros: [String: Double]
    /// A typical serving in canonical g / ml ("1 medium apple" = 182);
    /// nil = start the quantity screen from 100.
    let servingAmount: Double?

    /// For the quantity screen. `productID` is nil: the product is created
    /// only when the food is actually logged.
    var loggable: LoggableFood {
        LoggableFood(productID: nil, name: name, basis: basis,
                     per100Calories: per100Calories, per100Protein: per100Protein,
                     per100Fat: per100Fat, per100Carbs: per100Carbs,
                     per100Micros: per100Micros, lastQuantity: servingAmount)
    }
}
