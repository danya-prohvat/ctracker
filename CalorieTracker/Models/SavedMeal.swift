import Foundation
import SwiftData

/// One food inside a saved meal: a frozen per-100 snapshot plus the quantity,
/// exactly what a `DiaryEntry` stores — so logging a meal writes ordinary
/// immutable entries and later product edits never change the meal.
struct SavedMealItem: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var basisRaw: String
    /// Canonical g / ml.
    var quantity: Double
    var per100Calories: Double
    var per100Protein: Double
    var per100Fat: Double
    var per100Carbs: Double
    var per100Micros: [String: Double] = [:]
    var productID: UUID?
    var wasScanned: Bool = false

    var basis: Basis { Basis(rawValue: basisRaw) ?? .per100g }
    var calories: Double { per100Calories * quantity / 100 }

    init(entry: DiaryEntry) {
        name = entry.productName
        basisRaw = entry.basis.rawValue
        quantity = entry.quantity
        per100Calories = entry.per100Calories
        per100Protein = entry.per100Protein
        per100Fat = entry.per100Fat
        per100Carbs = entry.per100Carbs
        per100Micros = entry.per100Micros
        productID = entry.productID
        wasScanned = entry.wasScanned
    }

    init(food: LoggableFood, quantity: Double) {
        name = food.name
        basisRaw = food.basis.rawValue
        self.quantity = quantity
        per100Calories = food.per100Calories
        per100Protein = food.per100Protein
        per100Fat = food.per100Fat
        per100Carbs = food.per100Carbs
        per100Micros = food.per100Micros
        productID = food.productID
        wasScanned = food.wasScanned
    }

    /// What `DiaryLogger.log` takes; log it with `quantity`.
    var loggable: LoggableFood {
        LoggableFood(productID: productID, name: name, basis: basis,
                     per100Calories: per100Calories, per100Protein: per100Protein,
                     per100Fat: per100Fat, per100Carbs: per100Carbs,
                     per100Micros: per100Micros, lastQuantity: quantity,
                     wasScanned: wasScanned)
    }
}

/// A named set of foods logged with one tap (release 1.1).
@Model
final class SavedMeal {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    var lastLoggedAt: Date? = nil
    /// JSON-encoded `[SavedMealItem]` — read and write through `items`.
    private var itemsData: Data = Data()

    var items: [SavedMealItem] {
        get { (try? JSONDecoder().decode([SavedMealItem].self, from: itemsData)) ?? [] }
        set { itemsData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    init(id: UUID = UUID(), name: String, items: [SavedMealItem], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.itemsData = (try? JSONEncoder().encode(items)) ?? Data()
        self.createdAt = createdAt
    }

    var totalCalories: Double { items.reduce(0) { $0 + $1.calories } }
}
