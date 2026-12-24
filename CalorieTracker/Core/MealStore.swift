import Foundation
import SwiftData

/// The single writer of saved meals (release 1.1) and of "repeat" logging —
/// a whole meal, or a past day copied to another one.
///
/// A meal is a set of frozen per-100 snapshots (`SavedMealItem`), so logging
/// it writes ordinary immutable diary entries through `DiaryLogger`: editing
/// a product later never changes a meal, and editing or deleting a meal never
/// touches what is already in the diary. `meal.items` is JSON-backed — every
/// change assigns the whole array. Deletion is per object (CloudKit rule 6).
@MainActor
enum MealStore {
    /// Keeps a name on the two lines a meal tile has room for.
    static let maxNameLength = 40

    static func count(in context: ModelContext) -> Int {
        (try? context.fetchCount(FetchDescriptor<SavedMeal>())) ?? 0
    }

    /// Most recently used first; a meal that was never logged counts from
    /// the moment it was created, so a new one shows up at the front.
    static func byRecency(_ meals: [SavedMeal]) -> [SavedMeal] {
        meals.sorted { recency($0) > recency($1) }
    }

    private static func recency(_ meal: SavedMeal) -> Date {
        max(meal.lastLoggedAt ?? .distantPast, meal.createdAt)
    }

    /// Trimmed again after the cut, so cleaning a clean name changes nothing
    /// (a cut that ended on a space used to save once more on the next pass).
    static func cleanName(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Nil when there is nothing to save (blank name or no foods). The free
    /// limit is the caller's business (`PremiumGate.canCreateSavedMeal`).
    @discardableResult
    static func create(name: String, items: [SavedMealItem], in context: ModelContext) -> SavedMeal? {
        let name = cleanName(name)
        let items = items.filter { $0.quantity > 0 }
        guard !name.isEmpty, !items.isEmpty else { return nil }
        let meal = SavedMeal(name: name, items: items)
        context.insert(meal)
        try? context.save()
        return meal
    }

    /// A blank name is ignored — the meal keeps the one it has.
    static func rename(_ meal: SavedMeal, to name: String, in context: ModelContext) {
        let name = cleanName(name)
        guard !name.isEmpty, name != meal.name else { return }
        meal.name = name
        try? context.save()
    }

    /// `quantity` is canonical g / ml.
    static func setQuantity(_ quantity: Double, ofItem id: UUID, in meal: SavedMeal,
                            context: ModelContext) {
        guard quantity > 0 else { return }
        var items = meal.items
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].quantity = quantity
        meal.items = items
        try? context.save()
    }

    static func removeItem(_ id: UUID, from meal: SavedMeal, in context: ModelContext) {
        meal.items = meal.items.filter { $0.id != id }
        try? context.save()
    }

    static func delete(_ meal: SavedMeal, in context: ModelContext) {
        context.delete(meal)
        try? context.save()
    }

    /// Logs every food of the meal into `dayKey` as one action and marks the
    /// meal as just used (the logger's single save persists both).
    static func log(_ meal: SavedMeal, dayKey: String, in context: ModelContext) {
        let items = meal.items.filter { $0.quantity > 0 }
        guard !items.isEmpty else { return }
        meal.lastLoggedAt = Date()
        DiaryLogger.log(items.map { (food: $0.loggable, quantity: $0.quantity) },
                        dayKey: dayKey, in: context)
    }

    /// "Copy to today": the same frozen values logged again under `dayKey`
    /// with fresh timestamps, in the order given. The source entries are
    /// only read.
    static func repeatEntries(_ entries: [DiaryEntry], on dayKey: String, in context: ModelContext) {
        let items = entries.map { SavedMealItem(entry: $0) }.filter { $0.quantity > 0 }
        DiaryLogger.log(items.map { (food: $0.loggable, quantity: $0.quantity) },
                        dayKey: dayKey, in: context)
    }
}
