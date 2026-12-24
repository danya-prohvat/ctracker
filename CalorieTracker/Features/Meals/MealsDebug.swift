#if DEBUG
import SwiftUI
import SwiftData

/// Launch arguments of the meals feature (debug builds only) — the way to
/// reach its screens on a simulator that cannot be tapped.
///
/// With `-showAddSheet 1` (handled by `AddFoodMealsSection`):
///   `-mealsOpen detail`      the most recent meal opened
///   `-mealsOpen qty`         …and the quantity keypad of its first food
///   `-mealsOpen deleteMeal`  …and the "Delete meal?" alert over it
///   `-mealsOpen edit`        …then renamed, one quantity changed, one food removed
///   `-mealsOpen deleteNow`   …then deleted as if "Delete" was confirmed
///   `-mealsOpen new`         "New meal" from the section header
///   `-mealsOpen newNow`      …named and saved without a tap
///   `-mealsOpen delete`      the "Delete meal?" alert over Add food
///   `-mealsOpen log`         a tap on the first tile: logs it and closes
/// On Today (handled by `DayDiaryActions`, needs entries today):
///   `-mealsOpen save`        "Save as meal" (the paywall at the free limit)
///   `-mealsOpen saveNow`     …named and saved without a tap
///   `-mealsOpen pastDay`     the newest past day with entries, as a cover
///   `-mealsOpen copy`        …and its "Copy to today?" alert
///   `-mealsOpen copyNow`     …copied to today as if "Copy" was tapped
///   `-mealsOpen pastSave`    …and its "Save as meal" sheet
///   `-mealsOpen receipts`    …with both chips in their "done" state
/// Anywhere: `-mealsSeed N` makes the store hold exactly N meals (0 = none);
/// `-mealsScroll 1` scrolls the day so the actions under the list are on screen.
@MainActor
enum MealsDebug {
    static var route: String? { UserDefaults.standard.string(forKey: "mealsOpen") }

    /// The past day shown by the `pastDay` routes.
    struct PastDay: Identifiable {
        let dayKey: String
        var id: String { dayKey }
    }

    private static var didSeed = false
    private static var handledScopes: Set<String> = []

    /// True once per process for each scope, so a view that appears again
    /// (tab switch, cover closed) does not replay its route.
    static func claim(_ scope: String) -> Bool {
        handledScopes.insert(scope).inserted
    }

    /// Lets `@Query` catch up after seeding — and a cover finish sliding in —
    /// before a route reads state or presents over it.
    static func settle(seconds: Double = 0.35) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    static func newestPastDay(in context: ModelContext) -> PastDay? {
        let today = DayKey.today
        var descriptor = FetchDescriptor<DiaryEntry>(
            predicate: #Predicate { $0.dayKey < today },
            sortBy: [SortDescriptor(\.dayKey, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first.map { PastDay(dayKey: $0.dayKey) }
    }

    /// `-mealsOpen edit`: the edits of the meal page, made through the store.
    static func exerciseEdits(on meal: SavedMeal, in context: ModelContext) {
        let items = meal.items
        if let first = items.first {
            MealStore.setQuantity(first.quantity + 40, ofItem: first.id, in: meal, context: context)
        }
        if items.count > 2, let last = items.last {
            MealStore.removeItem(last.id, from: meal, in: context)
        }
        MealStore.rename(meal, to: meal.name + " 2", in: context)
    }

    private static let recipes: [(name: String, parts: [(name: String, quantity: Double)])] = [
        ("Usual breakfast", [("Oatmeal", 60), ("Milk 2%", 250), ("Banana", 120)]),
        ("Chicken & rice", [("Chicken breast", 150), ("White rice", 180), ("Broccoli", 120)]),
        ("Yogurt bowl", [("Greek yogurt", 200), ("Banana", 100), ("Almonds", 20)]),
        ("Salmon dinner with pasta and vegetables",
         [("Salmon", 150), ("Pasta", 200), ("Broccoli", 150), ("Olive oil", 10)]),
        ("Egg sandwich", [("Egg", 100), ("Whole wheat bread", 80)]),
        ("Snack", [("Apple", 180), ("Almonds", 30)])
    ]

    /// `-mealsSeed N`: adds recipes built from the sample products, or
    /// deletes the least recent meals, until exactly N are saved.
    static func seedIfRequested(_ context: ModelContext) {
        guard !didSeed, UserDefaults.standard.object(forKey: "mealsSeed") != nil else { return }
        didSeed = true
        let target = max(0, UserDefaults.standard.integer(forKey: "mealsSeed"))
        var meals = MealStore.byRecency((try? context.fetch(FetchDescriptor<SavedMeal>())) ?? [])
        while meals.count > target, let last = meals.popLast() {
            context.delete(last)
        }
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        var names = Set(meals.map(\.name))
        var added = 0
        for recipe in recipes where meals.count + added < target && !names.contains(recipe.name) {
            let items = recipe.parts.compactMap { part -> SavedMealItem? in
                guard let product = products.first(where: { $0.name == part.name }) else { return nil }
                return SavedMealItem(food: product.loggable, quantity: part.quantity)
            }
            guard !items.isEmpty else { continue }
            // Staggered so the order on screen is the order of the recipes.
            let created = Date().addingTimeInterval(-Double(added + 1) * 60)
            context.insert(SavedMeal(name: recipe.name, items: items, createdAt: created))
            names.insert(recipe.name)
            added += 1
        }
        try? context.save()
    }
}

/// What a debug route asks `DayDiaryActions` to do.
enum MealsDebugDayAction {
    case save, askCopy, copy, receipts
}

/// Debug routes of `DayDiaryActions`: the Today instance opens the sheet or
/// presents the past day; the past-day instance then opens its own state.
struct MealsDebugDayRoutes: ViewModifier {
    let isToday: Bool
    @Binding var pastDay: MealsDebug.PastDay?
    let perform: (MealsDebugDayAction) -> Void

    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        content
            .background {
                if UserDefaults.standard.bool(forKey: "mealsScroll") { MealsDebugScrollProbe() }
            }
            .task { await apply() }
            .fullScreenCover(item: $pastDay) { day in
                NavigationStack { DayView(dayKey: day.dayKey, isToday: false) }
                    .presentationLanguage()
            }
    }

    private func apply() async {
        guard MealsDebug.claim(isToday ? "today" : "pastDay") else { return }
        MealsDebug.seedIfRequested(context)
        guard let route = MealsDebug.route else { return }
        await MealsDebug.settle()
        switch (isToday, route) {
        case (true, "save"), (true, "saveNow"), (false, "pastSave"): perform(.save)
        case (true, "pastDay"), (true, "copy"), (true, "copyNow"), (true, "pastSave"),
             (true, "receipts"):
            pastDay = MealsDebug.newestPastDay(in: context)
        case (false, "copy"): perform(.askCopy)
        case (false, "copyNow"): perform(.copy)
        case (false, "receipts"): perform(.receipts)
        default: break
        }
    }
}

/// `-mealsScroll 1`: centers the view it sits behind in the enclosing scroll
/// view — a simulator driven from the command line cannot scroll.
private struct MealsDebugScrollProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            var parent = view.superview
            while let current = parent, !(current is UIScrollView) { parent = current.superview }
            guard let scroll = parent as? UIScrollView else { return }
            let frame = view.convert(view.bounds, to: scroll)
            let lowest = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
            let wanted = frame.midY - scroll.bounds.height * 0.6
            let offset = max(-scroll.adjustedContentInset.top, min(lowest, wanted))
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: offset), animated: false)
        }
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}
#endif
