import SwiftUI

/// The foods of a saved meal in one card. Rows behave like diary rows: tap to
/// change the quantity, swipe (RTL-aware `SwipeToDeleteRow`) or long-press to
/// remove. Rows stay `.plain` — list rows are not squeezed.
struct MealFoodList: View {
    let items: [SavedMealItem]
    let unitSystem: UnitSystem
    let onEdit: (SavedMealItem) -> Void
    let onRemove: (SavedMealItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                SwipeToDeleteRow(
                    onTap: { onEdit(item) },
                    onDelete: { onRemove(item) },
                    deleteAccessibilityLabel: "Remove"
                ) {
                    MealFoodRow(item: item, unitSystem: unitSystem)
                }
                // Rounded lifted preview — same fix as DiaryRow.
                .contentShape(.contextMenuPreview,
                              RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                .contextMenu {
                    Button {
                        onEdit(item)
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        onRemove(item)
                    } label: {
                        Label("Remove", systemImage: "trash")
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                if index < items.count - 1 {
                    Rectangle()
                        .fill(Theme.separator)
                        .frame(height: 1)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .glassCard(cornerRadius: Theme.cornerRadius)
        .animation(.snappy(duration: 0.3), value: items.count)
    }
}

#if DEBUG
#Preview {
    ZStack {
        AppBackground()
        MealFoodList(items: MealsPreviewData.breakfastItems, unitSystem: .metric,
                     onEdit: { _ in }, onRemove: { _ in })
            .padding(20)
    }
}
#endif
