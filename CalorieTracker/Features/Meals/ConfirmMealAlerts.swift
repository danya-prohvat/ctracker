import SwiftUI

/// Confirmations of the meal screens — centered alerts like "Delete this
/// entry?" and "Delete product?" (a confirmationDialog renders as an anchored
/// popover on iOS 26, which the app does not use). Neither action can be
/// undone, so a stray swipe never drops anything silently.
extension View {
    /// Deleting a whole saved meal. Bind the meal to ask; the diary keeps
    /// everything that was logged from it, and the message says so.
    func confirmDeleteMeal(_ meal: Binding<SavedMeal?>,
                           onConfirm: @escaping (SavedMeal) -> Void) -> some View {
        alert(
            "Delete meal?",
            isPresented: Binding(
                get: { meal.wrappedValue != nil },
                set: { if !$0 { meal.wrappedValue = nil } }
            ),
            presenting: meal.wrappedValue
        ) { item in
            Button("Delete", role: .destructive) {
                // Clear first so the message never re-renders a deleted model.
                meal.wrappedValue = nil
                onConfirm(item)
            }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text("\(item.name) will be removed from your meals. Your logged entries stay.")
        }
    }

    /// Removing one food from a meal.
    func confirmRemoveMealFood(_ food: Binding<SavedMealItem?>,
                               onConfirm: @escaping (SavedMealItem) -> Void) -> some View {
        alert(
            "Remove this food?",
            isPresented: Binding(
                get: { food.wrappedValue != nil },
                set: { if !$0 { food.wrappedValue = nil } }
            ),
            presenting: food.wrappedValue
        ) { item in
            Button("Remove", role: .destructive) {
                food.wrappedValue = nil
                onConfirm(item)
            }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text("\(item.name) will be removed from this meal.")
        }
    }
}
