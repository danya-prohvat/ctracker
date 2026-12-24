#if DEBUG
import SwiftUI
import SwiftData

/// Sample data for the previews of the meals feature. `PreviewData.container`
/// has no `SavedMeal`, so the feature brings its own in-memory container.
@MainActor
enum MealsPreviewData {
    private static func item(_ name: String, _ basis: Basis, _ quantity: Double,
                             kcal: Double, protein: Double, fat: Double, carbs: Double) -> SavedMealItem {
        let product = Product(name: name, basis: basis, calories: kcal,
                              protein: protein, fat: fat, carbs: carbs)
        return SavedMealItem(food: product.loggable, quantity: quantity)
    }

    static let breakfastItems: [SavedMealItem] = [
        item("Oatmeal", .per100g, 60, kcal: 380, protein: 13, fat: 7, carbs: 67),
        item("Milk 2%", .per100ml, 250, kcal: 50, protein: 3.4, fat: 2, carbs: 4.8),
        item("Banana", .per100g, 120, kcal: 89, protein: 1.1, fat: 0.3, carbs: 23)
    ]

    static let lunchItems: [SavedMealItem] = [
        item("Chicken breast", .per100g, 150, kcal: 165, protein: 31, fat: 3.6, carbs: 0),
        item("White rice", .per100g, 180, kcal: 130, protein: 2.7, fat: 0.3, carbs: 28)
    ]

    static var draft: MealDraft {
        MealDraft(dayKey: DayKey.today, items: breakfastItems + lunchItems)
    }

    static let container: ModelContainer = {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        guard let container = try? ModelContainer(
            for: Product.self, DiaryEntry.self, UserSettings.self, SavedMeal.self,
            configurations: config
        ) else { fatalError("Meals preview container failed to open") }
        let context = container.mainContext
        context.insert(UserSettings())
        for item in breakfastItems + lunchItems {
            context.insert(DiaryEntry(
                dayKey: DayKey.today, productName: item.name, basis: item.basis,
                quantity: item.quantity, per100Calories: item.per100Calories,
                per100Protein: item.per100Protein, per100Fat: item.per100Fat,
                per100Carbs: item.per100Carbs, per100Micros: [:],
                productID: nil, wasScanned: false
            ))
        }
        context.insert(SavedMeal(name: "Usual breakfast", items: breakfastItems))
        context.insert(SavedMeal(name: "Chicken & rice", items: lunchItems,
                                 createdAt: Date().addingTimeInterval(-3600)))
        return container
    }()

    /// A meal that lives in `container`.
    static var meal: SavedMeal {
        let saved = try? container.mainContext.fetch(FetchDescriptor<SavedMeal>())
        return saved?.first ?? SavedMeal(name: "Usual breakfast", items: breakfastItems)
    }

    /// `DayDiaryActions` under a stand-in for the diary list.
    struct DayActionsHost: View {
        let isToday: Bool
        @Query(sort: \DiaryEntry.loggedAt) private var entries: [DiaryEntry]

        var body: some View {
            ScrollView {
                DayDiaryActions(dayKey: DayKey.today, isToday: isToday, entries: entries)
                    .padding(20)
            }
            .background(AppBackground())
        }
    }
}
#endif
