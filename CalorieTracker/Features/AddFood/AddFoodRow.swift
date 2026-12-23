import SwiftUI

/// One row of the Add food lists — a product of the user's or a food of the
/// built-in database, drawn the same way so the groups read as one list:
/// name + "P 13 · F 7 · C 60"; trailing "380 kcal" + "per 100 g" (prototype
/// padding 14/16). A small glyph after the name tells where the food came
/// from: the barcode for a scanned product, a seal for a database food.
struct AddFoodRow: View {
    enum Origin {
        case own
        case scanned
        case database
    }

    let name: String
    let calories: Double
    let protein: Double
    let fat: Double
    let carbs: Double
    let basis: Basis
    let origin: Origin
    let unitSystem: UnitSystem

    init(product: Product, unitSystem: UnitSystem) {
        name = product.name
        calories = product.calories
        protein = product.protein
        fat = product.fat
        carbs = product.carbs
        basis = product.basis
        origin = product.wasScanned ? .scanned : .own
        self.unitSystem = unitSystem
    }

    init(food: CatalogFood, unitSystem: UnitSystem) {
        name = food.name
        calories = food.per100Calories
        protein = food.per100Protein
        fat = food.per100Fat
        carbs = food.per100Carbs
        basis = food.basis
        origin = .database
        self.unitSystem = unitSystem
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    // Two lines: database names run long ("Chicken breast,
                    // cooked") and differ at the end.
                    Text(name)
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    switch origin {
                    case .own: EmptyView()
                    case .scanned: ScannedBadge()
                    case .database: DatabaseFoodBadge()
                    }
                }
                // Prototype rounds macros to whole grams in list rows.
                Text("P \(Format.amount(protein.rounded())) · F \(Format.amount(fat.rounded())) · C \(Format.amount(carbs.rounded()))")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Format.kcal(calories)) kcal")
                    .font(.stat(.subheadline))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.trailing)
                Text(basis.per100Label(unitSystem))
                    .font(.caption2)
                    .foregroundStyle(Theme.textQuaternary)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }
}

/// Quiet mark of a food that comes from the built-in database rather than
/// from the user — the counterpart of `ScannedBadge`. Only on database rows:
/// once logged the food is the user's own product, free to edit, and the
/// mark is gone.
struct DatabaseFoodBadge: View {
    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .font(.caption.weight(.semibold))
            // Toned down: it repeats on every row of the group.
            .foregroundStyle(Theme.accent.opacity(0.7))
            .accessibilityLabel("Food database")
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 0) {
            if let food = FoodCatalog.suggestions(limit: 1).first {
                AddFoodRow(food: food, unitSystem: .metric)
            }
        }
        .glassCard(cornerRadius: 14)
        .padding(20)
    }
}
