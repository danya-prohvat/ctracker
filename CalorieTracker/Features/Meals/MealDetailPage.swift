import SwiftUI
import SwiftData

/// A saved meal opened up (the "…" on its tile): rename it, change a food's
/// quantity (tap → the shared quantity keypad), remove a food (swipe or long
/// press), delete the meal, or log it from here. Edits apply as they are made
/// — there is nothing to save or cancel, Back returns to Add food.
/// Nothing here touches the diary: entries logged from the meal earlier keep
/// their own snapshots.
///
/// A page pushed onto the add flow's navigation stack, NOT a sheet: a sheet
/// presented from inside the Add food scroll content has its content rebuilt
/// by SwiftUI whenever the flow re-renders — and every edit here saves, which
/// re-renders it. The sheet lost its state (typed name, the pushed keypad) in
/// a loop; even a one-`Text` test sheet was rebuilt (measured 2026-12-24).
/// A pushed page is not.
struct MealDetailPage: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let meal: SavedMeal
    let dayKey: String
    let unitSystem: UnitSystem
    /// The meal was logged from here — the presenter closes the add flow.
    let onLogged: () -> Void
    /// Delete was confirmed. The presenter deletes the meal once this page
    /// is gone, so no view here ever renders a deleted model.
    let onDelete: () -> Void

    @State private var name: String
    @State private var editing: SavedMealItem?
    @State private var removing: SavedMealItem?
    @State private var deleting: SavedMeal?
    @State private var isClosing = false
    @State private var todayKey = DayKey.today
    @FocusState private var nameFocused: Bool

    init(meal: SavedMeal, dayKey: String, unitSystem: UnitSystem,
         onLogged: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.meal = meal
        self.dayKey = dayKey
        self.unitSystem = unitSystem
        self.onLogged = onLogged
        self.onDelete = onDelete
        _name = State(initialValue: meal.name)
    }

    var body: some View {
        let items = meal.items
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MealNameCard(name: $name, focused: $nameFocused) { nameFocused = false }
                    .padding(.bottom, 16)
                MealSummaryCard(items: items)
                    .padding(.bottom, 22)
                GoalsSectionCaption("Foods")
                    .padding(.bottom, 10)
                MealFoodList(items: items, unitSystem: unitSystem,
                             onEdit: { editing = $0 }, onRemove: askToRemove)
                Text("Swipe a row to delete · tap to edit quantity.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .contentColumn()
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissesKeyboardOnTap()
        .background(AppBackground())
        .detailNavBar(title: Text("Meal"), onBack: { dismiss() })
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Day-aware like the quantity screen: no "today" on a past day.
            QuantityActionBar(ctaTitle: dayKey == todayKey ? "Add to today" : "Add",
                              isEnabled: !items.isEmpty,
                              onDelete: { deleting = meal },
                              onCommit: log)
        }
        .navigationDestination(item: $editing) { quantityEditor($0) }
        .onChange(of: nameFocused) { _, focused in
            if !focused { commitName() }
        }
        .onDisappear(perform: commitName)
        .onPossibleDayChange { todayKey = DayKey.today }
        .confirmRemoveMealFood($removing, onConfirm: remove)
        .confirmDeleteMeal($deleting) { _ in confirmDelete() }
        .task { await applyDebugRoute() }
    }

    private func confirmDelete() {
        isClosing = true
        onDelete()
        dismiss()
    }

    private func applyDebugRoute() async {
        #if DEBUG
        guard let route = MealsDebug.route, MealsDebug.claim("mealPage") else { return }
        if route == "qty" { editing = meal.items.first }
        if route == "deleteMeal" { deleting = meal }
        if route == "edit" {
            await MealsDebug.settle()
            MealsDebug.exerciseEdits(on: meal, in: context)
            name = meal.name
        }
        if route == "deleteNow" {
            await MealsDebug.settle(seconds: 1)
            confirmDelete()
        }
        #endif
    }

    private func quantityEditor(_ item: SavedMealItem) -> some View {
        QuantityEditor(
            name: item.name,
            wasScanned: item.wasScanned,
            basis: item.basis,
            per100Calories: item.per100Calories,
            per100Protein: item.per100Protein,
            per100Fat: item.per100Fat,
            per100Carbs: item.per100Carbs,
            unitSystem: unitSystem,
            initialCanonical: item.quantity,
            title: "Edit quantity",
            ctaTitle: "Save changes",
            onBack: { editing = nil },
            // The confirmation belongs to the meal's page: an alert of a
            // covered page waits until it is back on top, so the keypad
            // steps aside first (its bin would look dead otherwise).
            onDelete: { editing = nil; askToRemove(item) },
            onCommit: { quantity in
                MealStore.setQuantity(quantity, ofItem: item.id, in: meal, context: context)
                editing = nil
            }
        )
        .background(AppBackground())
    }

    /// A meal with no foods is nothing — removing the last one offers to
    /// delete the meal instead.
    private func askToRemove(_ item: SavedMealItem) {
        if meal.items.count <= 1 { deleting = meal } else { removing = item }
    }

    private func remove(_ item: SavedMealItem) {
        if editing?.id == item.id { editing = nil }
        MealStore.removeItem(item.id, from: meal, in: context)
    }

    /// Typed name → the meal, on Done, on leaving the field and on leaving
    /// the page. A blank field goes back to the name the meal has.
    private func commitName() {
        guard !isClosing else { return }
        MealStore.rename(meal, to: name, in: context)
        if name != meal.name { name = meal.name }
    }

    private func log() {
        guard !isClosing else { return }
        commitName()
        isClosing = true
        MealStore.log(meal, dayKey: dayKey, in: context)
        onLogged()
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        MealDetailPage(meal: MealsPreviewData.meal, dayKey: DayKey.today,
                       unitSystem: .metric, onLogged: {}, onDelete: {})
    }
    .modelContainer(MealsPreviewData.container)
}

#Preview("Dark") {
    NavigationStack {
        MealDetailPage(meal: MealsPreviewData.meal, dayKey: DayKey.today,
                       unitSystem: .us, onLogged: {}, onDelete: {})
    }
    .preferredColorScheme(.dark)
    .modelContainer(MealsPreviewData.container)
}
#endif
