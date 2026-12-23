import Foundation
import SwiftData
import UIKit

/// The single writer of diary records: freezes the food's per-100 values into
/// an immutable `DiaryEntry` snapshot (spec §2.1) and refreshes the source
/// product's recency. Shared by the quantity screen and the log-once fast path.
/// A food picked from the built-in database (`LoggableFood.catalogFoodID`)
/// also becomes a product in "My products" here, once per catalog food.
enum DiaryLogger {
    /// `quantity` is canonical g / ml.
    @MainActor
    static func log(_ food: LoggableFood, quantity: Double, dayKey: String, in context: ModelContext) {
        log([(food: food, quantity: quantity)], dayKey: dayKey, in: context)
    }

    /// Several foods as one action (a saved meal, a copied day): one save, one
    /// success haptic, entries kept in the given order.
    @MainActor
    static func log(_ items: [(food: LoggableFood, quantity: Double)], dayKey: String,
                    in context: ModelContext) {
        guard !items.isEmpty else { return }
        let now = Date()
        var entries: [DiaryEntry] = []
        for (offset, item) in items.enumerated() {
            var food = item.food
            // A food of the built-in database is saved to "My products" the
            // moment it is logged (owner decision 2026-12-23) — here, and not
            // when its quantity screen opens — and the entry links to it.
            if food.productID == nil,
               let product = ProductStore.productForLoggedCatalogFood(food, in: context) {
                food.productID = product.id
            }
            let entry = DiaryEntry(
                // A millisecond apart, so the day's list keeps the order.
                loggedAt: now.addingTimeInterval(Double(offset) * 0.001),
                dayKey: dayKey,
                productName: food.name,
                basis: food.basis,
                quantity: item.quantity,
                per100Calories: food.per100Calories,
                per100Protein: food.per100Protein,
                per100Fat: food.per100Fat,
                per100Carbs: food.per100Carbs,
                per100Micros: food.per100Micros,
                productID: food.productID,
                wasScanned: food.wasScanned
            )
            context.insert(entry)
            entries.append(entry)
            touchProduct(food.productID, quantity: item.quantity, at: now, in: context)
        }
        try? context.save()
        entries.forEach { DataEvents.post(.entryLogged($0)) }

        UINotificationFeedbackGenerator().notificationOccurred(.success)
        WidgetBridge.refresh(in: context)
        // Logged-day / green-day counters + rating request check.
        ReviewPromptService.diaryChanged(dayKey: dayKey, in: context)
    }

    /// Updates the source product's recency / prefill (saved products only).
    @MainActor
    private static func touchProduct(_ id: UUID?, quantity: Double, at date: Date,
                                     in context: ModelContext) {
        guard let id else { return }
        var descriptor = FetchDescriptor<Product>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        guard let product = try? context.fetch(descriptor).first else { return }
        product.lastQuantity = quantity
        product.lastLoggedAt = date
    }
}
