import SwiftUI

/// One food of a meal, laid out like a diary row: name, "60 g · P8 F4 C40"
/// and the kcal column. With `isSelected` set it leads with a tick circle
/// (the save-as-meal form); an unticked row fades back.
struct MealFoodRow: View {
    let item: SavedMealItem
    let unitSystem: UnitSystem
    /// Nil = no tick circle (the meal's own list).
    var isSelected: Bool? = nil

    var body: some View {
        HStack(spacing: 12) {
            if let isSelected {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.accent : Theme.chevron)
                    .contentTransition(.symbolEffect(.replace))
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.name)
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    if item.wasScanned { ScannedBadge() }
                }
                Text("\(Format.quantity(item.quantity, basis: item.basis, unitSystem: unitSystem)) · P\(Format.amount(item.protein.rounded())) F\(Format.amount(item.fat.rounded())) C\(Format.amount(item.carbs.rounded()))")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(Format.kcal(item.calories.rounded()))
                    .font(.stat(.body, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.trailing)
                Text("kcal")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Theme.textQuaternary)
            }
        }
        .opacity(isSelected == false ? 0.5 : 1)
        .padding(.vertical, 13)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }
}

#if DEBUG
#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 0) {
            MealFoodRow(item: MealsPreviewData.breakfastItems[0], unitSystem: .metric)
            Rectangle().fill(Theme.separator).frame(height: 1)
            MealFoodRow(item: MealsPreviewData.breakfastItems[1], unitSystem: .metric, isSelected: true)
            Rectangle().fill(Theme.separator).frame(height: 1)
            MealFoodRow(item: MealsPreviewData.breakfastItems[2], unitSystem: .us, isSelected: false)
        }
        .glassCard(cornerRadius: Theme.cornerRadius)
        .padding(20)
    }
}
#endif
