import Foundation

/// Per-quantity macros of a meal food (the model itself only carries
/// `calories`) and the totals the meal screens show.
extension SavedMealItem {
    var protein: Double { NutritionMath.scaled(per100: per100Protein, quantity: quantity) }
    var fat: Double { NutritionMath.scaled(per100: per100Fat, quantity: quantity) }
    var carbs: Double { NutritionMath.scaled(per100: per100Carbs, quantity: quantity) }
}

struct MealTotals: Equatable {
    var calories = 0.0
    var protein = 0.0
    var fat = 0.0
    var carbs = 0.0

    init(_ items: [SavedMealItem]) {
        for item in items {
            calories += item.calories
            protein += item.protein
            fat += item.fat
            carbs += item.carbs
        }
    }
}
