import SwiftUI

/// A caption + one glass card of foods from the built-in database (release
/// 1.1): "Food database" under a search, "Popular foods" before anything is
/// typed. The rows look like the product rows next to them, but these foods
/// are not the user's yet, so there is no swipe, edit or delete: a tap opens
/// the quantity screen, and logging saves the food to "My products".
struct AddFoodCatalogList: View {
    let title: LocalizedStringKey
    let foods: [CatalogFood]
    let unitSystem: UnitSystem
    let onSelect: (CatalogFood) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            AddFoodCaption(title: title)
            VStack(spacing: 0) {
                ForEach(foods) { food in
                    Button {
                        onSelect(food)
                    } label: {
                        AddFoodRow(food: food, unitSystem: unitSystem)
                    }
                    .buttonStyle(.plain)
                    if food.id != foods.last?.id {
                        Rectangle()
                            .fill(Theme.separator)
                            .frame(height: 1)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .glassCard(cornerRadius: 14)
        }
    }
}

#Preview {
    ScrollView {
        AddFoodCatalogList(title: "Popular foods", foods: FoodCatalog.suggestions(),
                           unitSystem: .metric, onSelect: { _ in })
            .padding(20)
    }
    .background(AppBackground())
}

#Preview("Dark") {
    ScrollView {
        AddFoodCatalogList(title: "Food database", foods: FoodCatalog.suggestions(),
                           unitSystem: .us, onSelect: { _ in })
            .padding(20)
    }
    .background(AppBackground())
    .preferredColorScheme(.dark)
}
