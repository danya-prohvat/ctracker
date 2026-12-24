import Foundation
import SwiftData

/// Product persistence — the single place enforcing "one saved product per
/// barcode" and "one saved product per food of the built-in database".
///
/// CloudKit compatibility forbids `@Attribute(.unique)`, so dedup happens here
/// in code: fetch first, reuse the product that already carries the barcode /
/// catalog id, insert otherwise. Updating the live product never rewrites
/// history — diary entries hold frozen snapshots (spec §2.1).
enum ProductStore {

    /// First saved product carrying this barcode, if any.
    static func existing(barcode: String?, in context: ModelContext) -> Product? {
        guard let barcode, !barcode.isEmpty else { return nil }
        let target: String? = barcode
        var descriptor = FetchDescriptor<Product>(
            predicate: #Predicate { $0.barcode == target }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// Scan-path lookup: tries the code as scanned plus its UPC-A variant
    /// (an EAN-13 with a leading zero — see `BarcodeNormalizer`), so a product
    /// saved under either form is found offline on a re-scan.
    static func existing(scannedCode: String, in context: ModelContext) -> Product? {
        for candidate in BarcodeNormalizer.candidates(for: scannedCode) {
            if let product = existing(barcode: candidate, in: context) {
                return product
            }
        }
        return nil
    }

    /// Inserts a new product — or, when one with the same barcode is already
    /// saved, updates that one in place instead of creating a twin. Returns
    /// the product actually persisted.
    static func upsert(
        name: String,
        basis: Basis,
        calories: Double,
        protein: Double,
        fat: Double,
        carbs: Double,
        micros: [String: Double],
        barcode: String?,
        servingAmount: Double?,
        in context: ModelContext
    ) -> Product {
        if let product = existing(barcode: barcode, in: context) {
            product.name = name
            product.basis = basis
            product.calories = calories
            product.protein = protein
            product.fat = fat
            product.carbs = carbs
            product.micros = micros
            product.servingAmount = servingAmount
            try? context.save()
            return product
        }
        let product = Product(
            name: name, basis: basis,
            calories: calories, protein: protein, fat: fat, carbs: carbs,
            micros: micros, barcode: barcode, servingAmount: servingAmount
        )
        context.insert(product)
        try? context.save()
        return product
    }

    // MARK: - Built-in food database (release 1.1)

    /// The saved product made from this database food (`CatalogFood.id`), if any.
    static func existing(catalogFoodID: String?, in context: ModelContext) -> Product? {
        guard let catalogFoodID, !catalogFoodID.isEmpty else { return nil }
        let target: String? = catalogFoodID
        var descriptor = FetchDescriptor<Product>(
            predicate: #Predicate { $0.catalogFoodID == target }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// A database food that is being logged lands in "My products" (owner
    /// decision 2026-12-23), so next time it is one tap in Recent. Returns the
    /// product already saved from it — left exactly as the user has it, they
    /// may have edited it — or inserts a new one with the food's name as
    /// shown, values and typical serving. Nil for any other food. Not saved
    /// here: the caller (`DiaryLogger`) saves it together with the entry.
    static func productForLoggedCatalogFood(_ food: LoggableFood,
                                            in context: ModelContext) -> Product? {
        guard let catalogFoodID = food.catalogFoodID, !catalogFoodID.isEmpty else { return nil }
        if let product = existing(catalogFoodID: catalogFoodID, in: context) { return product }
        let product = Product(
            name: food.name, basis: food.basis,
            calories: food.per100Calories, protein: food.per100Protein,
            fat: food.per100Fat, carbs: food.per100Carbs,
            micros: food.per100Micros, servingAmount: food.servingAmount
        )
        product.catalogFoodID = catalogFoodID
        context.insert(product)
        return product
    }

    // MARK: - Post-merge cleanup

    /// Post-CloudKit-merge cleanup: two devices can each save the same barcode
    /// — or log the same database food — while offline, so the merged store
    /// ends up with twins. Every device keeps the same deterministic winner
    /// — lowest UUID per barcode, the oldest copy per catalog id (a fresh copy
    /// appears when the food is logged before the sync arrives, so the older
    /// one carries the user's edits) — folds the freshest logging metadata
    /// into it and deletes the rest. History is untouched — diary entries
    /// carry frozen snapshots (spec §2.1).
    @MainActor
    static func dedupeMerged(in context: ModelContext) {
        let scanned = (try? context.fetch(
            FetchDescriptor<Product>(predicate: #Predicate { $0.barcode != nil })
        )) ?? []
        let fromCatalog = (try? context.fetch(
            FetchDescriptor<Product>(predicate: #Predicate { $0.catalogFoodID != nil })
        )) ?? []
        var changed = mergeTwins(Dictionary(grouping: scanned, by: { $0.barcode ?? "" }),
                                 in: context, keepFirstBy: hasLowerID)
        // `isDeleted` skips a twin the barcode pass has just removed.
        let catalogTwins = fromCatalog.filter { !$0.isDeleted && $0.catalogFoodID?.isEmpty == false }
        changed = mergeTwins(Dictionary(grouping: catalogTwins, by: { $0.catalogFoodID ?? "" }),
                             in: context, keepFirstBy: {
            $0.createdAt == $1.createdAt ? hasLowerID($0, $1) : $0.createdAt < $1.createdAt
        }) || changed
        if changed { try? context.save() }
    }

    private static func hasLowerID(_ a: Product, _ b: Product) -> Bool {
        a.id.uuidString < b.id.uuidString
    }

    /// Collapses every group of more than one product into its winner — the
    /// first one in the given order. Returns whether anything was deleted.
    @MainActor
    private static func mergeTwins(_ groups: [String: [Product]],
                                   in context: ModelContext,
                                   keepFirstBy precedes: (Product, Product) -> Bool) -> Bool {
        var changed = false
        for twins in groups.values where twins.count > 1 {
            guard let winner = twins.min(by: precedes) else {
                continue
            }
            for extra in twins where extra !== winner {
                if let loggedAt = extra.lastLoggedAt,
                   loggedAt > (winner.lastLoggedAt ?? .distantPast) {
                    winner.lastLoggedAt = loggedAt
                    winner.lastQuantity = extra.lastQuantity
                }
                context.delete(extra)
            }
            changed = true
        }
        return changed
    }
}
