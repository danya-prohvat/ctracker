import Foundation

/// A value type carrying everything the quantity screen needs to log something,
/// decoupled from SwiftData so it works for saved products *and* log-once items
/// (spec §5 — "Log once without saving").
struct LoggableFood: Hashable {
    /// Set only for saved products (updates lastQuantity/lastLoggedAt & Recent). nil = log once.
    var productID: UUID?
    var name: String
    var basis: Basis
    var per100Calories: Double
    var per100Protein: Double
    var per100Fat: Double
    var per100Carbs: Double
    var per100Micros: [String: Double]
    /// Canonical quantity (g / ml) attached to the food, if any. The quantity
    /// screen ignores it (it starts from `Product.servingAmount`, else 100);
    /// the log-once fast path uses it to carry the form's "Per" base amount
    /// to write immediately.
    var lastQuantity: Double?
    /// Whether the source came from the barcode scanner (frozen into the diary
    /// snapshot at log time). Defaults to false so existing call sites compile.
    var wasScanned: Bool = false
    /// `CatalogFood.id` of a food picked from the built-in database that is
    /// not a saved product yet (release 1.1). Logging such a food saves it to
    /// "My products" — `DiaryLogger` does that, so backing out of the quantity
    /// screen leaves nothing behind.
    var catalogFoodID: String? = nil
    /// Typical serving of a database food, canonical g / ml: where the
    /// quantity screen starts while there is no saved product behind the
    /// food, and the `servingAmount` of the product saved on logging.
    var servingAmount: Double? = nil
}

extension LoggableFood {
    /// A food of the built-in database on its way to the quantity screen.
    /// The one conversion to use for logging a `CatalogFood`: it carries the
    /// catalog id, without which the food would be logged once and never
    /// reach "My products".
    init(catalog food: CatalogFood) {
        self.init(productID: nil, name: food.name, basis: food.basis,
                  per100Calories: food.per100Calories, per100Protein: food.per100Protein,
                  per100Fat: food.per100Fat, per100Carbs: food.per100Carbs,
                  per100Micros: food.per100Micros, lastQuantity: nil,
                  catalogFoodID: food.id, servingAmount: food.servingAmount)
    }
}
